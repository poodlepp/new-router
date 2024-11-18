// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "forge-std/console2.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {MockFeeAllocation} from "./mock/MockFeeAllocation.sol";
import {FeeSummary} from "../src/FeeSummary.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {IWETH9} from "../src/interfaces/IWETH9.sol";
import {IAllowanceTransfer} from "permit2/src/interfaces/IAllowanceTransfer.sol";
import {Permit2SignatureHelpers} from "pancake-v4-periphery/test/shared/Permit2SignatureHelpers.sol";
import {IPermit2} from "permit2/src/interfaces/IPermit2.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {ActionConstants} from "pancake-v4-periphery/src/libraries/ActionConstants.sol";

contract FeeSummaryRankingTest is Test {
    uint256 constant DAY_SECONDS = 60 * 60 * 24;
    address constant PRANK_ADDR = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant PRANK_ADDR_2 = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;
    address constant PRANK_ADDR_3 = 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC;
    address constant PRANK_ADDR_4 = 0x90F79bf6EB2c4f870365E785982E1f101E93b906;
    address constant PRANK_ADDR_5 = 0x15d34AAf54267DB7D7c367839AAf71A00a2C6A65;

    address constant TOKEN_WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    address constant TOKEN_LINK = 0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD; // tickspacing=2500

    MockFeeAllocation feeAllocation;

    function setUp() public {
        vm.createSelectFork(vm.envString("FORK_URL"), 43588389);
        feeAllocation = new MockFeeAllocation();
        feeAllocation.configToken(address(TOKEN_WBNB), 100, 5000, 6600, 3);
        feeAllocation.configToken(address(TOKEN_LINK), 100, 5000, 6600, 3);
        feeAllocation.configFeed(address(TOKEN_WBNB), address(0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE), 10, 18);
        feeAllocation.configFeed(address(TOKEN_LINK), address(0xca236E327F629f9Fc2c30A4E95775EbF0B89fac8), 10, 18);
        bytes memory points = hex"120f0a04";
        feeAllocation.addPlan(block.timestamp, block.timestamp + 60 * 60 * 24, 4, points, TOKEN_WBNB, 0);
        console2.log("first plan time:", block.timestamp);

        feeAllocation.startNewPlan();
    }

    function testSummarySwap_01() public {
        address[] memory ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 0);
        assertEq(feeAllocation.rank_size(), 1);

        /**
         * 第一个排名
         * 3000000 PRANK_ADDR
         */
        feeAllocation.mockSummarySwap(PRANK_ADDR, TOKEN_WBNB, 3000000);
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 1);
        assertEq(feeAllocation.rank_size(), 2);
        assertEq(ranks[0], PRANK_ADDR);
        assertEq(feeAllocation.rank_tail(), PRANK_ADDR);

        /**
         * 第二名加入
         * 3000000 PRANK_ADDR
         * 2000000 PRANK_ADDR_2
         */
        feeAllocation.mockSummarySwap(PRANK_ADDR_2, TOKEN_WBNB, 2000000);
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 2);
        assertEq(feeAllocation.rank_size(), 3);
        assertEq(ranks[0], PRANK_ADDR);
        assertEq(ranks[1], PRANK_ADDR_2);
        assertEq(feeAllocation.rank_tail(), PRANK_ADDR_2);

        /**
         * 第一名增加交易额，排名不变
         * 6000000 PRANK_ADDR
         * 2000000 PRANK_ADDR_2
         */
        feeAllocation.mockSummarySwap(PRANK_ADDR, TOKEN_WBNB, 3000000);
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 2);
        assertEq(feeAllocation.rank_size(), 3);
        assertEq(ranks[0], PRANK_ADDR);
        assertEq(ranks[1], PRANK_ADDR_2);
        assertEq(feeAllocation.rank_tail(), PRANK_ADDR_2);

        /**
         * 第三名 加入，排名第三
         * 6000000 PRANK_ADDR
         * 2000000 PRANK_ADDR_2
         * 1000000 PRANK_ADDR_3
         */
        feeAllocation.mockSummarySwap(PRANK_ADDR_3, TOKEN_WBNB, 1000000);
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 3);
        assertEq(feeAllocation.rank_size(), 4);
        assertEq(ranks[0], PRANK_ADDR);
        assertEq(ranks[1], PRANK_ADDR_2);
        assertEq(ranks[2], PRANK_ADDR_3);
        assertEq(feeAllocation.rank_tail(), PRANK_ADDR_3);

        /**
         * 第三名增加交易额，排名不变
         * 6000000 PRANK_ADDR
         * 2000000 PRANK_ADDR_2
         * 1100000 PRANK_ADDR_3
         */
        feeAllocation.mockSummarySwap(PRANK_ADDR_3, TOKEN_WBNB, 100000);
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 3);
        assertEq(feeAllocation.rank_size(), 4);
        assertEq(ranks[0], PRANK_ADDR);
        assertEq(ranks[1], PRANK_ADDR_2);
        assertEq(ranks[2], PRANK_ADDR_3);
        assertEq(feeAllocation.rank_tail(), PRANK_ADDR_3);

        /**
         * 第三名增加交易额，排名升至第一位
         * 6100000 PRANK_ADDR_3
         * 6000000 PRANK_ADDR
         * 2000000 PRANK_ADDR_2
         */
        feeAllocation.mockSummarySwap(PRANK_ADDR_3, TOKEN_WBNB, 5000000);
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 3);
        assertEq(feeAllocation.rank_size(), 4);
        console2.log("ranks:", ranks[0], ranks[1], ranks[2]);
        assertEq(ranks[0], PRANK_ADDR_3);
        assertEq(ranks[1], PRANK_ADDR);
        assertEq(ranks[2], PRANK_ADDR_2);
        assertEq(feeAllocation.rank_tail(), PRANK_ADDR_2);

        /**
         * 第四名加入
         * 6100000 PRANK_ADDR_3
         * 6000000 PRANK_ADDR
         * 4000000 PRANK_ADDR_4
         * 2000000 PRANK_ADDR_2
         */
        feeAllocation.mockSummarySwap(PRANK_ADDR_4, TOKEN_WBNB, 4000000);
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 4);
        assertEq(feeAllocation.rank_size(), 5);
        assertEq(ranks[0], PRANK_ADDR_3);
        assertEq(ranks[1], PRANK_ADDR);
        assertEq(ranks[2], PRANK_ADDR_4);
        assertEq(ranks[3], PRANK_ADDR_2);
        assertEq(feeAllocation.rank_tail(), PRANK_ADDR_2);

        /**
         * 第五名加入,最后一名被踢掉
         * 6100000 PRANK_ADDR_3
         * 6000000 PRANK_ADDR
         * 4000000 PRANK_ADDR_4
         * 3000000 PRANK_ADDR_5
         */
        feeAllocation.mockSummarySwap(PRANK_ADDR_5, TOKEN_WBNB, 3000000);
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 4);
        assertEq(feeAllocation.rank_size(), 5);
        assertEq(ranks[0], PRANK_ADDR_3);
        assertEq(ranks[1], PRANK_ADDR);
        assertEq(ranks[2], PRANK_ADDR_4);
        assertEq(ranks[3], PRANK_ADDR_5);
        assertEq(feeAllocation.rank_tail(), PRANK_ADDR_5);

        // clear ranking
        feeAllocation.mockClearRanking();
        ranks = feeAllocation.getRanking();
        assertEq(ranks.length, 0);
        assertEq(feeAllocation.rank_size(), 1);
        assertEq(feeAllocation.rank_tail(), address(0));
    }

    // test getUsdValue
    function testGetUsdValue_02() public {
        uint256 usdValue = feeAllocation.mockGetUsdValue(TOKEN_WBNB, 1000000);
        console2.log("usdValue:", usdValue);
    }

    function testAllocationBonus_01() public {
        //开启计划，奖励池没钱
        feeAllocation.mockSummarySwap(PRANK_ADDR, TOKEN_WBNB, 3000000);
        vm.warp(block.timestamp + 86401);
        feeAllocation.startNewPlan();
    }

    function testAllocationBonus_02() public {
        // 奖励池有钱
        deal(TOKEN_WBNB, address(this), 10 ether);
        ERC20(TOKEN_WBNB).approve(address(feeAllocation), type(uint256).max);
        feeAllocation.rechargeRewardPool(TOKEN_WBNB, 1000000);

        feeAllocation.mockSummarySwap(PRANK_ADDR, TOKEN_WBNB, 3000000);
        vm.warp(block.timestamp + 86401);
        feeAllocation.startNewPlan();
    }

    function testAllocationBonus_03() public {
        // 按比例分配 人数不足size
        deal(TOKEN_WBNB, address(this), 10 ether);
        ERC20(TOKEN_WBNB).approve(address(feeAllocation), type(uint256).max);
        feeAllocation.rechargeRewardPool(TOKEN_WBNB, 1000000);

        vm.warp(block.timestamp + 86401);
        feeAllocation.startNewPlan();
    }

    function testAllocationBonus_04() public {
        // 按比例分配 人数大于size
        deal(TOKEN_WBNB, address(this), 10 ether);
        ERC20(TOKEN_WBNB).approve(address(feeAllocation), type(uint256).max);
        feeAllocation.rechargeRewardPool(TOKEN_WBNB, 1000000);

        console2.log("reward balance:", feeAllocation.rewardPool(TOKEN_WBNB));

        feeAllocation.mockSummarySwap(PRANK_ADDR, TOKEN_WBNB, 1000000);
        feeAllocation.mockSummarySwap(PRANK_ADDR_2, TOKEN_WBNB, 2000000);
        feeAllocation.mockSummarySwap(PRANK_ADDR_3, TOKEN_WBNB, 3000000);
        feeAllocation.mockSummarySwap(PRANK_ADDR_4, TOKEN_WBNB, 4000000);

        vm.warp(block.timestamp + 86401);
        feeAllocation.startNewPlan();
    }

    // 不同token， plan指定amount
    function testAllocationBonus_05() public {
        vm.warp(block.timestamp + DAY_SECONDS);
        feeAllocation.startNewPlan();

        bytes memory points = hex"1210";
        feeAllocation.addPlan(
            block.timestamp + DAY_SECONDS, block.timestamp + DAY_SECONDS * 2, 2, points, TOKEN_LINK, 100000
        );
        feeAllocation.startNewPlan();

        (uint128 ownerFee, uint256 poolBalance) = feeAllocation.getRewardPool(TOKEN_LINK);
        console2.log("ownerFee:", ownerFee, "poolBalance:", poolBalance);

        //管理员充值
        deal(TOKEN_LINK, address(this), 10 ether);
        ERC20(TOKEN_LINK).approve(address(feeAllocation), type(uint256).max);
        feeAllocation.rechargeRewardPool(TOKEN_LINK, 1000000);

        (ownerFee, poolBalance) = feeAllocation.getRewardPool(TOKEN_LINK);
        console2.log("ownerFee:", ownerFee, "poolBalance:", poolBalance);

        feeAllocation.mockSummarySwap(PRANK_ADDR, TOKEN_WBNB, 1000000);
        feeAllocation.mockSummarySwap(PRANK_ADDR_2, TOKEN_WBNB, 2000000);
        feeAllocation.mockSummarySwap(PRANK_ADDR_3, TOKEN_WBNB, 3000000);

        vm.warp(block.timestamp + DAY_SECONDS * 2);
        feeAllocation.startNewPlan();

        console2.log("no.1 balance:", feeAllocation.userRewardBalances(TOKEN_LINK, PRANK_ADDR_3));

        //下一个计划  ;多个分配  奖励累计
        points = hex"121008";
        feeAllocation.addPlan(
            block.timestamp + DAY_SECONDS * 2, block.timestamp + DAY_SECONDS * 3, 3, points, TOKEN_LINK, 100000
        );
        feeAllocation.startNewPlan();

        //管理员充值
        deal(TOKEN_LINK, address(this), 10 ether);
        ERC20(TOKEN_LINK).approve(address(feeAllocation), type(uint256).max);
        feeAllocation.rechargeRewardPool(TOKEN_LINK, 1000000);

        feeAllocation.mockSummarySwap(PRANK_ADDR, TOKEN_WBNB, 1000000);
        feeAllocation.mockSummarySwap(PRANK_ADDR_2, TOKEN_WBNB, 5000000);
        feeAllocation.mockSummarySwap(PRANK_ADDR_3, TOKEN_LINK, 1 ether);

        vm.warp(block.timestamp + DAY_SECONDS * 3);
        feeAllocation.startNewPlan();

        console2.log("no.1 balance:", feeAllocation.userRewardBalances(TOKEN_LINK, PRANK_ADDR_3));
        console2.log("no.2 balance:", feeAllocation.userRewardBalances(TOKEN_LINK, PRANK_ADDR_2));
    }
}
