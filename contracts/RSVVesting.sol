// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "https://cdn.jsdelivr.net/npm/@openzeppelin/contracts@5.0.2/token/ERC20/IERC20.sol";
import {ReentrancyGuard} from "https://cdn.jsdelivr.net/npm/@openzeppelin/contracts@5.0.2/utils/ReentrancyGuard.sol";

contract RSVVesting is ReentrancyGuard {
    error NotNft();
    error ZeroAddress();
    error CapExceeded();
    error NothingToClaim();
    error TransferFailed();

    IERC20 public immutable RSV;
    address public immutable NFT;
    uint64 public immutable CLIFF;
    uint64 public immutable DURATION;
    uint256 public immutable TOTAL_CAP;

    struct Grant {
        uint128 total;
        uint128 released;
        uint64 start;
    }

    mapping(address => Grant) public grants;
    uint256 public allocated;

    event GrantCreated(address indexed beneficiary, uint256 amount, uint256 total, uint64 start);
    event Claimed(address indexed beneficiary, uint256 amount);

    constructor(
        address rsv_,
        address nft_,
        uint64 cliff_,
        uint64 duration_,
        uint256 cap_
    ) {
        if (rsv_ == address(0) || nft_ == address(0)) revert ZeroAddress();
        RSV = IERC20(rsv_);
        NFT = nft_;
        CLIFF = cliff_;
        DURATION = duration_;
        TOTAL_CAP = cap_;
    }

    function createGrant(address beneficiary, uint256 amount) external nonReentrant {
        if (msg.sender != NFT) revert NotNft();
        if (beneficiary == address(0) || amount == 0) revert ZeroAddress();
        if (allocated + amount > TOTAL_CAP) revert CapExceeded();

        Grant storage g = grants[beneficiary];
        if (g.total == 0) {
            g.start = uint64(block.timestamp);
        }
        g.total += uint128(amount);
        allocated += amount;

        emit GrantCreated(beneficiary, amount, g.total, g.start);
    }

    function vested(address b) public view returns (uint256) {
        Grant memory g = grants[b];
        if (g.total == 0) return 0;
        uint64 unlockAt = g.start + CLIFF;
        if (block.timestamp < unlockAt) return 0;
        uint64 elapsed = uint64(block.timestamp) - unlockAt;
        if (elapsed >= DURATION) return g.total;
        return (uint256(g.total) * elapsed) / DURATION;
    }

    function claimable(address b) public view returns (uint256) {
        return vested(b) - grants[b].released;
    }

    function claim() external nonReentrant {
        uint256 amt = claimable(msg.sender);
        if (amt == 0) revert NothingToClaim();

        grants[msg.sender].released += uint128(amt);
        if (!RSV.transfer(msg.sender, amt)) revert TransferFailed();

        emit Claimed(msg.sender, amt);
    }
}
