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

contract FeeAllocationTest is Test {
    error ContractSizeTooLarge(uint256 diff);

    UniversalRouter router;
    WETH weth9 = new WETH();

    function setUp() public {
        router = new DemoReferral().run();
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
}
