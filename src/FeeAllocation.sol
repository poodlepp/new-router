// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.26;

import {BipsLibrary} from "pancake-v4-periphery/src/libraries/BipsLibrary.sol";
import {IFeeAllocationCallback} from "./interfaces/IFeeAllocationCallback.sol";
import {IERC20Minimal} from "pancake-v4-core/src/interfaces/IERC20Minimal.sol";
import {SafeTransferLib} from "solmate/src/utils/SafeTransferLib.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {FeeSummary} from "./FeeSummary.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract FeeAllocation is FeeSummary {
    using BipsLibrary for uint256;
    using SafeTransferLib for address;
    using SafeTransferLib for ERC20;

    mapping(address => address) public parents;

    address[] public tokens;
    //下列参数为token维度
    //token 总体手续费
    mapping(address => uint256) public bips;
    //平台手续费
    mapping(address => uint256) public sys_points;
    //parents 传递系数
    mapping(address => uint256) public parent_points;
    //最大层级
    mapping(address => uint256) public maxLevels;

    //token->address->balance
    mapping(address => mapping(address => uint256)) public balances;
    // 分配，提取，奖励
    mapping(address => uint256) public rewardPool;
    // 用户奖励
    mapping(address => mapping(address => uint256)) public rewardBalances;

    event FeeArrived(address indexed trader, address indexed token, uint256 indexed allFee, bytes details);
    event AllocationBonus(uint256 indexed plan_id, uint256 allBonus, uint256 items);

    constructor() Ownable(msg.sender) {}

    fallback() external payable override {}
    receive() external payable override {}

    /**
     * receive fee
     */
    function receiveFee(address sender, address payer, address token, uint256 amount) external {
        uint256 bip = bips[token];
        if (bips[token] == 0) {
            return;
        }

        uint256 balanceBefore = balanceOf(token);
        uint256 allFee = amount.calculatePortion(bip);
        // 位置需要调整
        IFeeAllocationCallback(msg.sender).feeCallback(token, payer, allFee);
        //使用custom error
        require(balanceBefore + uint256(allFee) <= balanceOf(token), "Insufficient Input Amount");

        uint256 parentFee = allFee - allFee.calculatePortion(sys_points[token]);
        uint256 maxLevel = maxLevels[token];
        uint256 parent_point = parent_points[token];
        uint256 num = 0;
        address parent = parents[sender];
        while (num < maxLevel && parent != address(0)) {
            uint256 fee = parentFee.calculatePortion(parent_point);
            balances[token][parent] += fee;

            parentFee = parentFee - fee;
            parent = parents[parent];

            allFee = allFee - fee;
        }

        // 平台
        balances[token][owner()] += allFee;
        //todo  资金池

        //summary
        summarySwap(sender, token, amount);
    }

    function claim(address token) external {
        uint256 balance = balances[token][msg.sender];
        if (balance == 0) {
            return;
        }
        //避免slot回收
        balances[token][msg.sender] = 1;

        if (token == address(0)) {
            address(this).safeTransferETH(balance - 1);
        } else {
            ERC20(token).safeTransfer(msg.sender, balance - 1);
        }
    }

    function configToken(
        address token,
        uint256 bip,
        uint256 sys_point,
        uint256 parent_point,
        uint256 maxLevel,
        address priceFeed
    ) external onlyOwner returns (bool success) {
        if (bips[token] == 0) {
            tokens.push(token);
        }
        bips[token] = bip;
        sys_points[token] = sys_point;
        parent_points[token] = parent_point;
        maxLevels[token] = maxLevel;
        if (priceFeed != address(0)) {
            configFeed(token, priceFeed);
        }
        return true;
    }

    // 管理员可以操作
    function configParent(address parent) external returns (bool success) {
        if (parents[msg.sender] != address(0)) {
            return false;
        }
        parents[msg.sender] = parent;
        return true;
    }

    function manageParent(address child, address parent) external onlyOwner returns (bool success) {
        if (parents[child] != address(0)) {
            return false;
        }
        parents[child] = parent;
        return true;
    }

    function allocateBonus(address[] memory ranks, Plan storage plan) internal override {
        //todo
        // emit AllocationBonus
    }

    /// @dev Get the pool's balance of token0
    /// @dev This function is gas optimized to avoid a redundant extcodesize check in addition to the returndatasize
    /// check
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
