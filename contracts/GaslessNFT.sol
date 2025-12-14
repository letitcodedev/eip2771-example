// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "./ERC2771Context.sol";

/**
 * @title GaslessNFT
 * @notice ERC721 NFT with EIP-2771 meta-transaction support
 * @dev Users can mint and transfer NFTs without paying gas
 */
contract GaslessNFT is ERC721, ERC2771Context {
    uint256 private _tokenIdCounter;

    constructor(address forwarder) ERC721("Gasless NFT", "GNFT") ERC2771Context(forwarder) {}

    // Override _msgSender to support meta-transactions
    function _msgSender() internal view override(Context, ERC2771Context) returns (address) {
        return ERC2771Context._msgSender();
    }

    function _msgData() internal view override(Context, ERC2771Context) returns (bytes calldata) {
        return ERC2771Context._msgData();
    }

    // Anyone can mint (for demo purposes)
    function mint() public returns (uint256) {
        uint256 tokenId = _tokenIdCounter++;
        _safeMint(_msgSender(), tokenId); // <- Uses meta-tx sender!
        return tokenId;
    }

    // Override transferFrom to use _msgSender()
    function transferFrom(address from, address to, uint256 tokenId) public override {
        address sender = _msgSender(); // <- This is the key!
        require(
            _isAuthorized(from, sender, tokenId),
            "ERC721: caller is not owner nor approved"
        );
        _transfer(from, to, tokenId);
    }

    function safeTransferFrom(address from, address to, uint256 tokenId, bytes memory data) public override {
        address sender = _msgSender(); // <- Uses meta-tx sender
        require(
            _isAuthorized(from, sender, tokenId),
            "ERC721: caller is not owner nor approved"
        );
        _safeTransfer(from, to, tokenId, data);
    }

    function approve(address to, uint256 tokenId) public override {
        address owner = ownerOf(tokenId);
        require(to != owner, "ERC721: approval to current owner");
        require(
            _msgSender() == owner || isApprovedForAll(owner, _msgSender()),
            "ERC721: caller is not owner nor approved"
        );
        _approve(to, tokenId, _msgSender());
    }

    function setApprovalForAll(address operator, bool approved) public override {
        _setApprovalForAll(_msgSender(), operator, approved);
    }
}
