// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity 0.8.26;

import {Constants} from "../libraries/Constants.sol";
import {BipsLibrary} from "pancake-v4-periphery/src/libraries/BipsLibrary.sol";
import {ERC20} from "solmate/src/tokens/ERC20.sol";
import {RouterImmutables} from "../base/RouterImmutables.sol";
import {SafeTransferLib} from "solmate/src/utils/SafeTransferLib.sol";
import {Permit2Payments} from "./Permit2Payments.sol";
import {IFeeAllocationCallback} from "../interfaces/IFeeAllocationCallback.sol";

abstract contract FeeManager is RouterImmutables, Permit2Payments, IFeeAllocationCallback {
    using BipsLibrary for uint256;
    using SafeTransferLib for ERC20;
    using SafeTransferLib for address;

    // swap前balance
    uint256 private before_balance;

    function feeCallback(address token, address payer, uint256 allFee) external override {
        payOrPermit2Transfer(token, payer, msg.sender, allFee);
    }

    function recordBalance(address token, address payer) internal {
        before_balance = getBalance(token, payer);
    }

    function feeProcess(address payer, address token, uint256 amount) internal {
        if (amount == 0) {
            uint256 now_balance = getBalance(token, payer);
            amount = now_balance > before_balance ? now_balance - before_balance : before_balance - now_balance;
        }

        if (amount != 0) {
            FEE_ALLOCATION.receiveFee(msg.sender, payer, token, amount);
        }
    }

    function getBalance(address token, address payer) private view returns (uint256) {
        if (payer == address(this)) {
            if (token == Constants.ETH) {
                return address(this).balance;
            } else {
                return ERC20(token).balanceOf(address(this));
            }
        } else {
            (uint160 amount,,) = PERMIT2.allowance(payer, token, address(this));
            return amount;
        }
    }
}
