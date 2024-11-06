// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {DemoReferral} from "../script/DemoReferral.s.sol";
import "forge-std/Script.sol";
import {WETH} from "solmate/src/tokens/WETH.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {IWETH9} from "../src/interfaces/IWETH9.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {IAllowanceTransfer} from "permit2/src/interfaces/IAllowanceTransfer.sol";
import {Permit2SignatureHelpers} from "pancake-v4-periphery/test/shared/Permit2SignatureHelpers.sol";
import {IPermit2} from "permit2/src/interfaces/IPermit2.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";

contract FeeAllocationReceiveFeeTest is Test, Permit2SignatureHelpers {
    address constant PRANK_ADDR = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    uint256 constant PRANK_KEY = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;

    address constant TOKEN_WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    address constant TOKEN_AVAX = 0x1CE0c2827e2eF14D5C4f29a091d735A204794041; // tickspacing=2500,10000
    address constant TOKEN_USDC = 0x8965349fb649A33a30cbFDa057D8eC2C48AbE2A2;
    address constant TOKEN_TRON = 0xCE7de646e7208a4Ef112cb6ed5038FA6cC6b12e3; // tickspacing=2500
    address constant TOKEN_LINK = 0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD; // tickspacing=2500
    address constant TOKEN_CAKE = 0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82; // tickspacing=2500

    DemoReferral demoReferral;
    UniversalRouter router;
    FeeAllocation feeAllocation;
    RouterParameters params;

    modifier prankUser(address user) {
        vm.startPrank(user);
        _;
        vm.stopPrank();
    }

    function setUp() public {
        vm.createSelectFork(vm.envString("FORK_URL"), 43588389);
        demoReferral = new DemoReferral();
        (router, feeAllocation, params) = demoReferral.run();

        vm.startPrank(PRANK_ADDR);
        feeAllocation.manageParent(PRANK_ADDR, address(0x4A20F0eefc762a981f589107d3C3F698f4F032c0));
        feeAllocation.manageParent(
            address(0x4A20F0eefc762a981f589107d3C3F698f4F032c0), address(0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520)
        );
        feeAllocation.manageParent(
            address(0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520), address(0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c)
        );
        feeAllocation.manageParent(
            address(0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c), address(0x55d398326f99059fF775485246999027B3197955)
        );

        feeAllocation.configToken(
            address(TOKEN_WBNB), 100, 5000, 6600, 3, address(0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE)
        );
        feeAllocation.configToken(
            address(TOKEN_LINK), 100, 5000, 6600, 3, address(0x2c1d072e956AFFC0D435Cb7AC38EF18d24d9127c)
        );

        vm.deal(PRANK_ADDR, 20 ether);
        deal(TOKEN_WBNB, PRANK_ADDR, 10 ether);
        deal(TOKEN_LINK, PRANK_ADDR, 10 ether);
        deal(TOKEN_CAKE, PRANK_ADDR, 10 ether);
        ERC20(TOKEN_WBNB).approve(address(params.permit2), type(uint256).max);
        ERC20(TOKEN_LINK).approve(address(params.permit2), type(uint256).max);
        ERC20(TOKEN_CAKE).approve(address(params.permit2), type(uint256).max);
        vm.stopPrank();
    }

    function testReceiveFee_01_bnb() public prankUser(PRANK_ADDR) {
        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, address(0), 1 ether);
        // vm.expectEmit();
        router.execute{value: 0.01 ether}(commands, inputs);
        //asserts
    }

    function testReceiveFee_02_wbnb() public prankUser(PRANK_ADDR) {
        IWETH9(TOKEN_WBNB).transfer(address(router), 1 ether);

        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, TOKEN_WBNB, 100000000);
        // vm.expectEmit();
        router.execute(commands, inputs);

        //asserts
    }

    function testReceiveFee_03_wbnb_permit() public prankUser(PRANK_ADDR) {
        //execute
        bytes memory commands =
            abi.encodePacked(bytes1(uint8(Commands.PERMIT2_PERMIT)), bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](2);
        // token amount expiration nonce  spender  sigDeadline
        inputs[0] = assemblePermitBytes(TOKEN_WBNB);
        inputs[1] = abi.encode(true, TOKEN_WBNB, 1 ether);
        // vm.expectEmit();
        router.execute(commands, inputs);

        //asserts
        console2.log("owner balance  ", feeAllocation.userBalances(TOKEN_WBNB, PRANK_ADDR));
    }

    function assemblePermitBytes(address token) internal view returns (bytes memory) {
        // pre-req:
        uint160 permitAmount = type(uint160).max;
        uint48 permitExpiration = uint48(block.timestamp + 10e18);
        uint48 permitNonce = 0;

        IAllowanceTransfer.PermitSingle memory permit =
            defaultERC20PermitAllowance(token, permitAmount, permitExpiration, permitNonce);
        permit.spender = address(router);
        bytes memory sig = getPermitSignature(permit, PRANK_KEY, IPermit2(params.permit2).DOMAIN_SEPARATOR());
        return abi.encode(permit, sig);
    }

    modifier addPlan() {
        bytes memory points = hex"120f0c";
        feeAllocation.addPlan(block.timestamp, block.timestamp + 60 * 60 * 24, 3, points, TOKEN_WBNB);
        _;
    }

    function testReceiveFee_04_summary() public prankUser(PRANK_ADDR) addPlan {
        IWETH9(TOKEN_WBNB).transfer(address(router), 1 ether);

        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, TOKEN_WBNB, 100000000);
        // vm.expectEmit();
        router.execute(commands, inputs);
    }
}
