// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "forge-std/Test.sol";
import {FeeAllocation} from "../src/FeeAllocation.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {RouterParameters} from "../src/base/RouterImmutables.sol";
import "forge-std/console2.sol";

contract HelperConfig is Test {
    address public TOKEN_WBNB;
    address public TOKEN_WBNB_FEED;
    address public TOKEN_CAKE;
    address public TOKEN_CAKE_FEED;
    address public TOKEN_LINK;
    address public TOKEN_LINK_FEED;

    address public OWNER_ADDR = 0xAb61cFE01832627Ad0eEd36BD6257fA2F46B9212;
    address public PRANK_ADDR = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    uint256 public PRANK_KEY = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    address public PRANK_ADDR_2 = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;
    address public PRANK_ADDR_3 = 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC;
    address public PRANK_ADDR_4 = 0x90F79bf6EB2c4f870365E785982E1f101E93b906;
    address public PRANK_ADDR_5 = 0x15d34AAf54267DB7D7c367839AAf71A00a2C6A65;

    address public PARENT_1 = 0x4A20F0eefc762a981f589107d3C3F698f4F032c0;
    address public PARENT_2 = 0x74c5F8C6ffe41AD4789602BDB9a48E6Cad623520;
    address public PARENT_3 = 0xF7adcFbc7202b8BB2488c1c3E0FF93893CB3CC0c;
    address public PARENT_4 = 0x55d398326f99059fF775485246999027B3197955;

    constructor() {
        if (block.chainid == 97) {
            // TEST NET
        } else if (block.chainid == 56) {
            // MAIN NET
            TOKEN_WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
            TOKEN_WBNB_FEED = 0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE;
            TOKEN_CAKE = 0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82;
            TOKEN_CAKE_FEED = 0xB6064eD41d4f67e353768aA239cA86f4F73665a1;
            TOKEN_LINK = 0xF8A0BF9cF54Bb92F17374d9e9A321E6a111a51bD;
            TOKEN_LINK_FEED = 0xca236E327F629f9Fc2c30A4E95775EbF0B89fac8;
        }
    }

    function configInit(FeeAllocation feeAllocation, RouterParameters memory params) public {
        vm.startPrank(OWNER_ADDR);
        // token配置
        //wbnb
        feeAllocation.configToken(TOKEN_WBNB, 100, 5000, 6600, 3);
        // cake
        feeAllocation.configToken(TOKEN_CAKE, 100, 5000, 6600, 3);
        // link
        feeAllocation.configToken(TOKEN_LINK, 100, 5000, 6600, 3);
        // 预言机
        feeAllocation.configFeed(TOKEN_WBNB, TOKEN_WBNB_FEED, 10, 18);
        feeAllocation.configFeed(TOKEN_CAKE, TOKEN_CAKE_FEED, 10, 18);
        feeAllocation.configFeed(TOKEN_LINK, TOKEN_LINK_FEED, 10, 18);

        // 添加计划
        bytes memory points = hex"120f0c0c";
        feeAllocation.addPlan(block.timestamp, block.timestamp + 60 * 60 * 24, 4, points, TOKEN_WBNB, 0);
        feeAllocation.startNewPlan();

        feeAllocation.manageParent(PRANK_ADDR, PARENT_1);
        feeAllocation.manageParent(PARENT_1, PARENT_2);
        feeAllocation.manageParent(PARENT_2, PARENT_3);
        feeAllocation.manageParent(PARENT_3, PARENT_4);
        vm.stopPrank();

        vm.startPrank(PRANK_ADDR);
        vm.deal(PRANK_ADDR, 100 ether);
        deal(TOKEN_WBNB, PRANK_ADDR, 100 ether);
        deal(TOKEN_LINK, PRANK_ADDR, 100 ether);
        deal(TOKEN_CAKE, PRANK_ADDR, 100 ether);
        ERC20(TOKEN_WBNB).approve(address(params.permit2), type(uint256).max);
        ERC20(TOKEN_LINK).approve(address(params.permit2), type(uint256).max);
        ERC20(TOKEN_CAKE).approve(address(params.permit2), type(uint256).max);
        vm.stopPrank();

        vm.deal(PRANK_ADDR_2, 100 ether);
        vm.deal(PRANK_ADDR_3, 100 ether);
        vm.deal(PRANK_ADDR_4, 100 ether);
        vm.deal(PRANK_ADDR_5, 100 ether);
    }
}
