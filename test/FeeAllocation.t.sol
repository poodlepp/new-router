// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {DemoReferral} from "../script/DemoReferral.s.sol";
import "forge-std/Script.sol";
import {WETH} from "solmate/src/tokens/WETH.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";

contract FeeAllocationTest is Test {
    error ContractSizeTooLarge(uint256 diff);

    address constant PRANK_ADDR = 0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212;

    UniversalRouter router;
    FeeAllocation feeAllocation;
    RouterParameters params;

    function setUp() public {}

    modifier prankUser() {
        vm.startPrank(PRANK_ADDR);
        _;
        vm.stopPrank();
    }

    modifier initContracts() {
        (router, feeAllocation, params) = new DemoReferral().run();
        _;
    }

    /**
     * This is a simple test, more tests in other files
     */
    function testFee_receiveFee_01() public prankUser {
        new FeeAllocation().receiveFee(address(0), address(0), address(0), 100);
    }

    /**
     * 测试ownable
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
