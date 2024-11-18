// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/console2.sol";
import "forge-std/Script.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {UnsupportedProtocol} from "../src/deploy/UnsupportedProtocol.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {Commands} from "../src/libraries/Commands.sol";
import {ActionConstants} from "pancake-v4-periphery/src/libraries/ActionConstants.sol";

/**
 * 需要配置.env文件，仿照example.env
 * source .env 使配置生效
 *
 *  forge script script/DeployAllocationBscTestnet.s.sol:DeployAllocationBscTestnet -vvvvv \
 *      --rpc-url $RPC_URL \
 *      --broadcast \
 *      --slow \
 *      --verify
 *      --etherscan-api-key $ETHERSCAN_API_KEY
 *
 * 当前是主网相关address配置
 */
contract DeployContract is Script {
    RouterParameters internal params;
    address internal unsupported;

    address constant UNSUPPORTED_PROTOCOL = address(0);
    bytes32 constant BYTES32_ZERO = bytes32(0);

    error Permit2NotDeployed();

    // set values for params and unsupported
    function setUp() public {}

    function run()
        external
        returns (UniversalRouter router, FeeAllocation feeAllocation, RouterParameters memory params)
    {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        feeAllocation = new FeeAllocation();

        params = RouterParameters({
            permit2: 0x31c2F6fcFf4F8759b3Bd5Bf0e1084A055615c768,
            weth9: 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c,
            v2Factory: 0xcA143Ce32Fe78f1f7019d7d551a6402fC5350c73,
            v3Factory: 0x0BFbCF9fa4f9C56B0F40a671Ad40E0805A091865,
            v3Deployer: 0x41ff9AA7e16B8B1a8a8dc4f0eFacd93D02d071c9,
            v2InitCodeHash: 0x00fb7f630766e6a796048ea87d01acd3068e8ff67d078148a3fa3f4a84f69bd5,
            v3InitCodeHash: 0x6ce8eb472fa82df5469c6ab6d485f17c3ad13c8cd7af59b3d4a8026c5ce0f7e2,
            stableFactory: 0x25a55f9f2279A54951133D503490342b50E5cd15,
            stableInfo: 0xf3A6938945E68193271Cad8d6f79B1f878b16Eb1,
            v4Vault: UNSUPPORTED_PROTOCOL,
            v4ClPoolManager: UNSUPPORTED_PROTOCOL,
            v4BinPoolManager: UNSUPPORTED_PROTOCOL,
            v3NFTPositionManager: UNSUPPORTED_PROTOCOL,
            v4ClPositionManager: UNSUPPORTED_PROTOCOL,
            v4BinPositionManager: UNSUPPORTED_PROTOCOL,
            feeAllocation: address(feeAllocation)
        });

        unsupported = address(0x2979d1ea8f04C60423eb7735Cc3ed1BF74b565b8);

        params = RouterParameters({
            permit2: mapUnsupported(params.permit2),
            weth9: mapUnsupported(params.weth9),
            v2Factory: mapUnsupported(params.v2Factory),
            v3Factory: mapUnsupported(params.v3Factory),
            v3Deployer: mapUnsupported(params.v3Deployer),
            v2InitCodeHash: params.v2InitCodeHash,
            v3InitCodeHash: params.v3InitCodeHash,
            stableFactory: mapUnsupported(params.stableFactory),
            stableInfo: mapUnsupported(params.stableInfo),
            v4Vault: mapUnsupported(params.v4Vault),
            v4ClPoolManager: mapUnsupported(params.v4ClPoolManager),
            v4BinPoolManager: mapUnsupported(params.v4BinPoolManager),
            v3NFTPositionManager: mapUnsupported(params.v3NFTPositionManager),
            v4ClPositionManager: mapUnsupported(params.v4ClPositionManager),
            v4BinPositionManager: mapUnsupported(params.v4BinPositionManager),
            feeAllocation: mapUnsupported(params.feeAllocation)
        });

        logParams();
        // returnParams = params;

        router = new UniversalRouter(params);
        console2.log("Universal Router Deployed:", address(router));
        vm.stopBroadcast();
    }

    function logParams() internal view {
        console2.log("permit2:", params.permit2);
        console2.log("weth9:", params.weth9);
        console2.log("v2Factory:", params.v2Factory);
        console2.log("v3Factory:", params.v3Factory);
        console2.log("v3Deployer:", params.v3Deployer);
        console2.log("v2InitCodeHash:");
        console2.logBytes32(params.v2InitCodeHash);
        console2.log("v3InitCodeHash:");
        console2.logBytes32(params.v3InitCodeHash);
        console2.log("stableFactory:", params.stableFactory);
        console2.log("stableInfo:", params.stableInfo);
        console2.log("v4Vault:", params.v4Vault);
        console2.log("v4ClPoolManager:", params.v4ClPoolManager);
        console2.log("v4BinPoolManager:", params.v4BinPoolManager);
        console2.log("v3NFTPositionManager:", params.v3NFTPositionManager);
        console2.log("v4ClPositionManager:", params.v4ClPositionManager);
        console2.log("v4BinPositionManager:", params.v4BinPositionManager);
        console2.log("feeAllocation:", params.feeAllocation);
    }

    function mapUnsupported(address protocol) internal view returns (address) {
        return protocol == address(0) ? unsupported : protocol;
    }
}

FeeAllocation constant feeAllocation = FeeAllocation(payable(0x7D1F065A742924ea600043b33584cDd76Fc6Dd91));
UniversalRouter constant router = UniversalRouter(payable(0x513Edc1ED0AE9D946Aaa1d10feD381Df66fc2f84));
address constant TOKEN_WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
address constant TOKEN_CAKE = 0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82;
address constant TOKEN_LINK = 0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD;
address constant PRANK_ADDR = 0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212;
/**
 * 使用方式仿照Deploy，但是不需要verify相关参数
 */

contract InteractionConfig is Script {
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
        inputs[0] = abi.encode(ActionConstants.ADDRESS_THIS, 10 ether);
        inputs[1] = abi.encode(TOKEN_CAKE, false);
        bytes memory path = abi.encodePacked(TOKEN_WBNB, uint24(100), TOKEN_CAKE);
        inputs[2] = abi.encode(ActionConstants.ADDRESS_THIS, 100000, 0, path, false);
        inputs[3] = abi.encode(false, TOKEN_CAKE, 0);
        inputs[4] = abi.encode(TOKEN_CAKE, ActionConstants.MSG_SENDER, 0);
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
