// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// Educational testnet demo only.
contract FreelanceEscrow {
    enum Status { Created, Funded, Submitted, Disputed, Paid, Refunded }
    struct Job {
        address client;
        address freelancer;
        string title;
        string description;
        uint256 amount;
        uint256 deadline;
        string proof;
        Status status;
        string disputeReason;
        uint256 escrow;
    }
    address public immutable admin;
    uint256 public jobCount;
    mapping(uint256 => Job) private jobs;
    event Activity(uint256 indexed id, address indexed actor, string action, uint256 amount);
    constructor() { admin = msg.sender; }
    modifier exists(uint256 id) { require(id > 0 && id <= jobCount, "Unknown job"); _; }
    function getJob(uint256 id) external view exists(id) returns (Job memory) { return jobs[id]; }
    function createJob(string calldata title, string calldata description, address freelancer, uint256 amount, uint256 deadline) external returns (uint256 id) {
        require(bytes(title).length > 0 && bytes(description).length > 0, "Missing details");
        require(freelancer != address(0) && freelancer != msg.sender, "Invalid freelancer");
        require(amount > 0 && deadline > block.timestamp, "Invalid amount or deadline");
        id = ++jobCount;
        Job storage j = jobs[id];
        j.client = msg.sender; j.freelancer = freelancer; j.title = title; j.description = description; j.amount = amount; j.deadline = deadline;
        emit Activity(id, msg.sender, "Created", 0);
    }
    function deposit(uint256 id) external payable exists(id) {
        Job storage j = jobs[id];
        require(msg.sender == j.client && j.status == Status.Created, "Not permitted");
        require(block.timestamp < j.deadline && msg.value == j.amount, "Wrong amount or expired");
        j.escrow = msg.value; j.status = Status.Funded;
        emit Activity(id, msg.sender, "Deposited", msg.value);
    }
    function submitWork(uint256 id, string calldata proof) external exists(id) {
        Job storage j = jobs[id];
        require(msg.sender == j.freelancer && j.status == Status.Funded, "Not permitted");
        require(bytes(proof).length > 0 && block.timestamp <= j.deadline, "Missing proof or late");
        j.proof = proof; j.status = Status.Submitted;
        emit Activity(id, msg.sender, "Submitted", 0);
    }
    function approve(uint256 id) external exists(id) {
        Job storage j = jobs[id];
        require(msg.sender == j.client && j.status == Status.Submitted, "Not permitted");
        settle(id, true);
    }
    function openDispute(uint256 id, string calldata reason) external exists(id) {
        Job storage j = jobs[id];
        require(msg.sender == j.client || msg.sender == j.freelancer, "Not a party");
        require(j.status == Status.Funded || j.status == Status.Submitted, "Invalid status");
        require(bytes(reason).length > 0, "Missing reason");
        j.disputeReason = reason; j.status = Status.Disputed;
        emit Activity(id, msg.sender, "Disputed", 0);
    }
    function resolveDispute(uint256 id, bool payFreelancer) external exists(id) {
        require(msg.sender == admin && jobs[id].status == Status.Disputed, "Not permitted");
        settle(id, payFreelancer);
    }
    function settle(uint256 id, bool payFreelancer) private {
        Job storage j = jobs[id];
        uint256 value = j.escrow;
        require(value > 0, "No escrow");
        address recipient = payFreelancer ? j.freelancer : j.client;
        j.escrow = 0;
        j.status = payFreelancer ? Status.Paid : Status.Refunded;
        (bool ok,) = payable(recipient).call{value: value}("");
        require(ok, "Transfer failed");
        emit Activity(id, msg.sender, payFreelancer ? "Paid" : "Refunded", value);
    }
}
