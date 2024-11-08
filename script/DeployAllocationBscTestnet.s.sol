// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/console2.sol";
import "forge-std/Script.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import {UnsupportedProtocol} from "../src/deploy/UnsupportedProtocol.sol";
import {UniversalRouter} from "../src/UniversalRouter.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";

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
 */
contract DeployAllocationBscTestnet is Script {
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
            weth9: 0xae13d989daC2f0dEbFf460aC112a837C89BAa7cd,
            v2Factory: 0x6725F303b657a9451d8BA641348b6761A6CC7a17,
            v3Factory: 0x0BFbCF9fa4f9C56B0F40a671Ad40E0805A091865,
            v3Deployer: 0x41ff9AA7e16B8B1a8a8dc4f0eFacd93D02d071c9,
            v2InitCodeHash: 0xd0d4c4cd0848c93cb4fd1f498d7013ee6bfb25783ea21593d5834f5d250ece66,
            v3InitCodeHash: 0x6ce8eb472fa82df5469c6ab6d485f17c3ad13c8cd7af59b3d4a8026c5ce0f7e2,
            stableFactory: 0xe6A00f8b819244e8Ab9Ea930e46449C2F20B6609,
            stableInfo: 0x0A548d59D04096Bc01206D58C3D63c478e1e06dB,
            v4Vault: 0x0a125Bb36e409957Ed951eF1FBe20e81D682EAb6,
            v4ClPoolManager: 0x26Ca53c8C5CE90E22aA1FadDA68AB9a08f7BA06f,
            v4BinPoolManager: 0x1DF0be383e9d17DA4448E57712849aBE5b3Fa33b,
            v3NFTPositionManager: 0x427bF5b37357632377eCbEC9de3626C71A5396c1,
            v4ClPositionManager: 0x095bd2cf90ef113aa8c53904cE54C17f4583046d,
            v4BinPositionManager: 0x26008c91a2D47147d6739db3fFd3598A27da859d,
            feeAllocation: address(feeAllocation)
        });

        unsupported = address(0xe4da88F38C11C1450c720b8aDeDd94956610a4e5);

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
