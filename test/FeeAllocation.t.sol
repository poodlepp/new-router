// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {DemoReferral} from "../script/DemoReferral.s.sol";
import "forge-std/Script.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {WETH} from "solmate/src/tokens/WETH.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {Permit2Payments} from "../src/modules/Permit2Payments.sol";

contract FeeAllocationTest is Test {
    error ContractSizeTooLarge(uint256 diff);

    // UniversalRouter router;

    function setUp() public {
        // router = new DemoReferral().run();
    }

    // function testFee_referral() public {
    //     vm.startPrank(0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212);
    //     vm.deal(0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212, 1 ether);
    //     bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.WRAP_ETH)), bytes1(uint8(Commands.REFERRAL)));
    //     bytes[] memory inputs = new bytes[](2);
    //     inputs[0] = abi.encode(address(router), 100);
    //     inputs[1] = abi.encode(false, address(0), 1000);
    //     router.execute{value: 0.01 ether}(commands, inputs);

    //     // bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
    //     // bytes[] memory inputs = new bytes[](1);
    //     // inputs[0] = abi.encode(0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212, 100);
    //     // router.execute(commands, inputs);
    //     vm.stopPrank();
    // }

    modifier prankUser() {
        vm.startPrank(0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212);
        _;
        vm.stopPrank();
    }

    function testFee_receiveFee_01() public prankUser {
        new FeeAllocation().receiveFee(address(0), address(0), address(0), 100);
    }

    function testFee_receiveFee_02() public prankUser {
        FeeAllocation feeAllocation = new FeeAllocation();
        feeAllocation.configToken(address(0), 100, 200000, 600000, 3, address(0));
        // feeAllocation.receiveFee(msg.sender, address(this), address(0), 1000000);
    }

    function feeCallback(address token, address payer, uint256 allFee) external {
        // payOrPermit2Transfer(token, payer, msg.sender, allFee);
    }
}
