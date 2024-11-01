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

    address constant PRANK_ADDR = 0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212;

    UniversalRouter router;
    FeeAllocation feeAllocation;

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
        vm.startPrank(PRANK_ADDR);
        _;
        vm.stopPrank();
    }

    modifier initContracts() {
        (router, feeAllocation) = new DemoReferral().run();
        _;
    }

    function testFee_receiveFee_01() public prankUser {
        new FeeAllocation().receiveFee(address(0), address(0), address(0), 100);
    }

    function testFee_receiveFee_02_bsc() public initContracts prankUser {
        vm.deal(PRANK_ADDR, 1 ether);
        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, address(0), 100000000);
        vm.expectEmit();

        router.execute{value: 0.01 ether}(commands, inputs);

        //asserts
    }

    //todo tokens  permit2...

    /**
     * 测试owner
     */
    function testFee_owner_01() public prankUser {
        FeeAllocation feeAllocation = new FeeAllocation();
        require(feeAllocation.owner() == PRANK_ADDR, "owner error");

        feeAllocation.transferOwnership(0x37e9627A91DD13e453246856D58797Ad6583D762);
        require(feeAllocation.owner() == 0x37e9627A91DD13e453246856D58797Ad6583D762, "owner error");

        vm.expectRevert();
        feeAllocation.transferOwnership(PRANK_ADDR);
    }

    //claim tests

    function testFee_claim_01() public prankUser {
        FeeAllocation feeAllocation = new FeeAllocation();
        feeAllocation.claimTokens(new address[](0));

        address[] memory tokens = new address[](3);
        tokens[0] = 0x0000000000000000000000000000000000000001;
        tokens[1] = 0x0000000000000000000000000000000000000002;
        tokens[2] = 0x0000000000000000000000000000000000000003;
        feeAllocation.claimTokens(tokens);
    }

    function testFee_configToken_01() public prankUser {
        FeeAllocation feeAllocation = new FeeAllocation();
        feeAllocation.configToken(address(0), 101, 200001, 600001, 4, address(0));
        feeAllocation.configToken(
            address(0x37e9627A91DD13e453246856D58797Ad6583D762), 100, 200000, 600000, 3, address(0)
        );
        feeAllocation.configToken(address(0), 100, 200000, 600000, 3, address(0));
        FeeAllocation.TokenConfig memory config = feeAllocation.unpackTokenConfig(address(0));
        require(config.totalFee == 100, "totalFee error");
        require(config.platformFee == 200000, "platformFee error");
        require(config.parentRate == 600000, "parentRate error");
        require(config.maxLevel == 3, "maxLevel error");
    }

    function testFee_configToken_02() public {
        FeeAllocation feeAllocation = new FeeAllocation();
        vm.startPrank(PRANK_ADDR);
        vm.expectRevert();
        feeAllocation.configToken(address(0), 101, 200001, 600001, 4, address(0));
        vm.stopPrank();
    }

    function testFee_configParent_01() public prankUser {
        FeeAllocation feeAllocation = new FeeAllocation();
        bool result = feeAllocation.configParent(address(0x37e9627A91DD13e453246856D58797Ad6583D762));
        require(result, "configParent error");

        require(
            feeAllocation.parentAddresses(PRANK_ADDR) == address(0x37e9627A91DD13e453246856D58797Ad6583D762),
            "configParent error"
        );

        result = feeAllocation.configParent(address(0x37e9627A91DD13e453246856D58797Ad6583D762));
        require(!result, "configParent error");
    }

    function testFee_manageParent_01() public prankUser {
        FeeAllocation feeAllocation = new FeeAllocation();
        bool result = feeAllocation.manageParent(address(0x37e9627A91DD13e453246856D58797Ad6583D762), PRANK_ADDR);
        require(result, "configParent error");

        require(
            feeAllocation.parentAddresses(0x37e9627A91DD13e453246856D58797Ad6583D762) == PRANK_ADDR,
            "configParent error"
        );

        result = feeAllocation.manageParent(address(0x37e9627A91DD13e453246856D58797Ad6583D762), PRANK_ADDR);
        require(!result, "configParent error");

        vm.stopPrank();
        vm.startPrank(address(0x37e9627A91DD13e453246856D58797Ad6583D762));
        vm.expectRevert();
        result = feeAllocation.manageParent(address(0x37e9627A91DD13e453246856D58797Ad6583D762), PRANK_ADDR);
    }

    //todo allocate tests
}
