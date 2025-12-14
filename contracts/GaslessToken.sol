// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "./ERC2771Context.sol";

/**
 * @title GaslessToken
 * @notice ERC20 token with EIP-2771 meta-transaction support
 * @dev Users can transfer tokens without paying gas (relayer pays instead)
 */
contract GaslessToken is ERC20, ERC2771Context {
    constructor(address forwarder) ERC20("Gasless Token", "GTKN") ERC2771Context(forwarder) {
        _mint(msg.sender, 1000000 * 10 ** decimals());
    }

    // Override _msgSender to support meta-transactions
    function _msgSender() internal view override(Context, ERC2771Context) returns (address) {
        return ERC2771Context._msgSender();
    }

    function _msgData() internal view override(Context, ERC2771Context) returns (bytes calldata) {
        return ERC2771Context._msgData();
    }

    // Use _msgSender() instead of msg.sender for all token operations
    function transfer(address to, uint256 amount) public override returns (bool) {
        address owner = _msgSender(); // <- This is the key!
        _transfer(owner, to, amount);
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) public override returns (bool) {
        address spender = _msgSender(); // <- Uses meta-tx sender
        _spendAllowance(from, spender, amount);
        _transfer(from, to, amount);
        return true;
    }

    function approve(address spender, uint256 amount) public override returns (bool) {
        address owner = _msgSender(); // <- Uses meta-tx sender
        _approve(owner, spender, amount);
        return true;
    }
}
