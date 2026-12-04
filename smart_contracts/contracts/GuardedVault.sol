// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title GuardedVault
/// @notice Compact deterministic on-chain firewall for AI DeFi agents on Tachi Signet (SatVM).
contract GuardedVault {
    // 0=ALLOWED, 1=HUMAN_APPROVAL_REQUIRED, 2=VAULT_PAUSED, 3=TARGET_NOT_WHITELISTED,
    // 4=INVALID_AMOUNT, 5=INSUFFICIENT_VAULT_BALANCE, 6=EXCEEDS_PER_TX_LIMIT,
    // 7=EXCEEDS_DAILY_CAP, 8=COOLDOWN_ACTIVE, 9=INVALID_DECISION_HASH,
    // 10=TARGET_CALL_FAILED, 11=PROPOSAL_INVALID, 12=INVALID_POLICY
    struct Proposal {
        address target;
        uint8 state; // 0=none, 1=pending, 2=executed, 3=rejected
        uint256 amountSats;
        bytes32 dataHash;
        bytes32 decisionHash;
    }

    address public owner;
    address public agent;
    bool public paused;

    uint256 public autoExecuteLimit;
    uint256 public perTxLimit;
    uint256 public dailyCap;
    uint256 public cooldownSeconds;

    uint256 public vaultBalanceSats;
    uint256 public dailySpent;
    uint256 public lastDayReset;
    uint256 public lastExecutionTimestamp;
    uint256 public nextProposalId;

    mapping(address => bool) public whitelistedTargets;
    mapping(bytes32 => bool) public attestedDecisions;
    mapping(uint256 => Proposal) private _proposals;

    event PolicyUpdated(uint256 autoExecuteLimit, uint256 perTxLimit, uint256 dailyCap, uint256 cooldownSeconds);
    event TargetWhitelistUpdated(address indexed target, bool allowed);
    event PauseUpdated(bool paused);
    event ActionExecuted(address indexed target, uint256 amountSats, bytes32 indexed decisionHash);
    event ActionEscalated(uint256 indexed proposalId, address indexed target, uint256 amountSats, bytes32 indexed decisionHash);
    event ProposalApproved(uint256 indexed proposalId, address indexed target, uint256 amountSats, bytes32 indexed decisionHash);
    event ProposalRejected(uint256 indexed proposalId);

    error Unauthorized();
    error GuardBlocked(uint8 code);

    constructor(
        address initialAgent,
        uint256 _autoExecuteLimit,
        uint256 _perTxLimit,
        uint256 _dailyCap,
        uint256 _cooldownSeconds,
        uint256 initialBalanceSats
    ) {
        if (initialAgent == address(0)) revert Unauthorized();
        _setPolicy(_autoExecuteLimit, _perTxLimit, _dailyCap, _cooldownSeconds);
        owner = msg.sender;
        agent = initialAgent;
        vaultBalanceSats = initialBalanceSats;
        lastDayReset = block.timestamp;
    }

    function updatePolicy(
        uint256 _autoExecuteLimit,
        uint256 _perTxLimit,
        uint256 _dailyCap,
        uint256 _cooldownSeconds
    ) external {
        if (msg.sender != owner) revert Unauthorized();
        _setPolicy(_autoExecuteLimit, _perTxLimit, _dailyCap, _cooldownSeconds);
        emit PolicyUpdated(_autoExecuteLimit, _perTxLimit, _dailyCap, _cooldownSeconds);
    }

    function setTargetWhitelist(address target, bool allowed) external {
        if (msg.sender != owner) revert Unauthorized();
        if (target == address(0)) revert GuardBlocked(3);
        whitelistedTargets[target] = allowed;
        emit TargetWhitelistUpdated(target, allowed);
    }

    function setPaused(bool _paused) external {
        if (msg.sender != owner) revert Unauthorized();
        paused = _paused;
        emit PauseUpdated(_paused);
    }

    function executeWithGuard(
        address target,
        uint256 amountSats,
        bytes calldata data,
        bytes32 decisionHash
    ) external {
        if (msg.sender != agent) revert Unauthorized();
        if (decisionHash == bytes32(0)) revert GuardBlocked(9);
        uint8 code = _check(target, amountSats, true);
        if (code != 0) revert GuardBlocked(code);

        _commitAndExecute(target, amountSats, data, decisionHash);
        emit ActionExecuted(target, amountSats, decisionHash);
    }

    function proposeEscalatedAction(
        address target,
        uint256 amountSats,
        bytes calldata data,
        bytes32 decisionHash
    ) external returns (uint256 proposalId) {
        if (msg.sender != agent) revert Unauthorized();
        if (decisionHash == bytes32(0)) revert GuardBlocked(9);
        uint8 code = _check(target, amountSats, false);
        if (code > 1) revert GuardBlocked(code);

        proposalId = nextProposalId++;
        _proposals[proposalId] = Proposal({
            target: target,
            state: 1,
            amountSats: amountSats,
            dataHash: keccak256(data),
            decisionHash: decisionHash
        });

        emit ActionEscalated(proposalId, target, amountSats, decisionHash);
    }

    function approveProposal(uint256 proposalId, bytes calldata data) external {
        if (msg.sender != owner) revert Unauthorized();
        Proposal storage p = _proposals[proposalId];
        if (p.state != 1 || keccak256(data) != p.dataHash) revert GuardBlocked(11);

        uint8 code = _check(p.target, p.amountSats, false);
        if (code > 1) revert GuardBlocked(code);
        p.state = 2;

        _commitAndExecute(p.target, p.amountSats, data, p.decisionHash);
        emit ProposalApproved(proposalId, p.target, p.amountSats, p.decisionHash);
    }

    function rejectProposal(uint256 proposalId) external {
        if (msg.sender != owner) revert Unauthorized();
        Proposal storage p = _proposals[proposalId];
        if (p.state != 1) revert GuardBlocked(11);
        p.state = 3;
        emit ProposalRejected(proposalId);
    }

    function getRemainingDailyCap() external view returns (uint256) {
        uint256 spent = block.timestamp >= lastDayReset + 1 days ? 0 : dailySpent;
        return spent >= dailyCap ? 0 : dailyCap - spent;
    }

    function simulateCheck(
        address target,
        uint256 amountSats
    ) external view returns (bool allowed, bool needsEscalation, uint8 code) {
        code = _check(target, amountSats, true);
        return (code == 0, code == 1, code);
    }

    function _check(address target, uint256 amountSats, bool checkCooldown) private view returns (uint8) {
        if (paused) return 2;
        if (!whitelistedTargets[target]) return 3;
        if (amountSats == 0) return 4;
        if (amountSats > vaultBalanceSats) return 5;
        if (amountSats > perTxLimit) return 6;

        uint256 spent = block.timestamp >= lastDayReset + 1 days ? 0 : dailySpent;
        if (spent + amountSats > dailyCap) return 7;
        if (
            checkCooldown &&
            lastExecutionTimestamp != 0 &&
            block.timestamp < lastExecutionTimestamp + cooldownSeconds
        ) return 8;
        if (amountSats > autoExecuteLimit) return 1;
        return 0;
    }

    function _commitAndExecute(
        address target,
        uint256 amountSats,
        bytes calldata data,
        bytes32 decisionHash
    ) private {
        if (block.timestamp >= lastDayReset + 1 days) {
            dailySpent = 0;
            lastDayReset = block.timestamp;
        }
        attestedDecisions[decisionHash] = true;
        dailySpent += amountSats;
        lastExecutionTimestamp = block.timestamp;
        vaultBalanceSats -= amountSats;

        if (data.length > 0) {
            (bool ok, ) = target.call(data);
            if (!ok) revert GuardBlocked(10);
        }
    }

    function _setPolicy(uint256 a, uint256 p, uint256 d, uint256 c) private {
        if (a == 0 || p < a || d < p) revert GuardBlocked(12);
        autoExecuteLimit = a;
        perTxLimit = p;
        dailyCap = d;
        cooldownSeconds = c;
    }
}
