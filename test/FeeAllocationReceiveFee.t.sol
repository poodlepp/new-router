// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {TestDeployScript} from "../script/TestDeployScript.s.sol";
import "forge-std/Script.sol";
import {WETH} from "solmate/src/tokens/WETH.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {IWETH9} from "../src/interfaces/IWETH9.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {IAllowanceTransfer} from "permit2/src/interfaces/IAllowanceTransfer.sol";
import {Permit2SignatureHelpers} from "pancake-v4-periphery/test/shared/Permit2SignatureHelpers.sol";
import {IPermit2} from "permit2/src/interfaces/IPermit2.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {HelperConfig} from "./HelperConfig.sol";

contract FeeAllocationReceiveFeeTest is Test, Permit2SignatureHelpers {
    address private PRANK_ADDR;
    uint256 private PRANK_KEY;

    address private TOKEN_WBNB;
    address private TOKEN_LINK;
    address private TOKEN_CAKE;

    TestDeployScript testDeployScript;
    UniversalRouter router;
    FeeAllocation feeAllocation;
    RouterParameters params;
    HelperConfig helperConfig;

    modifier prankUser(address user) {
        vm.startPrank(user);
        _;
        vm.stopPrank();
    }

    function setUp() public {
        vm.createSelectFork(vm.envString("FORK_URL"), 43588389);
        testDeployScript = new TestDeployScript();
        (router, feeAllocation, params) = testDeployScript.run();
        helperConfig = new HelperConfig();

        // vm.startPrank(helperConfig.OWNER_ADDR());
        helperConfig.configInit(feeAllocation, params);
        PRANK_ADDR = helperConfig.PRANK_ADDR();
        PRANK_KEY = helperConfig.PRANK_KEY();
        TOKEN_WBNB = helperConfig.TOKEN_WBNB();
        TOKEN_LINK = helperConfig.TOKEN_LINK();
        TOKEN_CAKE = helperConfig.TOKEN_CAKE();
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

    function testReceiveFee_04_summary() public prankUser(PRANK_ADDR) {
        IWETH9(TOKEN_WBNB).transfer(address(router), 1 ether);

        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, TOKEN_WBNB, 100000000);
        // vm.expectEmit();
        router.execute(commands, inputs);
    }
}
