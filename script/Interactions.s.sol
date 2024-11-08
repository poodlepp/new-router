// SPDX-Licence-Indentifier: MIT
pragma solidity ^0.8.26;

import {Script, console} from "forge-std/Script.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";

/**
 * 使用方式仿照Deploy，但是不需要verify相关参数
 */
contract Interactions is Script {
    FeeAllocation feeAllocation = FeeAllocation(payable(0x5eBf5876aAf9e2E4D8d919aB13517326834b6b0D));

    function run() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        // token配置
        feeAllocation.configToken(address(0x123), 100, 5000, 6600, 3);
        // 预言机
        feeAllocation.configFeed(address(0x123), address(0x456), 10, 18);
        // 添加计划
        bytes memory points = hex"120f0c0c";
        feeAllocation.addPlan(block.timestamp, block.timestamp + 60 * 60 * 24, 4, points, address(0x123));

        vm.stopBroadcast();
    }
}
