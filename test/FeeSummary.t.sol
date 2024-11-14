// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "forge-std/console2.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {FeeSummary} from "../src/FeeSummary.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {IWETH9} from "../src/interfaces/IWETH9.sol";
import {IAllowanceTransfer} from "permit2/src/interfaces/IAllowanceTransfer.sol";
import {Permit2SignatureHelpers} from "pancake-v4-periphery/test/shared/Permit2SignatureHelpers.sol";
import {IPermit2} from "permit2/src/interfaces/IPermit2.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {ActionConstants} from "pancake-v4-periphery/src/libraries/ActionConstants.sol";
import {HelperConfig} from "./HelperConfig.sol";

contract FeeSummaryTest is Test, Permit2SignatureHelpers {
    address private TOKEN_WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    uint256 constant DAY_SECONDS = 60 * 60 * 24;

    FeeAllocation feeAllocation;

    function setUp() public {
        feeAllocation = new FeeAllocation();
        HelperConfig helperConfig = new HelperConfig();
        TOKEN_WBNB = helperConfig.TOKEN_WBNB();
    }

    function testPlan_add() public returns (uint256 planId) {
        bytes memory points = hex"120f0c";
        vm.expectEmit(true, true, true, true);
        emit FeeSummary.PlanAdded(1, TOKEN_WBNB, 3, block.timestamp, block.timestamp + 60 * 60 * 24);
        planId = feeAllocation.addPlan(block.timestamp, block.timestamp + 60 * 60 * 24, 3, points, TOKEN_WBNB, 0);
        assertEq(planId, 1, "first planId is wrong!");

        vm.expectEmit(true, true, true, true);
        emit FeeSummary.PlanAdded(2, TOKEN_WBNB, 3, block.timestamp + 100, block.timestamp + 60 * 60 * 24 + 100);
        planId =
            feeAllocation.addPlan(block.timestamp + 100, block.timestamp + 60 * 60 * 24 + 100, 3, points, TOKEN_WBNB, 0);
        assertEq(planId, 2, "second planId is wrong!");
    }

    function testPlan_disablePlan() public {
        bytes memory points = hex"120f0c";
        uint256 planId =
            feeAllocation.addPlan(block.timestamp, block.timestamp + 60 * 60 * 24, 3, points, TOKEN_WBNB, 0);

        vm.expectEmit(true, true, true, true);
        emit FeeSummary.PlanDisabled(planId);
        feeAllocation.disablePlan(planId);

        vm.expectRevert();
        feeAllocation.disablePlan(planId + 1);
    }

    function testPlan_startNewPlan() public {
        bytes memory points = hex"120f0c";
        uint256 plan_1 = feeAllocation.addPlan(block.timestamp, block.timestamp + DAY_SECONDS, 3, points, TOKEN_WBNB, 0);

        uint256 plan_2 = feeAllocation.addPlan(
            block.timestamp + (DAY_SECONDS * 3) / 2, block.timestamp + DAY_SECONDS * 2, 3, points, TOKEN_WBNB, 0
        );

        uint256 plan_3 = feeAllocation.addPlan(
            block.timestamp + (DAY_SECONDS * 5) / 2, block.timestamp + DAY_SECONDS * 3, 3, points, TOKEN_WBNB, 0
        );

        uint256 plan_4 = feeAllocation.addPlan(
            block.timestamp + (DAY_SECONDS * 7) / 2, block.timestamp + DAY_SECONDS * 4, 3, points, TOKEN_WBNB, 0
        );

        //正常开启
        vm.expectEmit(true, true, true, true);
        emit FeeSummary.PlanStarted(plan_1);
        feeAllocation.startNewPlan();
        //当前任务未结束，不能开启新任务
        assertEq(feeAllocation.checkPlanNeedUpdate(), false, "plan need not to update!");
        vm.expectRevert();
        feeAllocation.startNewPlan();

        // 将时间延后一天
        //结束第一个任务，第二个任务不开启
        vm.warp(86401);
        assertEq(feeAllocation.checkPlanNeedUpdate(), true, "plan_1 expired!");
        vm.expectEmit(true, true, true, true);
        emit FeeSummary.PlanExpired(plan_1);
        feeAllocation.startNewPlan();
        assertEq(feeAllocation.s_current_plan_id(), plan_1, "currentPlanId is wrong!");

        //时间再延后一天
        //任务2 直接过期， 任务3 不开启
        vm.warp(172801);
        assertEq(feeAllocation.checkPlanNeedUpdate(), true, "plan_2 expired!");
        vm.expectEmit(true, true, true, true);
        emit FeeSummary.PlanExpired(plan_2);
        feeAllocation.startNewPlan();
        assertEq(feeAllocation.s_current_plan_id(), plan_2, "currentPlanId is wrong!");

        feeAllocation.disablePlan(plan_3);

        //时间延后半天  任务3直接跳过
        vm.warp(216001);
        assertEq(feeAllocation.checkPlanNeedUpdate(), true, "plan_3 disabled!");
        feeAllocation.startNewPlan();
        assertEq(feeAllocation.s_current_plan_id(), plan_3, "currentPlanId is wrong!");

        //时间延后2天，任务4跳过，无任务开启
        vm.warp(388801);
        assertEq(feeAllocation.checkPlanNeedUpdate(), true, "plan_4 expired!");
        feeAllocation.startNewPlan();
        assertEq(feeAllocation.checkPlanNeedUpdate(), false, "no waiting plan!");
        feeAllocation.startNewPlan();
        assertEq(feeAllocation.checkPlanNeedUpdate(), false, "no waiting plan!");
        feeAllocation.startNewPlan();
    }

    function testPlan_configFeed() public {
        feeAllocation.configFeed(TOKEN_WBNB, address(0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE), 10, 18);
        assertEq(
            feeAllocation.priceFeed(TOKEN_WBNB).feed,
            address(0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE),
            "feed is wrong!"
        );
    }
}
