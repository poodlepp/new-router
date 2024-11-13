// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import "forge-std/console2.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {DemoReferral} from "../script/DemoReferral.s.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {IWETH9} from "../src/interfaces/IWETH9.sol";
import {IAllowanceTransfer} from "permit2/src/interfaces/IAllowanceTransfer.sol";
import {Permit2SignatureHelpers} from "pancake-v4-periphery/test/shared/Permit2SignatureHelpers.sol";
import {IPermit2} from "permit2/src/interfaces/IPermit2.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {ActionConstants} from "pancake-v4-periphery/src/libraries/ActionConstants.sol";

contract FeeManagerTest is Test, Permit2SignatureHelpers {
    address constant PRANK_ADDR = 0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212;
    uint256 constant PRANK_KEY = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    address constant TOKEN_WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    address constant TOKEN_LINK = 0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD; // tickspacing=2500
    address constant TOKEN_CAKE = 0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82; // tickspacing=2500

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
        (router, feeAllocation, params) = new DemoReferral().run();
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

        feeAllocation.configToken(address(0), 100, 5000, 6600, 3);
        feeAllocation.configToken(address(TOKEN_WBNB), 100, 5000, 6600, 3);
        feeAllocation.configToken(address(TOKEN_LINK), 100, 5000, 6600, 3);

        feeAllocation.configFeed(address(TOKEN_WBNB), address(0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE), 10, 18);
        feeAllocation.configFeed(address(TOKEN_LINK), address(0xca236E327F629f9Fc2c30A4E95775EbF0B89fac8), 10, 18);
        bytes memory points = hex"120f";
        feeAllocation.addPlan(block.timestamp, block.timestamp + 60 * 60 * 24, 2, points, TOKEN_WBNB, 0);

        vm.deal(PRANK_ADDR, 20 ether);
        deal(TOKEN_WBNB, PRANK_ADDR, 10 ether);
        deal(TOKEN_LINK, PRANK_ADDR, 10 ether);
        deal(TOKEN_CAKE, PRANK_ADDR, 10 ether);
        ERC20(TOKEN_WBNB).approve(address(params.permit2), type(uint256).max);
        ERC20(TOKEN_LINK).approve(address(params.permit2), type(uint256).max);
        ERC20(TOKEN_CAKE).approve(address(params.permit2), type(uint256).max);
        vm.stopPrank();
    }

    // 基本调用
    function testManager_feeProcess_01() public prankUser(PRANK_ADDR) {
        vm.deal(PRANK_ADDR, 1 ether);
        bytes memory commands = abi.encodePacked(bytes1(uint8(Commands.REFERRAL)));
        bytes[] memory inputs = new bytes[](1);
        inputs[0] = abi.encode(false, address(0), 100000000);
        router.execute{value: 0.01 ether}(commands, inputs);

        // assertEq(feeAllocation.userBalances(address(0), PRANK_ADDR), 5000);

        // console2.log("owner balance  ", feeAllocation.userBalances(address(0), PRANK_ADDR));
        // console2.log(
        //     "parent1 balance  ",
        //     feeAllocation.userBalances(address(0), address(0x4A20F0eefc762a981f589107d3C3F698f4F032c0))
        // );
        // console2.log(
        //     "parent2 balance  ",
        //     feeAllocation.userBalances(address(0), address(0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520))
        // );
        // console2.log(
        //     "parent3 balance  ",
        //     feeAllocation.userBalances(address(0), address(0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c))
        // );
        // console2.log(
        //     "parent4 balance  ",
        //     feeAllocation.userBalances(address(0), address(0x55d398326f99059fF775485246999027B3197955))
        // );

        // console2.log("reward pool balance  ", feeAllocation.rewardPool(address(0)));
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
        inputs[0] = abi.encode(address(router), 10 ether);
        inputs[1] = abi.encode(TOKEN_LINK, false);
        bytes memory path = abi.encodePacked(TOKEN_WBNB, uint24(500), TOKEN_LINK);
        inputs[2] = abi.encode(ActionConstants.ADDRESS_THIS, 9 ether, 0, path, false);
        inputs[3] = abi.encode(false, TOKEN_LINK, 0);
        inputs[4] = abi.encode(TOKEN_LINK, PRANK_ADDR, 0);
        // vm.expectEmit();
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
        inputs[2] = abi.encode(ActionConstants.ADDRESS_THIS, 8 ether, 0, path, true);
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
