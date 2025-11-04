// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract CarbonCredit is ERC20, Ownable, ReentrancyGuard {
    struct CarbonProject {
        uint256 id;
        string name;
        string description;
        address projectOwner;
        uint256 totalCredits;
        uint256 creditsAvailable;
        uint256 pricePerCredit;
        bool isVerified;
        uint256 verificationDate;
    }

    struct Trade {
        uint256 id;
        address buyer;
        address seller;
        uint256 credits;
        uint256 price;
        uint256 timestamp;
        bool isCompleted;
    }

    mapping(uint256 => CarbonProject) public projects;
    mapping(uint256 => Trade) public trades;
    mapping(address => uint256[]) public userProjects;
    mapping(address => uint256[]) public userTrades;
    
    uint256 public projectCount;
    uint256 public tradeCount;

    event ProjectCreated(uint256 indexed projectId, string name, uint256 totalCredits, uint256 pricePerCredit);
    event ProjectVerified(uint256 indexed projectId);
    event CreditsPurchased(uint256 indexed projectId, address indexed buyer, uint256 credits, uint256 totalCost);
    event TradeCreated(uint256 indexed tradeId, address indexed seller, uint256 credits, uint256 price);
    event TradeCompleted(uint256 indexed tradeId, address indexed buyer, uint256 credits, uint256 totalCost);

    modifier onlyVerified(uint256 projectId) {
        require(projects[projectId].isVerified, "Project not verified");
        _;
    }

    constructor() ERC20("CarbonCredit", "CO2") Ownable(msg.sender) {}

    function createProject(
        string memory name,
        string memory description,
        uint256 totalCredits,
        uint256 pricePerCredit
    ) external returns (uint256) {
        require(totalCredits > 0, "Total credits must be greater than 0");
        require(pricePerCredit > 0, "Price per credit must be greater than 0");

        projectCount++;
        projects[projectCount] = CarbonProject({
            id: projectCount,
            name: name,
            description: description,
            projectOwner: msg.sender,
            totalCredits: totalCredits,
            creditsAvailable: totalCredits,
            pricePerCredit: pricePerCredit,
            isVerified: false,
            verificationDate: 0
        });

        userProjects[msg.sender].push(projectCount);

        emit ProjectCreated(projectCount, name, totalCredits, pricePerCredit);
        return projectCount;
    }

    function verifyProject(uint256 projectId) external onlyOwner {
        require(projectId <= projectCount, "Invalid project");
        require(!projects[projectId].isVerified, "Project already verified");

        projects[projectId].isVerified = true;
        projects[projectId].verificationDate = block.timestamp;

        // Mint carbon credits to the project owner
        _mint(projects[projectId].projectOwner, projects[projectId].totalCredits);

        emit ProjectVerified(projectId);
    }

    function purchaseCredits(uint256 projectId, uint256 credits) external payable nonReentrant onlyVerified(projectId) {
        CarbonProject storage project = projects[projectId];
        require(credits > 0, "Credits must be greater than 0");
        require(credits <= project.creditsAvailable, "Insufficient credits available");
        require(msg.sender != project.projectOwner, "Cannot buy your own credits");

        uint256 totalCost = credits * project.pricePerCredit;
        require(msg.value >= totalCost, "Insufficient payment");

        // Transfer credits to buyer
        _transfer(project.projectOwner, msg.sender, credits);

        // Update project
        project.creditsAvailable -= credits;

        // Pay project owner
        payable(project.projectOwner).transfer(totalCost);

        emit CreditsPurchased(projectId, msg.sender, credits, totalCost);
    }

    function createTrade(uint256 credits, uint256 price) external returns (uint256) {
        require(credits > 0, "Credits must be greater than 0");
        require(price > 0, "Price must be greater than 0");
        require(balanceOf(msg.sender) >= credits, "Insufficient credits");

        tradeCount++;
        trades[tradeCount] = Trade({
            id: tradeCount,
            buyer: address(0),
            seller: msg.sender,
            credits: credits,
            price: price,
            timestamp: block.timestamp,
            isCompleted: false
        });

        userTrades[msg.sender].push(tradeCount);

        emit TradeCreated(tradeCount, msg.sender, credits, price);
        return tradeCount;
    }

    function buyFromTrade(uint256 tradeId) external payable nonReentrant {
        Trade storage trade = trades[tradeId];
        require(!trade.isCompleted, "Trade already completed");
        require(trade.seller != msg.sender, "Cannot buy from yourself");
        require(msg.value >= trade.price, "Insufficient payment");

        // Transfer credits to buyer
        _transfer(trade.seller, msg.sender, trade.credits);

        // Mark trade as completed
        trade.isCompleted = true;
        trade.buyer = msg.sender;

        // Pay seller
        payable(trade.seller).transfer(trade.price);

        emit TradeCompleted(tradeId, msg.sender, trade.credits, trade.price);
    }

    function getProject(uint256 projectId) external view returns (
        uint256 id,
        string memory name,
        string memory description,
        address projectOwner,
        uint256 totalCredits,
        uint256 creditsAvailable,
        uint256 pricePerCredit,
        bool isVerified,
        uint256 verificationDate
    ) {
        CarbonProject storage project = projects[projectId];
        return (
            project.id,
            project.name,
            project.description,
            project.projectOwner,
            project.totalCredits,
            project.creditsAvailable,
            project.pricePerCredit,
            project.isVerified,
            project.verificationDate
        );
    }

    function getTrade(uint256 tradeId) external view returns (
        uint256 id,
        address buyer,
        address seller,
        uint256 credits,
        uint256 price,
        uint256 timestamp,
        bool isCompleted
    ) {
        Trade storage trade = trades[tradeId];
        return (
            trade.id,
            trade.buyer,
            trade.seller,
            trade.credits,
            trade.price,
            trade.timestamp,
            trade.isCompleted
        );
    }

    function getUserProjects(address user) external view returns (uint256[] memory) {
        return userProjects[user];
    }

    function getUserTrades(address user) external view returns (uint256[] memory) {
        return userTrades[user];
    }

    function getTotalProjects() external view returns (uint256) {
        return projectCount;
    }

    function getTotalTrades() external view returns (uint256) {
        return tradeCount;
    }
}
