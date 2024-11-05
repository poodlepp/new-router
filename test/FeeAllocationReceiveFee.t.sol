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

contract FeeAllocationReceiveFeeTest is Test, Permit2SignatureHelpers {
    address constant PRANK_ADDR = 0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212;

    address constant TOKEN_WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    address constant TOKEN_AVAX = 0x1CE0c2827e2eF14D5C4f29a091d735A204794041; // tickspacing=2500,10000
    address constant TOKEN_USDC = 0x8965349fb649A33a30cbFDa057D8eC2C48AbE2A2;
    address constant TOKEN_TRON = 0xCE7de646e7208a4Ef112cb6ed5038FA6cC6b12e3; // tickspacing=500,2500,10000
    address constant TOKEN_LINK = 0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD; // tickspacing=500,2500,10000

    DemoReferral demoReferral;
    UniversalRouter router;
    FeeAllocation feeAllocation;
    RouterParameters params;

    modifier prankUser() {
        vm.startPrank(PRANK_ADDR);
        _;
        vm.stopPrank();
    }

    function setUp() public {
        vm.createSelectFork(vm.envString("FORK_URL"), 43588389);
        demoReferral = new DemoReferral();
        (router, feeAllocation, params) = demoReferral.run();

        vm.startPrank(PRANK_ADDR);
        feeAllocation.manageParent(
            address(0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212), address(0x4A20F0eefc762a981f589107d3C3F698f4F032c0)
        );
        feeAllocation.manageParent(
            address(0x4A20F0eefc762a981f589107d3C3F698f4F032c0), address(0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520)
        );
        feeAllocation.manageParent(
            address(0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520), address(0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c)
        );
        feeAllocation.manageParent(
            address(0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c), address(0x55d398326f99059fF775485246999027B3197955)
        );

        feeAllocation.configToken(address(0), 100, 5000, 6600, 3, address(0));
        feeAllocation.configToken(address(TOKEN_WBNB), 100, 5000, 6600, 3, address(0));
        vm.stopPrank();
    }

    function testReceiveFee_01_bnb() public prankUser {
        vm.deal(PRANK_ADDR, 1 ether);
        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, address(0), 100000000);
        // vm.expectEmit();
        router.execute{value: 0.01 ether}(commands, inputs);

        //asserts
    }

    function testReceiveFee_02_wbnb() public prankUser {
        // 使用 vm.store 设置 PRANK_ADDR 的 USDT 余额
        // bytes32 balanceSlot = keccak256(abi.encode(PRANK_ADDR, uint256(2))); // 假设 USDT 余额在 slot 2
        // vm.store(USDT_ADDR, balanceSlot, bytes32(uint256(1000 * 10 ** 6))); // 设置余额为 1000 USDT

        vm.deal(PRANK_ADDR, 2 ether);
        IWETH9(TOKEN_WBNB).deposit{value: 1 ether}();

        IWETH9(TOKEN_WBNB).approve(address(router), 1 ether);

        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, TOKEN_WBNB, 100000000);
        // vm.expectEmit();
        router.execute(commands, inputs);

        //asserts
    }

    function testReceiveFee_03_wbnb_permit() public {
        // (address charlie, uint256 charliePK) = makeAddrAndKey("charlie");
        address charlie = address(0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266);
        uint256 charliePK = uint256(0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80);
        vm.deal(charlie, 2 ether);
        vm.startPrank(charlie);
        IWETH9(TOKEN_WBNB).deposit{value: 1 ether}();
        IWETH9(TOKEN_WBNB).approve(address(params.permit2), 1 ether);

        // pre-req:
        uint160 permitAmount = type(uint160).max;
        uint48 permitExpiration = uint48(block.timestamp + 10e18);
        uint48 permitNonce = 0;

        IAllowanceTransfer.PermitSingle memory permit =
            defaultERC20PermitAllowance(address(TOKEN_WBNB), permitAmount, permitExpiration, permitNonce);
        permit.spender = address(router);
        bytes memory sig = getPermitSignature(permit, charliePK, IPermit2(params.permit2).DOMAIN_SEPARATOR());

        //execute
        vm.startPrank(charlie);
        bytes memory commands =
            abi.encodePacked(bytes1(uint8(Commands.PERMIT2_PERMIT)), bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](2);
        // token amount expiration nonce  spender  sigDeadline
        inputs[0] = abi.encode(permit, sig);
        inputs[1] = abi.encode(true, TOKEN_WBNB, 100000000);
        // vm.expectEmit();
        router.execute(commands, inputs);
        vm.stopPrank();

        //asserts
        console2.log("owner balance  ", feeAllocation.userBalances(TOKEN_WBNB, PRANK_ADDR));
    }
}
