// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;
  
contract EnhancedCrowdfunding {
    // --- State Variables ---
    address public immutable projectLead;
    uint256 public immutable targetGoal;
    uint256 public immutable expiryDate;
    
    uint256 public currentTotal;
    bool public isDisbursed;

    mapping(address => uint256) public donorBalances;

    // --- Events ---
    event DonationReceived(address indexed donor, uint256 amount);
    event ProjectFunded(uint256 totalAmount);
    event FundsReturned(address indexed donor, uint256 amount);

    // --- Errors (Gas Efficient) ---
    error CampaignActive();
    error CampaignEnded();
    error GoalNotMet();
    error GoalAlreadyMet();
    error Unauthorized();
    error TransferFailed();
    error NoBalanceFound();

    constructor(uint256 _targetGoal, uint256 _daysToRun) {
        projectLead = msg.sender;
        targetGoal = _targetGoal;
        expiryDate = block.timestamp + (_daysToRun * 1 days);
    }

    //Send ETH to the campaign.
   
    function pledge() external payable {
        if (block.timestamp >= expiryDate) revert CampaignEnded();
        if (msg.value == 0) revert NoBalanceFound();

        donorBalances[msg.sender] += msg.value;
        currentTotal += msg.value;

        emit DonationReceived(msg.sender, msg.value);
    }

     //Project lead collects funds if the goal is reached.
    
    function collectFunds() external {
        if (msg.sender != projectLead) revert Unauthorized();
        if (block.timestamp < expiryDate) revert CampaignActive();
        if (currentTotal < targetGoal) revert GoalNotMet();
        if (isDisbursed) revert TransferFailed(); // Already withdrawn

        isDisbursed = true;
        (bool success, ) = payable(projectLead).call{value: address(this).balance}("");
        if (!success) revert TransferFailed();

        emit ProjectFunded(currentTotal);
    }

    /**
     * @notice Donors claim their ETH back if the campaign fails.
     */
    function requestRefund() external {
        if (block.timestamp < expiryDate) revert CampaignActive();
        if (currentTotal >= targetGoal) revert GoalAlreadyMet();

        uint256 balance = donorBalances[msg.sender];
        if (balance == 0) revert NoBalanceFound();

        // Protect against Reentrancy
        donorBalances[msg.sender] = 0;
        
        (bool success, ) = payable(msg.sender).call{value: balance}("");
        if (!success) revert TransferFailed();

        emit FundsReturned(msg.sender, balance);
    }

    /**
     * @notice Helper to check campaign status in one call.
     */
    function getSummary() external view returns (uint256, uint256, uint256, bool) {
        return (targetGoal, expiryDate, currentTotal, currentTotal >= targetGoal);
    }
}