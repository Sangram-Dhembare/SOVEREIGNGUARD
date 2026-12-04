// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title MockSignetYieldPool
/// @notice Lightweight Bitcoin Signet yield pool target for GuardedVault rebalance demonstrations.
contract MockSignetYieldPool {
    address public owner;
    uint256 public apyBps;
    uint256 public tvlSats;
    uint256 public utilizationBps;

    mapping(address => uint256) public depositedSats;

    event Deposited(address indexed account, uint256 amountSats, uint256 newTvl);
    event Withdrawn(address indexed account, uint256 amountSats, uint256 newTvl);
    event PoolMetricsUpdated(uint256 apyBps, uint256 utilizationBps);

    error OnlyOwner();
    error ZeroAmount();
    error InsufficientPoolBalance(uint256 requested, uint256 available);

    constructor(uint256 initialApyBps, uint256 initialUtilizationBps) {
        owner = msg.sender;
        apyBps = initialApyBps;
        utilizationBps = initialUtilizationBps;
    }

    function deposit(address beneficiary, uint256 amountSats) external returns (bool) {
        if (amountSats == 0) revert ZeroAmount();
        depositedSats[beneficiary] += amountSats;
        tvlSats += amountSats;
        emit Deposited(beneficiary, amountSats, tvlSats);
        return true;
    }

    function withdraw(address beneficiary, uint256 amountSats) external returns (bool) {
        if (amountSats == 0) revert ZeroAmount();
        uint256 bal = depositedSats[beneficiary];
        if (amountSats > bal) revert InsufficientPoolBalance(amountSats, bal);
        depositedSats[beneficiary] = bal - amountSats;
        tvlSats -= amountSats;
        emit Withdrawn(beneficiary, amountSats, tvlSats);
        return true;
    }

    function setPoolMetrics(uint256 newApyBps, uint256 newUtilizationBps) external {
        if (msg.sender != owner) revert OnlyOwner();
        apyBps = newApyBps;
        utilizationBps = newUtilizationBps;
        emit PoolMetricsUpdated(newApyBps, newUtilizationBps);
    }

    function getPoolMetrics()
        external
        view
        returns (uint256 currentApyBps, uint256 currentTvlSats, uint256 currentUtilizationBps)
    {
        return (apyBps, tvlSats, utilizationBps);
    }
}
