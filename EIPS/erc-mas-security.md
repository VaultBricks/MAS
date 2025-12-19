# ERC-MAS Security Considerations

**Version:** 1.0  
**Last Updated:** 2025-11-20  
**Author:** Bro (@Sun-of-Siberia)  
**License:** CC0-1.0 (Public Domain)

---

## Table of Contents

1. [Overview](#overview)
2. [Common Vulnerabilities](#common-vulnerabilities)
3. [Security Best Practices](#security-best-practices)
4. [Audit Checklist](#audit-checklist)
5. [Emergency Procedures](#emergency-procedures)

---

## Overview

This document outlines security considerations for implementing and integrating the **ERC-MAS (Multi-Asset Standard)** standard. Security is paramount for personal vaults holding user assets.

### Threat Model

**Attack Vectors:**

- Reentrancy attacks on deposit/withdraw functions
- Oracle manipulation (price feed attacks)
- Integer overflow/underflow in share calculations
- Front-running on deposits/withdrawals
- Governance token manipulation
- Diamond proxy upgrade attacks
- Access control bypass

---

## Common Vulnerabilities

### 1. Reentrancy Attacks

**Vulnerability:**

```solidity
// ❌ VULNERABLE - No reentrancy protection
function withdraw(uint256 shares) external {
    uint256 amount = calculateWithdrawal(shares);
    _burnShares(msg.sender, shares);
    IERC20(asset).transfer(msg.sender, amount); // Reentrancy risk!
}
```

**Mitigation:**

```solidity
// ✅ SECURE - Reentrancy guard
function withdraw(uint256 shares) external nonReentrant {
    uint256 amount = calculateWithdrawal(shares);
    _burnShares(msg.sender, shares); // Update state first
    IERC20(asset).safeTransfer(msg.sender, amount); // External call last
}
```

**Best Practice:**

- Use OpenZeppelin's `ReentrancyGuard`
- Follow Checks-Effects-Interactions pattern
- Update state before external calls

---

### 2. Oracle Manipulation

**Vulnerability:**

```solidity
// ❌ VULNERABLE - No price validation
function getAssetPrice(address asset) internal view returns (uint256) {
    (, int256 price, , , ) = priceFeed.latestRoundData();
    return uint256(price);
}
```

**Mitigation:**

```solidity
// ✅ SECURE - Price validation
function getAssetPrice(address asset) internal view returns (uint256) {
    (, int256 price, , uint256 updatedAt, ) = priceFeed.latestRoundData();

    require(price > 0, "Invalid price");
    require(block.timestamp - updatedAt < 1 hours, "Stale price");
    require(price < maxReasonablePrice, "Price too high");
    require(price > minReasonablePrice, "Price too low");

    return uint256(price);
}
```

**Best Practice:**

- Validate oracle prices (positive, recent, within bounds)
- Use multiple oracle sources when possible
- Implement circuit breakers for extreme price movements
- Set staleness thresholds (e.g., 1 hour for volatile assets)

---

### 3. Integer Overflow/Underflow

**Vulnerability:**

```solidity
// ❌ VULNERABLE - Potential overflow (Solidity < 0.8.0)
function calculateShares(uint256 depositValue) internal view returns (uint256) {
    return (depositValue * totalShares) / totalValue; // Overflow risk!
}
```

**Mitigation:**

```solidity
// ✅ SECURE - Solidity 0.8+ has built-in overflow protection
pragma solidity ^0.8.0;

function calculateShares(uint256 depositValue) internal view returns (uint256) {
    // Automatic overflow/underflow checks in Solidity 0.8+
    return (depositValue * totalShares) / totalValue;
}
```

**Best Practice:**

- Use Solidity ^0.8.0 for automatic overflow protection
- Use SafeMath for older versions
- Validate calculation inputs

---

### 4. Front-Running

**Vulnerability:**

- Attackers can see pending deposits and front-run with their own deposits
- Share price manipulation through large deposits/withdrawals

**Mitigation:**

```solidity
// ✅ Implement minimum deposit delays or commit-reveal schemes
mapping(address => uint256) public lastDepositTime;
uint256 public constant MIN_DEPOSIT_INTERVAL = 1 minutes;

function deposit(address[] calldata assets, uint256[] calldata amounts)
    external
    returns (uint256 shares)
{
    require(
        block.timestamp >= lastDepositTime[msg.sender] + MIN_DEPOSIT_INTERVAL,
        "Deposit too frequent"
    );

    lastDepositTime[msg.sender] = block.timestamp;
    // ... deposit logic
}
```

**Best Practice:**

- Implement deposit/withdrawal delays
- Use slippage protection
- Consider commit-reveal schemes for large operations

---

### 5. Access Control

**Vulnerability:**

```solidity
// ❌ VULNERABLE - No access control
function setGovernanceToken(address token) external {
    governanceToken = token; // Anyone can call!
}
```

**Mitigation:**

```solidity
// ✅ SECURE - Proper access control
function setGovernanceToken(address token) external onlyOwner {
    require(token != address(0), "Zero address");
    require(governanceToken == address(0), "Already set");
    governanceToken = token;
}
```

**Best Practice:**

- Use OpenZeppelin's `Ownable` or `AccessControl`
- Implement role-based permissions
- Use multi-sig for critical operations

---

## Security Best Practices

### 1. Input Validation

```solidity
function deposit(address[] calldata assets, uint256[] calldata amounts)
    external
    returns (uint256 shares)
{
    // Validate array lengths
    require(assets.length == amounts.length, "Length mismatch");
    require(assets.length > 0, "Empty arrays");
    require(assets.length <= MAX_ASSETS, "Too many assets");

    // Validate each input
    for (uint256 i = 0; i < assets.length; i++) {
        require(assets[i] != address(0), "Zero address");
        require(amounts[i] > 0, "Zero amount");
        require(isAssetSupported(assets[i]), "Unsupported asset");
    }

    // ... deposit logic
}
```

### 2. Safe Token Transfers

```solidity
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

using SafeERC20 for IERC20;

// ✅ Use SafeERC20 for all token operations
IERC20(token).safeTransfer(recipient, amount);
IERC20(token).safeTransferFrom(sender, recipient, amount);
```

### 3. Pausability

```solidity
import {Pausable} from "@openzeppelin/contracts/security/Pausable.sol";

contract MyMASVault is IERC_MAS, Pausable {
    function deposit(...) external whenNotPaused returns (uint256) {
        // ... deposit logic
    }

    function withdraw(...) external whenNotPaused returns (...) {
        // ... withdraw logic
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }
}
```

### 4. Event Emission

```solidity
// ✅ Always emit events for state changes
function deposit(...) external returns (uint256 shares) {
    // ... deposit logic

    emit Deposited(msg.sender, assets, amounts, shares, totalValue);
    return shares;
}
```

### 5. Decimal Handling

```solidity
// ✅ Careful with decimal conversions
function convertToGovernanceTokens(uint256 shares) internal view returns (uint256) {
    uint256 shareValue = (shares * totalValue()) / totalShares();

    // Convert from 18 decimals (shares) to 6 decimals (governance token)
    return shareValue / 1e12;
}
```

---

## Audit Checklist

### Core Functions

- [ ] `deposit()` has reentrancy protection
- [ ] `deposit()` validates all inputs
- [ ] `deposit()` uses SafeERC20 for transfers
- [ ] `deposit()` emits Deposited event
- [ ] `withdraw()` has reentrancy protection
- [ ] `withdraw()` checks user balance
- [ ] `withdraw()` uses SafeERC20 for transfers
- [ ] `withdraw()` emits Withdrawn event
- [ ] `wrapShares()` validates governance token is set
- [ ] `wrapShares()` maintains value equivalence
- [ ] `unwrapShares()` validates governance token is set
- [ ] `unwrapShares()` maintains value equivalence

### Oracle Integration

- [ ] Oracle prices are validated (positive, recent)
- [ ] Staleness threshold is enforced
- [ ] Price bounds are checked
- [ ] Multiple oracle sources considered
- [ ] Circuit breakers implemented

### Access Control

- [ ] Owner-only functions protected
- [ ] Multi-sig used for critical operations
- [ ] Role-based access control implemented
- [ ] Ownership transfer is two-step process

### Diamond Pattern (ERC-2535)

- [ ] Facet upgrades require owner permission
- [ ] Storage collisions prevented
- [ ] Function selector conflicts checked
- [ ] Diamond cut validation implemented

### Emergency Procedures

- [ ] Pause functionality implemented
- [ ] Emergency withdrawal mechanism exists
- [ ] Recovery procedures documented
- [ ] Incident response plan in place

---

## Emergency Procedures

### 1. Pause Contract

```solidity
// In case of detected vulnerability
function pause() external onlyOwner {
    _pause();
    emit EmergencyPause(msg.sender, block.timestamp);
}
```

### 2. Emergency Withdrawal

```solidity
// Allow users to withdraw even when paused
function emergencyWithdraw() external {
    uint256 shares = sharesOf(msg.sender);
    require(shares > 0, "No shares");

    // Withdraw all shares
    _withdraw(msg.sender, shares);
}
```

### 3. Asset Recovery

```solidity
// Recover stuck tokens (owner only, with timelock)
function recoverStuckTokens(address token, uint256 amount)
    external
    onlyOwner
{
    require(block.timestamp >= recoveryUnlockTime, "Timelock active");
    IERC20(token).safeTransfer(owner(), amount);
}
```

---

## Additional Resources

- **OpenZeppelin Security**: https://docs.openzeppelin.com/contracts/security
- **Consensys Best Practices**: https://consensys.github.io/smart-contract-best-practices/
- **Trail of Bits Guidelines**: https://github.com/crytic/building-secure-contracts

---

**License:** CC0-1.0 (Public Domain)  
**Author:** Bro (@Sun-of-Siberia)  
**Last Updated:** 2025-11-20
