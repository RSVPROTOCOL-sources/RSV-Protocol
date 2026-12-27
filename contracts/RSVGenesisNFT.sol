// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC721} from "https://cdn.jsdelivr.net/npm/@openzeppelin/contracts@5.0.2/token/ERC721/ERC721.sol";
import {Ownable} from "https://cdn.jsdelivr.net/npm/@openzeppelin/contracts@5.0.2/access/Ownable.sol";
import {ReentrancyGuard} from "https://cdn.jsdelivr.net/npm/@openzeppelin/contracts@5.0.2/utils/ReentrancyGuard.sol";

interface IVesting {
    function createGrant(address beneficiary, uint256 amount) external;
}

contract RSVGenesisNFT is ERC721, Ownable, ReentrancyGuard {
    uint256 public constant MAX_SUPPLY = 400;
    uint8 public constant TIER_COUNT = 4;

    uint256 public totalMinted;
    mapping(uint8 => uint256) public mintedPerTier;
    mapping(uint256 => uint8) public tokenTier;

    address public vestingAddress;
    bool public isRedeemActive;
    string private _baseTokenURI;

    event TierMinted(address indexed to, uint256 indexed tokenId, uint8 tier);
    event Redeemed(address indexed holder, uint256 indexed tokenId, uint8 tier, uint256 amount);
    event RedeemActivated(uint256 timestamp);
    event VestingBound(address indexed vesting);

    constructor(string memory baseURI_) ERC721("RSV Genesis Receipt", "RSVGR") Ownable(msg.sender) {
        _baseTokenURI = baseURI_;
    }

    function tierAmount(uint8 tier) public pure returns (uint256) {
        if (tier == 1) return 25_000 * 10 ** 18;
        if (tier == 2) return 50_000 * 10 ** 18;
        if (tier == 3) return 250_000 * 10 ** 18;
        if (tier == 4) return 500_000 * 10 ** 18;
        revert("Invalid tier");
    }

    function tierCap(uint8 tier) public pure returns (uint256) {
        if (tier == 1) return 200;
        if (tier == 2) return 120;
        if (tier == 3) return 50;
        if (tier == 4) return 30;
        revert("Invalid tier");
    }

    function setVestingContract(address v) external onlyOwner {
        require(vestingAddress == address(0), "Already bound");
        require(v != address(0), "Zero address");
        require(v.code.length > 0, "Not a contract");
        vestingAddress = v;
        emit VestingBound(v);
    }

    function activateRedeem() external onlyOwner {
        require(!isRedeemActive, "Already active");
        require(vestingAddress != address(0), "Vesting not bound");
        isRedeemActive = true;
        emit RedeemActivated(block.timestamp);
    }

    function setBaseURI(string calldata uri) external onlyOwner {
        _baseTokenURI = uri;
    }

    function safeMint(address to, uint8 tier) external onlyOwner returns (uint256) {
        require(totalMinted < MAX_SUPPLY, "Max supply reached");
        require(tier >= 1 && tier <= TIER_COUNT, "Invalid tier");
        require(mintedPerTier[tier] < tierCap(tier), "Tier sold out");

        uint256 tokenId = totalMinted + 1;
        totalMinted = tokenId;
        mintedPerTier[tier] += 1;
        tokenTier[tokenId] = tier;

        _safeMint(to, tokenId);
        emit TierMinted(to, tokenId, tier);
        return tokenId;
    }

    function redeem(uint256 tokenId) external nonReentrant {
        require(isRedeemActive, "Redeem not active");
        require(vestingAddress != address(0), "Vesting not bound");
        require(_ownerOf(tokenId) == msg.sender, "Not holder");

        uint8 tier = tokenTier[tokenId];
        uint256 amount = tierAmount(tier);

        _burn(tokenId);
        delete tokenTier[tokenId];

        IVesting(vestingAddress).createGrant(msg.sender, amount);

        emit Redeemed(msg.sender, tokenId, tier, amount);
    }

    function _update(address to, uint256 tokenId, address auth)
        internal
        override
        returns (address)
    {
        address from = _ownerOf(tokenId);
        if (from != address(0) && to != address(0)) {
            revert("Soulbound: Transfer not allowed");
        }
        return super._update(to, tokenId, auth);
    }

    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        _requireOwned(tokenId);
        return string(abi.encodePacked(_baseTokenURI, _toString(tokenId), ".json"));
    }

    function _toString(uint256 v) internal pure returns (string memory) {
        if (v == 0) return "0";
        uint256 t = v;
        uint256 d;
        while (t != 0) { d++; t /= 10; }
        bytes memory b = new bytes(d);
        while (v != 0) { d--; b[d] = bytes1(uint8(48 + v % 10)); v /= 10; }
        return string(b);
    }
}
