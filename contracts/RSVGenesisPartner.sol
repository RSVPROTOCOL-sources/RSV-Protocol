// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC721} from "https://cdn.jsdelivr.net/npm/@openzeppelin/contracts@5.0.2/token/ERC721/ERC721.sol";
import {Ownable} from "https://cdn.jsdelivr.net/npm/@openzeppelin/contracts@5.0.2/access/Ownable.sol";

contract RSVGenesisPartner is ERC721, Ownable {
    uint256 public constant MAX_SUPPLY = 30;
    uint256 public totalMinted;
    mapping(uint256 => uint8) public tokenTier; // 1=天使(1-10) 2=基石(11-30)
    string private _base;

    event PartnerMinted(address indexed to, uint256 indexed tokenId, uint8 tier);

    constructor(string memory baseURI_) ERC721("RSV Genesis Partner", "RSVGP") Ownable(msg.sender) {
        _base = baseURI_;
    }

    function safeMint(address to, uint8 tier) external onlyOwner returns (uint256) {
        require(totalMinted < MAX_SUPPLY, "Max reached");
        require(tier == 1 || tier == 2, "Bad tier");
        require(tier == 1 ? totalMinted < 10 : totalMinted >= 10, "Tier cap");

        uint256 id = totalMinted + 1;
        totalMinted = id;
        tokenTier[id] = tier;
        _safeMint(to, id);
        emit PartnerMinted(to, id, tier);
        return id;
    }

    function _update(address to, uint256 tokenId, address auth) internal override returns (address) {
        if (_ownerOf(tokenId) != address(0) && to != address(0)) revert("Soulbound");
        return super._update(to, tokenId, auth);
    }

    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        _requireOwned(tokenId);
        return string(abi.encodePacked(_base, _str(tokenId), ".json"));
    }

    function _str(uint256 v) internal pure returns (string memory) {
        if (v == 0) return "0";
        uint256 n = v;
        uint256 d;
        while (n != 0) { d++; n /= 10; }
        bytes memory b = new bytes(d);
        while (v != 0) { d--; b[d] = bytes1(uint8(48 + v % 10)); v /= 10; }
        return string(b);
    }
}
