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
        //wbnb
        feeAllocation.configToken(address(0xae13d989daC2f0dEbFf460aC112a837C89BAa7cd), 100, 5000, 6600, 3);
        // cake
        feeAllocation.configToken(address(0xF9f93cF501BFaDB6494589Cb4b4C15dE49E85D0e), 100, 5000, 6600, 3);
        // eth
        feeAllocation.configToken(address(0x8BaBbB98678facC7342735486C851ABD7A0d17Ca), 100, 5000, 6600, 3);
        // 预言机
        feeAllocation.configFeed(
            address(0xae13d989daC2f0dEbFf460aC112a837C89BAa7cd),
            address(0x2514895c72f50D8bd4B4F9b1110F0D6bD2c97526),
            10,
            18
        );
        feeAllocation.configFeed(
            address(0xF9f93cF501BFaDB6494589Cb4b4C15dE49E85D0e),
            address(0x81faeDDfeBc2F8Ac524327d70Cf913001732224C),
            10,
            18
        );
        feeAllocation.configFeed(
            address(0x8BaBbB98678facC7342735486C851ABD7A0d17Ca),
            address(0x143db3CEEfbdfe5631aDD3E50f7614B6ba708BA7),
            10,
            18
        );

        // 添加计划
        bytes memory points = hex"120f0c0c";
        feeAllocation.addPlan(
            block.timestamp,
            block.timestamp + 60 * 60 * 24,
            4,
            points,
            address(0xae13d989daC2f0dEbFf460aC112a837C89BAa7cd),
            0
        );

        vm.stopBroadcast();
    }
}
