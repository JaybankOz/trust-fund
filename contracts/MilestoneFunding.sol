// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}
contract MilestoneFunding {
    IERC20 public immutable token;
    enum ProjectState {
        Funding,
        Active,
        Completed,
        Refunding
    }
    enum MilestoneState {
        Pending,
        Submitted,
        Released
    }
    struct Milestone {
        uint256 amount;
        string proofURI;
        uint256 yesVotes;
        uint256 noVotes;
        MilestoneState state;
    }
    struct Project {
        address owner;
        address payee;
        string name;
        string description;
        uint256 goal;
        uint256 deadline;
        uint256 totalRaised;
        uint256 released;
        bool requiresProof;
        ProjectState state;
        Milestone[] milestones;
    }
    Project[] public projects;
    mapping(uint256 => mapping(address => uint256)) public contributions;
    mapping(uint256 => mapping(uint256 => mapping(address => bool))) public hasVoted;
    bool private locked;
    modifier nonReentrant() {
        require(!locked, "Reentrant call");
        locked = true;
        _;
        locked = false;
    }
    event ProjectCreated(uint256 indexed id, address indexed owner, address indexed payee, uint256 goal, uint256 deadline, bool requiresProof);
    event Contribution(uint256 indexed id, address indexed backer, uint256 amount, uint256 totalRaised);
    event FundingFinalized(uint256 indexed id, ProjectState state, uint256 totalRaised, uint256 goal);
    event ProofSubmitted(uint256 indexed id, uint256 indexed milestoneIndex, string proofURI);
    event Voted(uint256 indexed id, uint256 indexed milestoneIndex, address indexed voter, bool approve, uint256 weight);
    event MilestoneReleased(uint256 indexed id, uint256 indexed milestoneIndex, address indexed payee, uint256 amount);
    event Refunded(uint256 indexed id, address indexed backer, uint256 amount);
    constructor(address _token) {
        require(_token != address(0), "Zero token address");
        token = IERC20(_token);
    }
    function projectCount() external view returns (uint256) {
        return projects.length;
    }
    function milestoneCount(uint256 id) external view returns (uint256) {
        require(id < projects.length, "Project not found");
        return projects[id].milestones.length;
    }
    function getMilestone(uint256 id, uint256 milestoneIndex)
        external
        view
        returns (uint256 amount, string memory proofURI, uint256 yesVotes, uint256 noVotes, uint8 state)
    {
        require(id < projects.length, "Project not found");
        require(milestoneIndex < projects[id].milestones.length, "Milestone not found");
        Milestone storage m = projects[id].milestones[milestoneIndex];
        return (m.amount, m.proofURI, m.yesVotes, m.noVotes, uint8(m.state));
    }
    function getProject(uint256 id)
        external
        view
        returns (address owner, address payee, string memory name, string memory description, uint256 goal, uint256 deadline, uint256 totalRaised, uint256 released, bool requiresProof, uint8 state)
    {
        require(id < projects.length, "Project not found");
        Project storage p = projects[id];
        return (p.owner, p.payee, p.name, p.description, p.goal, p.deadline, p.totalRaised, p.released, p.requiresProof, uint8(p.state));
    }
    function createProject(string calldata name, string calldata description, address payee, uint256 goal, uint256 deadline, uint256[] calldata amounts, bool requiresProof)
        external
        returns (uint256 id)
    {
        require(bytes(name).length > 0, "Name required");
        require(bytes(description).length > 0, "Description required");
        require(goal > 0, "Goal must be above zero");
        require(deadline > block.timestamp, "deadline must be in future");
        require(amounts.length > 0, "need milestones");
        require(amounts.length <= 5, "max 5 goals");
        uint256 sum;
        for (uint256 i = 0; i < amounts.length; i++) {
            require(amounts[i] > 0, "Milestone amount must be above zero");
            sum += amounts[i];
        }
        require(sum == goal, "milestones must add up to goal");
        projects.push();
        id = projects.length - 1;
        Project storage p = projects[id];
        p.owner = msg.sender;
        p.payee = payee == address(0) ? msg.sender : payee;
        p.name = name;
        p.description = description;
        p.goal = goal;
        p.deadline = deadline;
        p.requiresProof = requiresProof;
        p.state = ProjectState.Funding;
        for (uint256 i = 0; i < amounts.length; i++) {
            p.milestones.push(
                Milestone({amount: amounts[i], proofURI: "", yesVotes: 0, noVotes: 0, state: MilestoneState.Pending})
            );
        }
        emit ProjectCreated(id, msg.sender, p.payee, goal, deadline, requiresProof);
    }
    function contribute(uint256 id, uint256 amount) external nonReentrant {
        require(id < projects.length, "Project not found");
        Project storage p = projects[id];
        require(p.state == ProjectState.Funding, "not funding");
        require(block.timestamp < p.deadline, "deadline passed");
        require(amount > 0, "amount is zero");
        require(p.totalRaised + amount <= p.goal, "Contribution exceeds goal");
        require(token.transferFrom(msg.sender, address(this), amount), "transfer failed");
        contributions[id][msg.sender] += amount;
        p.totalRaised += amount;
        emit Contribution(id, msg.sender, amount, p.totalRaised);
    }
    function finalizeFunding(uint256 id) external nonReentrant {
        require(id < projects.length, "Project not found");
        Project storage p = projects[id];
        require(p.state == ProjectState.Funding, "Already finalized");
        require(block.timestamp >= p.deadline, "Deadline not reached");
        if (!p.requiresProof) {
            uint256 amount = p.totalRaised;
            for (uint256 i = 0; i < p.milestones.length; i++) {
                p.milestones[i].state = MilestoneState.Released;
            }
            p.released = amount;
            p.state = ProjectState.Completed;
            if (amount > 0) {
                require(token.transfer(p.payee, amount), "transfer failed");
            }
            emit FundingFinalized(id, p.state, p.totalRaised, p.goal);
            return;
        }
        if (p.totalRaised >= p.goal) {
            p.state = ProjectState.Active;
        } else {
            p.state = ProjectState.Refunding;
        }
        emit FundingFinalized(id, p.state, p.totalRaised, p.goal);
    }
    function submitProof(uint256 id, uint256 milestoneIndex, string calldata proofURI) external {
        require(id < projects.length, "Project not found");
        Project storage p = projects[id];
        require(msg.sender == p.owner || msg.sender == p.payee, "Only owner or payee");
        require(p.requiresProof, "No proof required");
        require(p.state == ProjectState.Active, "Project not active");
        require(milestoneIndex < p.milestones.length, "Milestone not found");
        Milestone storage m = p.milestones[milestoneIndex];
        require(m.state == MilestoneState.Pending, "Milestone not pending");
        require(bytes(proofURI).length > 0, "Proof required");
        m.proofURI = proofURI;
        m.state = MilestoneState.Submitted;
        emit ProofSubmitted(id, milestoneIndex, proofURI);
    }
    function vote(uint256 id, uint256 milestoneIndex, bool approve) external {
        require(id < projects.length, "Project not found");
        Project storage p = projects[id];
        require(p.requiresProof, "No proof required");
        require(p.state == ProjectState.Active, "Project not active");
        require(milestoneIndex < p.milestones.length, "Milestone not found");
        Milestone storage m = p.milestones[milestoneIndex];
        require(m.state == MilestoneState.Submitted, "Milestone not submitted");
        uint256 weight = contributions[id][msg.sender];
        require(weight > 0, "Only backers can vote");
        require(!hasVoted[id][milestoneIndex][msg.sender], "Already voted");
        hasVoted[id][milestoneIndex][msg.sender] = true;
        if (approve) {
            m.yesVotes += weight;
        } else {
            m.noVotes += weight;
        }
        emit Voted(id, milestoneIndex, msg.sender, approve, weight);
        if (m.noVotes > p.totalRaised / 2) {
            p.state = ProjectState.Refunding;
        }
    }
    function releaseMilestone(uint256 id, uint256 milestoneIndex) external nonReentrant {
        require(id < projects.length, "Project not found");
        Project storage p = projects[id];
        require(p.requiresProof, "No proof required");
        require(p.state == ProjectState.Active, "Project not active");
        require(milestoneIndex < p.milestones.length, "Milestone not found");
        Milestone storage m = p.milestones[milestoneIndex];
        require(m.state == MilestoneState.Submitted, "Milestone not submitted");
        require(m.yesVotes > p.totalRaised / 2, "Yes votes must pass half of raised");
        for (uint256 i = 0; i < milestoneIndex; i++) {
            require(p.milestones[i].state == MilestoneState.Released, "Earlier milestone not released");
        }
        uint256 amount = m.amount;
        require(amount <= token.balanceOf(address(this)), "Insufficient contract balance");
        m.state = MilestoneState.Released;
        p.released += amount;
        if (milestoneIndex == p.milestones.length - 1) {
            p.state = ProjectState.Completed;
        }
        require(token.transfer(p.payee, amount), "transfer failed");
        emit MilestoneReleased(id, milestoneIndex, p.payee, amount);
    }
    function refund(uint256 id) external nonReentrant {
        require(id < projects.length, "Project not found");
        Project storage p = projects[id];
        require(p.requiresProof, "No refund for no proof projects");
        require(p.state == ProjectState.Refunding, "Project not refunding");
        require(p.totalRaised > 0, "Nothing raised");
        uint256 contributed = contributions[id][msg.sender];
        require(contributed > 0, "Nothing to refund");
        uint256 remaining = p.totalRaised - p.released;
        uint256 share = (contributed * remaining) / p.totalRaised;
        require(share > 0, "Refund share is zero");
        contributions[id][msg.sender] = 0;
        require(token.transfer(msg.sender, share), "transfer failed");
        emit Refunded(id, msg.sender, share);
    }
}
