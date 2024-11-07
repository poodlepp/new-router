// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import "../../src/FeeAllocation.sol";

contract MockFeeAllocation is FeeAllocation {
    function mockSummarySwap(address sender, address token, uint256 amount) public {
        summarySwap(sender, token, amount);
    }

    function mockClearRanking() public {
        clearRanking();
    }

    function mockGetUsdValue(address token, uint256 amount) public view returns (uint256) {
        FeedConfig memory config = priceFeed(token);
        return _getUsdValue(config, amount);
    }
}
