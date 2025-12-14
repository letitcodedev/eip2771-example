// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

/**
 * @title Forwarder
 * @notice Minimal trusted forwarder for EIP-2771 meta-transactions
 * @dev The forwarder verifies signatures and forwards calls with the original sender appended
 */
contract Forwarder is EIP712 {
    using ECDSA for bytes32;

    struct ForwardRequest {
        address from;    // Original sender
        address to;      // Target contract
        uint256 value;   // ETH to send
        uint256 nonce;   // Replay protection
        bytes data;      // Calldata
    }

    bytes32 private constant _TYPEHASH = keccak256(
        "ForwardRequest(address from,address to,uint256 value,uint256 nonce,bytes data)"
    );

    mapping(address => uint256) private _nonces;

    constructor() EIP712("Forwarder", "1") {}

    function getNonce(address from) public view returns (uint256) {
        return _nonces[from];
    }

    function verify(ForwardRequest calldata req, bytes calldata signature) public view returns (bool) {
        address signer = _hashTypedDataV4(
            keccak256(abi.encode(_TYPEHASH, req.from, req.to, req.value, req.nonce, keccak256(req.data)))
        ).recover(signature);
        return signer == req.from && _nonces[req.from] == req.nonce;
    }

    function execute(ForwardRequest calldata req, bytes calldata signature)
        public
        payable
        returns (bool, bytes memory)
    {
        require(verify(req, signature), "Forwarder: invalid signature");
        _nonces[req.from]++;

        // EIP-2771: Append original sender (req.from) to calldata
        // The target contract can extract it using _msgSender()
        (bool success, bytes memory result) = req.to.call{value: req.value}(
            abi.encodePacked(req.data, req.from)
        );

        if (!success) {
            assembly {
                revert(add(result, 32), mload(result))
            }
        }
        return (success, result);
    }
}
