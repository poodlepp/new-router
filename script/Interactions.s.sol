// SPDX-Licence-Indentifier: MIT
pragma solidity ^0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {ActionConstants} from "pancake-v4-periphery/src/libraries/ActionConstants.sol";

FeeAllocation constant feeAllocation = FeeAllocation(payable(0x7D1F065A742924ea600043b33584cDd76Fc6Dd91));
UniversalRouter constant router = UniversalRouter(payable(0x513Edc1ED0AE9D946Aaa1d10feD381Df66fc2f84));
address constant TOKEN_WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
address constant TOKEN_CAKE = 0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82;
address constant TOKEN_LINK = 0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD;
address constant PRANK_ADDR = 0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212;
/**
 * 使用方式仿照Deploy，但是不需要verify相关参数
 */

contract Interactions is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        // token配置
        //wbnb
        feeAllocation.configToken(address(0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c), 100, 5000, 6600, 3);
        // cake
        feeAllocation.configToken(address(0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82), 100, 5000, 6600, 3);
        // link
        // feeAllocation.configToken(address(0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD), 100, 5000, 6600, 3);
        // 预言机
        feeAllocation.configFeed(
            address(0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c),
            address(0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE),
            10,
            18
        );
        feeAllocation.configFeed(
            address(0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82),
            address(0xB6064eD41d4f67e353768aA239cA86f4F73665a1),
            10,
            18
        );
        // feeAllocation.configFeed(
        //     address(0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD),
        //     address(0xca236E327F629f9Fc2c30A4E95775EbF0B89fac8),
        //     10,
        //     18
        // );

        // 添加计划
        bytes memory points = hex"120f0c0c";
        feeAllocation.addPlan(
            block.timestamp,
            block.timestamp + 60 * 60 * 24,
            4,
            points,
            address(0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c),
            0
        );
        feeAllocation.startNewPlan();

        feeAllocation.manageParent(PRANK_ADDR, address(0x4A20F0eefc762a981f589107d3C3F698f4F032c0));
        feeAllocation.manageParent(
            address(0x4A20F0eefc762a981f589107d3C3F698f4F032c0), address(0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520)
        );
        feeAllocation.manageParent(
            address(0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520), address(0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c)
        );
        // feeAllocation.manageParent(
        //     address(0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c), address(0x55d398326f99059fF775485246999027B3197955)
        // );

        vm.stopBroadcast();
    }
}

contract InteractionSwapCake is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        bytes memory commands = abi.encodePacked(
            bytes1(uint8(Commands.WRAP_ETH)),
            bytes1(uint8(Commands.RECORD_BALANCE)),
            bytes1(uint8(Commands.V3_SWAP_EXACT_IN)),
            bytes1(uint8(Commands.REFERRAL)),
            bytes1(uint8(Commands.SWEEP)),
            bytes1(uint8(Commands.UNWRAP_WETH))
        );

        // V3_SWAP_EXACT_IN
        bytes[] memory inputs = new bytes[](6);
        inputs[0] = abi.encode(address(router), 10 ether);
        inputs[1] = abi.encode(TOKEN_CAKE, false);
        bytes memory path = abi.encodePacked(TOKEN_WBNB, uint24(100), TOKEN_CAKE);
        inputs[2] = abi.encode(ActionConstants.ADDRESS_THIS, 100000, 0, path, false);
        inputs[3] = abi.encode(false, TOKEN_CAKE, 0);
        inputs[4] = abi.encode(TOKEN_CAKE, PRANK_ADDR, 0);
        inputs[5] = abi.encode(ActionConstants.MSG_SENDER, 0);
        // vm.expectEmit();
        router.execute{value: 10 ether}(commands, inputs);
        // assert
        vm.stopBroadcast();
    }
}

contract InteractionSwapLink is Script {
    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        bytes memory commands = abi.encodePacked(
            bytes1(uint8(Commands.WRAP_ETH)),
            bytes1(uint8(Commands.RECORD_BALANCE)),
            bytes1(uint8(Commands.V3_SWAP_EXACT_IN)),
            bytes1(uint8(Commands.REFERRAL)),
            bytes1(uint8(Commands.SWEEP)),
            bytes1(uint8(Commands.UNWRAP_WETH))
        );

        // V3_SWAP_EXACT_IN
        bytes[] memory inputs = new bytes[](6);
        inputs[0] = abi.encode(address(router), 10 ether);
        inputs[1] = abi.encode(TOKEN_LINK, false);
        bytes memory path = abi.encodePacked(TOKEN_WBNB, uint24(500), TOKEN_LINK);
        inputs[2] = abi.encode(ActionConstants.ADDRESS_THIS, 1 ether, 0, path, false);
        inputs[3] = abi.encode(false, TOKEN_LINK, 0);
        inputs[4] = abi.encode(TOKEN_LINK, PRANK_ADDR, 0);
        inputs[5] = abi.encode(ActionConstants.MSG_SENDER, 0);
        // vm.expectEmit();
        router.execute{value: 10 ether}(commands, inputs);
        // assert
        vm.stopBroadcast();
    }
}
