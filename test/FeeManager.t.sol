// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "forge-std/console2.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {DemoReferral} from "../script/DemoReferral.s.sol";
import {Commands} from "../src/libraries/Commands.sol";

contract FeeManagerTest is Test {
    address constant PRANK_ADDR = 0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212;
    UniversalRouter router;
    FeeAllocation feeAllocation;

    function setUp() public {
        (router, feeAllocation) = new DemoReferral().run();
    }

    modifier prankUser() {
        vm.startPrank(PRANK_ADDR);
        _;
        vm.stopPrank();
    }

    function testFee_referral() public {
        vm.startPrank(0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212);
        vm.deal(0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212, 1 ether);
        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.WRAP_ETH)), bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](2);
        inputs[0] = abi.encode(address(router), 100);
        inputs[1] = abi.encode(false, address(0), 1000);
        router.execute{value: 0.01 ether}(commands, inputs);

        // bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        // bytes[] memory inputs = new bytes[](1);
        // inputs[0] = abi.encode(0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212, 100);
        // router.execute(commands, inputs);
        vm.stopPrank();
    }

    // 基本调用
    function testManager_feeProcess_01() public prankUser {
        vm.deal(PRANK_ADDR, 1 ether);
        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, address(0), 100000000);
        router.execute{value: 0.01 ether}(commands, inputs);

        // assertEq(feeAllocation.userBalances(address(0), PRANK_ADDR), 5000);

        console2.log("owner balance  ", feeAllocation.userBalances(address(0), PRANK_ADDR));
        console2.log(
            "parent1 balance  ",
            feeAllocation.userBalances(address(0), address(0x4A20F0eefc762a981f589107d3C3F698f4F032c0))
        );
        console2.log(
            "parent2 balance  ",
            feeAllocation.userBalances(address(0), address(0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520))
        );
        console2.log(
            "parent3 balance  ",
            feeAllocation.userBalances(address(0), address(0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c))
        );
        console2.log(
            "parent4 balance  ",
            feeAllocation.userBalances(address(0), address(0x55d398326f99059fF775485246999027B3197955))
        );

        console2.log("reward pool balance  ", feeAllocation.rewardPool(address(0)));
    }
}
