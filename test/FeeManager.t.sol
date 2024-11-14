// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "forge-std/console2.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {TestDeployScript} from "../script/TestDeployScript.s.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {IWETH9} from "../src/interfaces/IWETH9.sol";
import {IAllowanceTransfer} from "permit2/src/interfaces/IAllowanceTransfer.sol";
import {Permit2SignatureHelpers} from "pancake-v4-periphery/test/shared/Permit2SignatureHelpers.sol";
import {IPermit2} from "permit2/src/interfaces/IPermit2.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {ActionConstants} from "pancake-v4-periphery/src/libraries/ActionConstants.sol";
import {HelperConfig} from "./HelperConfig.sol";

contract FeeManagerTest is Test, Permit2SignatureHelpers {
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

    // 基本调用
    function testManager_feeProcess_01() public prankUser(PRANK_ADDR) {
        vm.deal(PRANK_ADDR, 1 ether);
        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, address(0), 100000000);
        router.execute{value: 0.01 ether}(commands, inputs);
    }

    function testManager_feeProcess_02() public prankUser(PRANK_ADDR) {
        bytes memory commands = abi.encodePacked(
            bytes1(uint8(Commands.WRAP_ETH)), bytes1(uint8(Commands.V3_SWAP_EXACT_IN)), bytes1(uint8(Commands.REFERRAL))
        );
        // V3_SWAP_EXACT_IN
        bytes[] memory inputs = new bytes[](3);
        inputs[0] = abi.encode(address(router), 100000000);
        bytes memory path = abi.encodePacked(TOKEN_WBNB, uint24(500), TOKEN_LINK);
        inputs[1] = abi.encode(PRANK_ADDR, 90000000, 0, path, false);
        inputs[2] = abi.encode(false, TOKEN_WBNB, 100000000);
        // vm.expectEmit();
        router.execute{value: 1 ether}(commands, inputs);
        // assert
    }

    function testManager_feeProcess_05() public prankUser(PRANK_ADDR) {
        bytes memory commands = abi.encodePacked(
            bytes1(uint8(Commands.WRAP_ETH)),
            bytes1(uint8(Commands.RECORD_BALANCE)),
            bytes1(uint8(Commands.V3_SWAP_EXACT_IN)),
            bytes1(uint8(Commands.REFERRAL)),
            bytes1(uint8(Commands.SWEEP))
        );
        // V3_SWAP_EXACT_IN
        bytes[] memory inputs = new bytes[](5);
        inputs[0] = abi.encode(address(router), 1000000);
        inputs[1] = abi.encode(TOKEN_LINK, false);
        bytes memory path = abi.encodePacked(TOKEN_WBNB, uint24(500), TOKEN_LINK);
        inputs[2] = abi.encode(ActionConstants.ADDRESS_THIS, 900000, 0, path, false);
        inputs[3] = abi.encode(false, TOKEN_LINK, 0);
        inputs[4] = abi.encode(TOKEN_LINK, PRANK_ADDR, 0);
        // vm.expectEmit();
        router.execute{value: 10 ether}(commands, inputs);
        router.execute{value: 10 ether}(commands, inputs);
        router.execute{value: 10 ether}(commands, inputs);
        router.execute{value: 10 ether}(commands, inputs);
        // assert
    }

    function testManager_feeProcess_03() public prankUser(PRANK_ADDR) {
        IWETH9(TOKEN_WBNB).transfer(address(router), 1 ether);

        bytes memory commands =
            abi.encodePacked(bytes1(uint8(Commands.V3_SWAP_EXACT_IN)), bytes1(uint8(Commands.REFERRAL)));
        // V3_SWAP_EXACT_IN
        bytes[] memory inputs = new bytes[](2);
        bytes memory path = abi.encodePacked(TOKEN_WBNB, uint24(500), TOKEN_LINK);
        inputs[0] = abi.encode(PRANK_ADDR, 90000000, 0, path, false);
        inputs[1] = abi.encode(false, TOKEN_WBNB, 100000000);
        // vm.expectEmit();
        router.execute(commands, inputs);
        // assert
    }

    function testManager_feeProcess_06() public prankUser(PRANK_ADDR) {
        IWETH9(TOKEN_WBNB).transfer(address(router), 10 ether);

        bytes memory commands = abi.encodePacked(
            bytes1(uint8(Commands.RECORD_BALANCE)),
            bytes1(uint8(Commands.V3_SWAP_EXACT_IN)),
            bytes1(uint8(Commands.REFERRAL)),
            bytes1(uint8(Commands.SWEEP))
        );
        // V3_SWAP_EXACT_IN
        bytes[] memory inputs = new bytes[](4);
        inputs[0] = abi.encode(TOKEN_LINK, false);
        bytes memory path = abi.encodePacked(TOKEN_WBNB, uint24(500), TOKEN_LINK);
        inputs[1] = abi.encode(ActionConstants.ADDRESS_THIS, 10 ether, 0, path, false);
        inputs[2] = abi.encode(false, TOKEN_LINK, 0);
        inputs[3] = abi.encode(TOKEN_LINK, PRANK_ADDR, 0);
        // vm.expectEmit();
        router.execute(commands, inputs);
        // assert

        console2.log("owner link balance  ", feeAllocation.userBalances(TOKEN_LINK, PRANK_ADDR));
        console2.log("sender link balance  ", ERC20(TOKEN_LINK).balanceOf(PRANK_ADDR));
    }

    function testManager_feeProcess_04() public prankUser(PRANK_ADDR) {
        bytes memory commands = abi.encodePacked(
            bytes1(uint8(Commands.PERMIT2_PERMIT)),
            bytes1(uint8(Commands.V3_SWAP_EXACT_IN)),
            bytes1(uint8(Commands.REFERRAL)),
            bytes1(uint8(Commands.UNWRAP_WETH))
        );
        // V3_SWAP_EXACT_IN
        bytes[] memory inputs = new bytes[](4);
        bytes memory path = abi.encodePacked(TOKEN_LINK, uint24(2500), TOKEN_WBNB);
        inputs[0] = assemblePermitBytes(TOKEN_LINK);
        inputs[1] = abi.encode(PRANK_ADDR, 8 ether, 0, path, true);
        inputs[2] = abi.encode(true, TOKEN_LINK, 1 ether);
        inputs[3] = abi.encode(PRANK_ADDR, 0);
        // vm.expectEmit();
        router.execute(commands, inputs);
        // assert
    }

    function testManager_feeProcess_07() public prankUser(PRANK_ADDR) {
        bytes memory commands = abi.encodePacked(
            bytes1(uint8(Commands.RECORD_BALANCE)),
            bytes1(uint8(Commands.PERMIT2_PERMIT)),
            bytes1(uint8(Commands.V3_SWAP_EXACT_IN)),
            bytes1(uint8(Commands.REFERRAL)),
            bytes1(uint8(Commands.UNWRAP_WETH))
        );
        // V3_SWAP_EXACT_IN
        bytes[] memory inputs = new bytes[](5);
        bytes memory path = abi.encodePacked(TOKEN_LINK, uint24(2500), TOKEN_WBNB);
        inputs[0] = abi.encode(TOKEN_WBNB, false);
        inputs[1] = assemblePermitBytes(TOKEN_LINK);
        inputs[2] = abi.encode(ActionConstants.ADDRESS_THIS, 800000, 0, path, true);
        inputs[3] = abi.encode(false, TOKEN_WBNB, 0);
        inputs[4] = abi.encode(PRANK_ADDR, 0);
        // vm.expectEmit();
        router.execute(commands, inputs);
        // assert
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
}
