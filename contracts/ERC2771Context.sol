// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/Context.sol";

/**
 * @title ERC2771Context
 * @notice Base contract for EIP-2771 meta-transaction support
 * @dev When called via trusted forwarder, extracts original sender from calldata
 *
 * How it works:
 * - Normal call: msg.sender is the actual caller
 * - Via forwarder: forwarder appends original sender (20 bytes) to calldata
 *   We extract it from the last 20 bytes of msg.data
 */
abstract contract ERC2771Context is Context {
    address public immutable trustedForwarder;

    constructor(address forwarder) {
        trustedForwarder = forwarder;
    }

    function isTrustedForwarder(address forwarder) public view returns (bool) {
        return forwarder == trustedForwarder;
    }

    function _msgSender() internal view virtual override returns (address sender) {
        if (msg.sender == trustedForwarder && msg.data.length >= 20) {
            // Extract the original sender from the last 20 bytes of calldata
            // The forwarder appends: abi.encodePacked(originalCalldata, originalSender)
            assembly {
                sender := shr(96, calldataload(sub(calldatasize(), 20)))
            }
        } else {
            sender = msg.sender;
        }
    }

    function _msgData() internal view virtual override returns (bytes calldata) {
        if (msg.sender == trustedForwarder && msg.data.length >= 20) {
            // Remove the appended sender address from calldata
            return msg.data[:msg.data.length - 20];
        }
        return msg.data;
    }
}
