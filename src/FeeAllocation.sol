// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.26;

import {BipsLibrary} from "pancake-v4-periphery/src/libraries/BipsLibrary.sol";
import {IFeeAllocationCallback} from "./interfaces/IFeeAllocationCallback.sol";
import {IERC20Minimal} from "pancake-v4-core/src/interfaces/IERC20Minimal.sol";
import {SafeTransferLib} from "solmate/src/utils/SafeTransferLib.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {FeeSummary} from "./FeeSummary.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

//todo upgrade
contract FeeAllocation is FeeSummary {
    error FeeAllocation_ConfigTokenParamIllegal();
    error FeeAllocation_BonusNotEnough();
    error FeeAllocation_InsufficientFee();

    using BipsLibrary for uint256;
    using SafeTransferLib for address;
    using SafeTransferLib for ERC20;

    struct TokenConfig {
        //token 总体手续费  The base num of totalFee is 1_000_000
        uint256 totalFee;
        //平台手续费  The base num of platformFee is 10_000
        uint256 platformFee;
        //parents 传递系数  The base num of parentRate is 10_000
        uint256 parentRate;
        //最大层级
        uint256 maxLevel;
    }

    // 管理员Fee 归集地址
    address public feeCollector;
    // 返利关系
    mapping(address => address) public parentAddresses;

    address[] public tokenList;
    //token配置
    mapping(address => uint256) public tokenFees;

    //返利手续费 token->address->balance
    mapping(address => mapping(address => uint256)) public userBalances;
    /**
     * key: token address
     * value: first 128bit for owner fee, second 128bit for reward pool
     * 管理员手续费 + 奖励池balance
     */
    mapping(address => uint256) public rewardPool;
    // 用户奖励
    mapping(address => mapping(address => uint256)) public userRewardBalances;

    // 预留 20 个存储槽用于将来的变量
    uint256[20] private __gap;

    event FeeReceived(
        address indexed sender, address indexed token, uint256 indexed allFee, uint256 platFromFee, uint256 rewardFee
    );
    event FeeClaimed(address indexed sender, address indexed token, uint256 amount);
    event RewardUserClaimed(address indexed sender, address indexed token, uint256 amount);
    event RewardOwnerClaimed(address indexed owner, address indexed token, uint256 amount);
    event RewardOwnerRecharged(address indexed owner, address indexed token, uint256 amount);
    event AllocationBonus(uint256 indexed plan_id, uint256 allBonus, uint256 items);
    event TokenConfigUpdate(
        address indexed token, uint256 totalFee, uint256 platformFee, uint256 parentRate, uint256 maxLevel
    );
    event AllocationBonusLog(uint256 indexed planId, address indexed token, address indexed user, uint256 userShare);

    constructor() Ownable(msg.sender) {}

    fallback() external payable override {}
    receive() external payable override {}

    /**
     * @notice Allocate fee.
     * @param sender The address initiating the fee transfer.
     * @param payer The address from which the fee is being paid.
     * @param token The address of the token in which the fee is being paid.
     * @param amount The amount of the fee being transferred.
     */
    function receiveFee(address sender, address payer, address token, uint256 amount) external {
        TokenConfig memory tokenConfig = unpackTokenConfig(token);
        if (tokenConfig.totalFee == 0) {
            return;
        }

        uint256 balanceBefore = balanceOf(token);
        uint256 allFee = amount.calculatePortion(tokenConfig.totalFee) / 100;

        // 平台手续费
        uint256 platFromFee = allFee.calculatePortion(tokenConfig.platformFee);

        // 按层级返利
        uint256 parentFee = allFee - platFromFee;
        uint256 maxLevel = tokenConfig.maxLevel;
        uint256 parentRate = tokenConfig.parentRate;
        uint256 num = 0;
        address parent = parentAddresses[sender];
        while (num < maxLevel && parent != address(0)) {
            uint256 fee = parentFee.calculatePortion(parentRate);
            userBalances[token][parent] += fee;

            parentFee -= fee;
            parent = parentAddresses[parent];
            ++num;
        }
        updateRewardPool(token, uint128(platFromFee), uint128(parentFee));

        emit FeeReceived(sender, token, allFee, platFromFee, parentFee);

        // 统计交易额
        summarySwap(sender, token, amount);

        IFeeAllocationCallback(msg.sender).feeCallback(token, payer, allFee);
        if (balanceBefore + uint256(allFee) > balanceOf(token)) {
            revert FeeAllocation_InsufficientFee();
        }
    }

    /**
     * @notice Claim userBalance for the sender.
     * @param token An array of token addresses to be claimed.
     */
    function claimUserBalanceMulti(address[] calldata token) external {
        for (uint256 i = 0; i < token.length; i++) {
            claimUserBalance(token[i]);
        }
    }

    function claimUserBalance(address token) private {
        if (token == address(0)) {
            return;
        }
        uint256 balance = userBalances[token][msg.sender];
        if (balance == 0 || balance == 1) {
            return;
        }
        //避免slot回收
        userBalances[token][msg.sender] = 1;

        ERC20(token).safeTransfer(msg.sender, balance - 1);

        emit FeeClaimed(msg.sender, token, balance - 1);
    }

    /**
     * @notice Claims userReward for the sender.
     * @param token An array of token addresses to be claimed.
     */
    function claimUserRewardMulti(address[] calldata token) external {
        for (uint256 i = 0; i < token.length; i++) {
            claimUserReward(token[i]);
        }
    }

    function claimUserReward(address token) private {
        if (token == address(0)) {
            return;
        }
        uint256 balance = userRewardBalances[token][msg.sender];
        if (balance == 0 || balance == 1) {
            return;
        }
        //避免slot回收
        userBalances[token][msg.sender] = 1;

        ERC20(token).safeTransfer(msg.sender, balance - 1);

        emit RewardUserClaimed(msg.sender, token, balance - 1);
    }

    /**
     * @notice Claims rewards from multiple reward pools.
     * @dev This function can only be called by the contract owner.
     * @param token An array of addresses representing the tokens for which rewards are to be claimed.
     */
    function claimRewardPoolMulti(address[] calldata token) external {
        for (uint256 i = 0; i < token.length; i++) {
            claimRewardPool(token[i]);
        }
    }

    function claimRewardPool(address token) private {
        if (token == address(0)) {
            return;
        }

        (uint128 ownerFee, uint128 rewardFee) = getRewardPool(token);
        uint128 balance = ownerFee + rewardFee;
        if (balance == 0 || balance == 1) {
            return;
        }
        //避免slot回收
        setRewardPool(token, 0, 1);

        ERC20(token).safeTransfer(feeCollector, balance - 1);

        emit RewardOwnerClaimed(feeCollector, token, balance - 1);
    }

    /**
     * @notice Recharges the reward pool with a specified amount of the given token.
     * @dev This function can only be called by the owner of the contract.
     * @param token The address of the token to be added to the reward pool.
     * @param amount The amount of the token to be added to the reward pool.
     */
    function rechargeRewardPool(address token, uint256 amount) external onlyOwner {
        updateRewardPool(token, 0, uint128(amount));
        emit RewardOwnerRecharged(msg.sender, token, amount);
        ERC20(token).safeTransferFrom(msg.sender, address(this), amount);
    }

    function updateRewardPool(address token, uint128 ownerFeeDelta, uint128 rewardFeeDelta)
        internal
        returns (uint256 rewardBalance)
    {
        (uint128 ownerFee, uint128 rewardFee) = getRewardPool(token);
        ownerFee += ownerFeeDelta;
        rewardFee += rewardFeeDelta;

        rewardBalance = (ownerFee << 128) | rewardFee;
        rewardPool[token] = rewardBalance;
    }

    function setRewardPool(address token, uint128 ownerFee, uint128 rewardFee) internal {
        rewardPool[token] = (ownerFee << 128) | rewardFee;
    }

    function getRewardPool(address token) public view returns (uint128 ownerFee, uint128 rewardFee) {
        uint256 amount = rewardPool[token];
        ownerFee = uint128(amount >> 128);
        rewardFee = uint128(amount);
    }

    function setFeeCollector(address collector) external onlyOwner {
        feeCollector = collector;
    }

    /**
     * @notice Configures the token settings for the fee allocation.
     * @param totalFee  The base num of totalFee is 1_000_000
     * @param platformFee The base num of platformFee is 10_000
     * @param parentRate The base num of parentRate is 10_000
     * @param maxLevel The maximum number of levels for the parent-child relationship.
     */
    function configToken(address token, uint256 totalFee, uint256 platformFee, uint256 parentRate, uint256 maxLevel)
        external
        onlyOwner
        returns (bool success)
    {
        if (tokenFees[token] == 0) {
            tokenList.push(token);
        }

        tokenFees[token] = packTokenConfig(totalFee, platformFee, parentRate, maxLevel);

        emit TokenConfigUpdate(token, totalFee, platformFee, parentRate, maxLevel);
        return true;
    }

    function packTokenConfig(uint256 totalFee, uint256 platformFee, uint256 parentRate, uint256 maxLevel)
        private
        pure
        returns (uint256)
    {
        if (!(totalFee < (1 << 20) && platformFee < (1 << 20) && parentRate < (1 << 20) && maxLevel < (1 << 4))) {
            revert FeeAllocation_ConfigTokenParamIllegal();
        }

        return (totalFee << 60) | (platformFee << 40) | (parentRate << 20) | maxLevel;
    }

    function unpackTokenConfig(address token) public view returns (TokenConfig memory config) {
        uint256 fees = tokenFees[token];
        config.totalFee = fees >> 60;
        config.platformFee = (fees >> 40) & 0xfffff;
        config.parentRate = (fees >> 20) & 0xfffff;
        config.maxLevel = fees & 0xfffff;
    }

    /**
     * @notice Configures the parent address for the sender.
     * @param parent The address of the parent to be configured.
     * @return success A boolean value indicating whether the configuration was successful.
     */
    function configParent(address parent) external returns (bool success) {
        if (parentAddresses[msg.sender] != address(0)) {
            return false;
        }
        parentAddresses[msg.sender] = parent;
        return true;
    }

    /**
     * @notice Manages the relationship between a child and a parent address.
     * @dev This function can only be called by the owner of the contract.
     * @param child The address of the child entity.
     * @param parent The address of the parent entity.
     * @return success A boolean value indicating whether the operation was successful.
     */
    function manageParent(address child, address parent) external onlyOwner returns (bool success) {
        if (parentAddresses[child] != address(0)) {
            return false;
        }
        parentAddresses[child] = parent;
        return true;
    }

    function allocateBonus(address[] memory ranks, Plan memory plan) internal override {
        (uint128 ownerFee, uint256 poolBalance) = getRewardPool(plan.token);
        if (plan.amount > 0) {
            if (poolBalance < plan.amount) {
                revert FeeAllocation_BonusNotEnough();
            }
        } else {
            if (poolBalance < 2) {
                return;
            }
        }
        uint256 totalBonus = poolBalance - 1;
        uint256 totalPoints = 0;
        for (uint256 i = 0; i < ranks.length; i++) {
            totalPoints += uint8(plan.points[i]);
        }

        for (uint256 i = 0; i < ranks.length; i++) {
            address user = ranks[i];
            uint256 userShare = totalBonus * uint8(plan.points[i]) / totalPoints;
            userRewardBalances[plan.token][user] += userShare;
            poolBalance -= userShare;
            emit AllocationBonusLog(plan.plan_id, plan.token, user, userShare);
        }

        setRewardPool(plan.token, ownerFee, uint128(poolBalance));
    }

    /**
     * @dev Returns the balance of the specified token for the contract.
     * @param token The address of the token contract.
     * @return The balance of the specified token.
     */
    function balanceOf(address token) private view returns (uint256) {
        if (token == address(0)) {
            return address(this).balance;
        }
        (bool success, bytes memory data) =
            token.staticcall(abi.encodeWithSelector(IERC20Minimal.balanceOf.selector, address(this)));
        require(success && data.length >= 32);
        return abi.decode(data, (uint256));
    }
}
