// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.26;

import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/interfaces/AggregatorV3Interface.sol";
import {BipsLibrary} from "pancake-v4-periphery/src/libraries/BipsLibrary.sol";
import {IFeeAllocationCallback} from "./interfaces/IFeeAllocationCallback.sol";
import {IERC20Minimal} from "pancake-v4-core/src/interfaces/IERC20Minimal.sol";
import {SafeTransferLib} from "solmate/src/utils/SafeTransferLib.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import "forge-std/console2.sol";

abstract contract FeeSummary is Ownable {
    error FeeSummary_EndTimeOfPlanIllegal();
    error FeeSummary_PlanSizeIllegal(uint256 size);
    error FeeSummary_CurrentPlanNotFinished();
    error FeeSummary_PlanStatusIllegal();
    error FeeSummary_PlanCantDisabled();

    uint256 private constant PRECISION = 1e18;
    uint256 private constant ADDITIONAL_FEED_PRECISION = 1e10;

    enum StatusSet {
        Waiting,
        Disabled,
        Useful,
        Expired
    }

    //操作频率较低，不进行pack优化
    struct Plan {
        uint256 plan_id;
        uint256 startTime;
        uint256 endTime;
        uint256 size;
        bytes points;
        address token;
        uint256 amount;
        //待开启，失效，执行中，已结束
        StatusSet status;
    }

    struct FeedConfig {
        address feed;
        /**
         * summary中统一保留18位，需要补足的位数
         * 例如：feedDecimals=8, additionalFeedPrecision=10
         */
        uint8 additionalFeedPrecision;
        // token decimals
        uint8 tokenDecimals;
    }

    struct Relation {
        address prev;
        address next;
    }

    bytes constant DEFAULT_POINTS = hex"120f0c0505050505050502020202020202020202";
    uint256 constant DEFAULT_SIZE = 20;

    // price feed
    mapping(address => FeedConfig) private price_feeds;
    //余额 所有plan复用
    mapping(address => uint256) private pri_summary;
    // 排名
    address constant RANK_HEAD = address(1);
    address public rank_tail;
    uint16 public rank_size = 1;
    mapping(address => Relation) private ranking;
    //plan id
    uint256 public s_current_plan_id;
    uint256 private s_newest_plan_id;
    mapping(uint256 => Plan) private plans;

    event PlanAdded(uint256 indexed planId, address indexed token, uint256 size, uint256 startTime, uint256 endTime);
    event PlanStarted(uint256 indexed planId);
    event PlanExpired(uint256 indexed planId);
    event PlanDisabled(uint256 indexed planId);
    event NewFeedConfig(
        address indexed token, address indexed feed, uint8 additionalFeedPrecision, uint8 tokenDecimals
    );

    fallback() external payable virtual {}
    receive() external payable virtual {}

    /**
     * @notice Adds a new plan with the specified parameters.
     * @param startTime The start time of the plan in Unix timestamp.
     * @param endTime The end time of the plan in Unix timestamp.
     * @param size The size or amount associated with the plan.
     * @param points The points data associated with the plan, provided as calldata.
     * @param token The address of the token associated with the plan.
     * @param amount The amount associated with the plan, zero will be ok.
     */
    function addPlan(
        uint256 startTime,
        uint256 endTime,
        uint256 size,
        bytes calldata points,
        address token,
        uint256 amount
    ) external onlyOwner returns (uint256 new_plan_id) {
        console2.log("endtime:", endTime, "block.timestamp:", block.timestamp);
        if (endTime <= block.timestamp) {
            revert FeeSummary_EndTimeOfPlanIllegal();
        }
        if (size < 1 || size > 50) {
            revert FeeSummary_PlanSizeIllegal(size);
        }
        new_plan_id = ++s_newest_plan_id;

        Plan memory plan = Plan(new_plan_id, startTime, endTime, size, points, token, amount, StatusSet.Waiting);
        plans[new_plan_id] = plan;
        emit PlanAdded(new_plan_id, token, size, startTime, endTime);
    }

    function disablePlan(uint256 planId) external onlyOwner {
        Plan storage plan = plans[planId];
        if (plan.plan_id != 0) {
            if (plan.status == StatusSet.Waiting) {
                plan.status = StatusSet.Disabled;
                emit PlanDisabled(planId);
                return;
            }
        }
        revert FeeSummary_PlanCantDisabled();
    }

    function startNewPlan() external {
        console2.log("startnewplan  current:", s_current_plan_id);
        uint256 current_id = s_current_plan_id;
        Plan storage plan = plans[current_id];
        console2.log("plan ", plan.plan_id);
        console2.log("status ", uint256(plan.status));
        if (plan.plan_id != 0) {
            if (plan.status == StatusSet.Useful) {
                if (plan.endTime <= block.timestamp) {
                    endPlan();
                    plan.status = StatusSet.Expired;
                    emit PlanExpired(plan.plan_id);
                } else {
                    revert FeeSummary_CurrentPlanNotFinished();
                }
            }
        }

        // start new plan
        while (true) {
            ++current_id;
            console2.log("try new planid ", current_id);
            Plan storage nextPlan = plans[current_id];
            console2.log("plan ", nextPlan.plan_id);
            // console2.log("status ", nextPlan.status);
            // console2.log("status ", nextPlan.status);
            if (nextPlan.plan_id == 0) {
                break;
            }
            if (nextPlan.status == StatusSet.Waiting) {
                if (nextPlan.startTime > block.timestamp) {
                    break;
                } else if (nextPlan.endTime > block.timestamp) {
                    nextPlan.status = StatusSet.Useful;
                    s_current_plan_id = current_id;
                    emit PlanStarted(current_id);
                    break;
                } else {
                    nextPlan.status = StatusSet.Expired;
                    s_current_plan_id = current_id;
                    emit PlanExpired(current_id);
                    continue;
                }
            } else if (nextPlan.status == StatusSet.Disabled) {
                s_current_plan_id = current_id;
                continue;
            } else {
                revert FeeSummary_PlanStatusIllegal();
            }
        }
    }

    function configFeed(address token, address feed, uint8 additionalFeedPrecision, uint8 tokenDecimals)
        public
        onlyOwner
    {
        if (additionalFeedPrecision == 0) {
            additionalFeedPrecision = 10;
        }
        if (tokenDecimals == 0) {
            tokenDecimals = 18;
        }
        price_feeds[token] = FeedConfig(feed, additionalFeedPrecision, tokenDecimals);
        emit NewFeedConfig(token, feed, additionalFeedPrecision, tokenDecimals);
    }

    function endPlan() internal {
        address[] memory ranks = getRanking();
        allocateBonus(ranks, plans[s_current_plan_id]);
        clearRanking();
    }

    /**
     * @dev Allocates bonus to the given ranks based on the specified plan.
     * @param ranks An array of addresses representing the ranks to allocate the bonus to.
     * @param plan A Plan struct which contains the bonus allocation details.
     */
    function allocateBonus(address[] memory ranks, Plan memory plan) internal virtual;

    /**
     * @dev update the summary of sender in usd.
     * @param sender The address of the sender initiating the swap.
     * @param token The address of the token being swapped.
     * @param amount The amount of tokens being swapped.
     */
    function summarySwap(address sender, address token, uint256 amount) internal {
        Plan storage currentPlan = plans[s_current_plan_id];
        FeedConfig memory feedConfig = price_feeds[token];

        if (feedConfig.feed != address(0) && currentPlan.status == StatusSet.Useful) {
            uint256 usdValue = _getUsdValue(feedConfig, amount);
            uint256 summary = pri_summary[sender];
            uint256 plan_id = summary >> 240;
            summary = summary & 0x0000ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;
            if (plan_id == s_current_plan_id) {
                summary = (s_current_plan_id << 240) + summary + usdValue;
            } else {
                summary = (s_current_plan_id << 240) + usdValue;
            }
            console2.log("sender summary:", summary);

            pri_summary[sender] = summary;

            uint256 tail_summary = pri_summary[rank_tail];
            if (rank_size < (currentPlan.size + 1) || summary > tail_summary) {
                updateRanking(sender, summary, tail_summary);
            }
        }
    }

    /**
     * @dev Updates the ranking based on the provided summary.
     * @param sender The address of the sender initiating the update.
     * @param summary The summary value used for updating the ranking.
     * @param tail_summary The summary of tail address.
     */
    function updateRanking(address sender, uint256 summary, uint256 tail_summary) internal {
        console2.log("update ranking");
        if (rank_size == 1) {
            ranking[RANK_HEAD].next = sender;
            ranking[sender] = Relation(RANK_HEAD, address(0));
            rank_tail = sender;
            ++rank_size;
            return;
        }

        Relation memory start_relation = ranking[sender];
        if (start_relation.prev == RANK_HEAD) {
            console2.log("prev is head");
            return;
        } else if (start_relation.prev != address(0)) {
            console2.log("prev is not 0");
            if (pri_summary[start_relation.prev] < summary) {
                ranking[start_relation.prev].next = start_relation.next;
                if (start_relation.next != address(0)) {
                    ranking[start_relation.next].prev = start_relation.prev;
                } else {
                    rank_tail = start_relation.prev;
                }
            } else {
                return;
            }
        } else if (summary <= tail_summary) {
            console2.log("new tail");
            Relation storage tail_relation = ranking[rank_tail];
            tail_relation.next = sender;
            ranking[sender] = Relation(rank_tail, address(0));
            rank_tail = sender;
            ++rank_size;
            return;
        } else {
            console2.log("need insert");
            start_relation = ranking[rank_tail];
            ++rank_size;
        }
        while (start_relation.prev != RANK_HEAD && pri_summary[start_relation.prev] < summary) {
            start_relation = ranking[start_relation.prev];
        }
        Relation storage position_prev = ranking[start_relation.prev];
        Relation storage position_sender = ranking[sender];
        Relation storage position_next = ranking[position_prev.next];
        position_sender.prev = start_relation.prev;
        position_sender.next = position_prev.next;
        position_prev.next = sender;
        position_next.prev = sender;

        if (rank_size > (plans[s_current_plan_id].size + 1)) {
            address new_tail = ranking[rank_tail].prev;
            delete ranking[rank_tail];

            Relation storage tail_relation = ranking[new_tail];
            tail_relation.next = address(0);
            rank_tail = new_tail;

            --rank_size;
        }
    }

    function clearRanking() internal {
        address head = ranking[RANK_HEAD].next;
        while (head != address(0)) {
            address tmp = ranking[head].next;
            delete ranking[head];
            head = tmp;
        }
        ranking[RANK_HEAD].next = address(0);
        rank_tail = address(0);
        rank_size = 1;
    }

    /**
     * @dev Calculates the USD value of a given amount based on the provided feed configuration.
     * @param feedConfig The configuration of the price feed to use for conversion.
     * @param amount The amount to convert to USD value.
     * @return The USD value of the given amount.
     */
    function _getUsdValue(FeedConfig memory feedConfig, uint256 amount) internal view returns (uint256) {
        AggregatorV3Interface feed = AggregatorV3Interface(feedConfig.feed);
        (, int256 price,,,) = feed.latestRoundData();
        // 1 ETH = 1000 USD
        // The returned value from Chainlink will be 1000 * 1e8
        // Most USD pairs have 8 decimals, so we will just pretend they all do
        // We want to have everything in terms of WEI, so we add 10 zeros at the end
        return
            ((uint256(price) * (10 ** feedConfig.additionalFeedPrecision)) * amount) / (10 ** feedConfig.tokenDecimals);
    }

    function priceFeed(address token) public view returns (FeedConfig memory) {
        return price_feeds[token];
    }

    /**
     * @dev keeper check if the current plan need to be updated
     */
    function checkPlanNeedUpdate() external view returns (bool expired) {
        Plan storage plan = plans[s_current_plan_id];
        uint256 planId = plan.plan_id;
        if (planId != 0) {
            if (plan.status == StatusSet.Useful) {
                if (plan.endTime <= block.timestamp) {
                    return true;
                }
            } else {
                Plan storage nextPlan = plans[++planId];
                if (nextPlan.plan_id != 0) {
                    if (nextPlan.status == StatusSet.Waiting && nextPlan.startTime <= block.timestamp) {
                        return true;
                    } else if (nextPlan.status == StatusSet.Disabled) {
                        return true;
                    }
                }
            }
        }
        return false;
    }

    function getRanking() public view returns (address[] memory ranks) {
        if (rank_size == 1) {
            return new address[](0);
        } else {
            ranks = new address[](rank_size - 1);
        }

        Relation storage relation = ranking[RANK_HEAD];
        address head = relation.next;
        uint256 index;
        while (head != address(0)) {
            ranks[index] = head;
            head = ranking[head].next;
            ++index;
        }
    }

    function getSummary(address user) external view returns (uint256) {
        return pri_summary[user];
    }
}
