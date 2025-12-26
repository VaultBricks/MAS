# ERC-MAS Integration Guide

**Version:** 1.0
**Last Updated:** 2025-11-20
**Author:** Bro (@Sun-of-Siberia)
**License:** CC0-1.0 (Public Domain)

---

## Table of Contents

1. [Introduction](#introduction)
2. [Quick Start](#quick-start)
3. [Integration Patterns](#integration-patterns)
4. [Code Examples](#code-examples)
5. [Best Practices](#best-practices)
6. [Troubleshooting](#troubleshooting)

---

## Introduction

This guide provides step-by-step instructions for developers integrating the **ERC-MAS (Multi-Asset Standard)** standard into their applications. ERC-MAS enables users to deploy and manage their own self-custody vaults with modular yield-generating strategies.

### Key Concepts

- **Personal Vault**: Each user owns their own vault contract (not a pooled vault)
- **Multi-Asset Support**: Vaults can hold multiple ERC-20 tokens simultaneously
- **Non-Transferable Shares**: Shares represent ownership but cannot be transferred (prevents speculation)
- **Governance Token Wrapping**: Optional wrapping of shares into transferable governance tokens
- **Diamond Pattern**: Built on ERC-2535 for modular strategy facets

### Prerequisites

- Solidity ^0.8.0
- OpenZeppelin Contracts v5.x
- Chainlink Price Feeds (for oracle integration)
- Basic understanding of ERC-20 and ERC-2535 (Diamond) standards

---

## Quick Start

### 1. Install Dependencies

```bash
npm install @openzeppelin/contracts @chainlink/contracts
```

### 2. Import the Interface

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC_MAS} from "./interfaces/IERC_MAS.sol";
```

### 3. Interact with a Vault

```solidity
contract MyDApp {
    IERC_MAS public vault;

    constructor(address vaultAddress) {
        vault = IERC_MAS(vaultAddress);
    }

    function depositToVault(address token, uint256 amount) external {
        // Approve token transfer
        IERC20(token).approve(address(vault), amount);

        // Deposit into vault
        uint256 shares = vault.deposit(token, amount);

        // Shares are now credited to msg.sender
    }

    function withdrawFromVault(uint256 shares) external {
        // Withdraw proportional amounts of all assets
        vault.withdraw(shares);

        // Assets are now transferred to msg.sender
    }
}
```

---

## Integration Patterns

### Pattern 1: Read-Only Integration (View Functions)

Use this pattern when you only need to display vault information without modifying state.

```solidity
contract VaultDashboard {
    function getVaultInfo(address vaultAddress, address user)
        external
        view
        returns (
            uint256 userShares,
            uint256 userValue,
            uint256 totalShares,
            uint256 totalValue,
            address[] memory assets
        )
    {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        userShares = vault.sharesOf(user);
        userValue = vault.valueOfShares(user);
        totalShares = vault.totalShares();
        totalValue = vault.totalValue();

        // Get all assets
        uint256 assetCount = vault.getAssets().length;
        assets = new address[](assetCount);
        for (uint256 i = 0; i < assetCount; i++) {
            assets[i] = vault.getAssets()[i];
        }
    }
}
```

### Pattern 2: Deposit/Withdraw Integration

Use this pattern for applications that need to deposit or withdraw assets.

```solidity
contract VaultManager {
    using SafeERC20 for IERC20;

    event Deposited(address indexed vault, address indexed user, address token, uint256 amount, uint256 shares);
    event Withdrawn(address indexed vault, address indexed user, uint256 shares);

    function depositOnBehalfOf(
        address vaultAddress,
        address token,
        uint256 amount,
        address beneficiary
    ) external returns (uint256 shares) {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        // Transfer tokens from msg.sender to this contract
        IERC20(token).safeTransferFrom(msg.sender, address(this), amount);

        // Approve vault to spend tokens
        IERC20(token).safeApprove(vaultAddress, amount);
    }
}
```

### Pattern 3: Governance Token Integration

Use this pattern for applications that need to wrap/unwrap shares into governance tokens.

```solidity
contract GovernanceIntegration {
    using SafeERC20 for IERC20;

    event SharesWrapped(address indexed vault, address indexed user, uint256 shares, uint256 governanceTokens);
    event SharesUnwrapped(address indexed vault, address indexed user, uint256 governanceTokens, uint256 shares);

    function wrapSharesForGovernance(
        address vaultAddress,
        uint256 shares
    ) external returns (uint256 governanceTokens) {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        // Wrap shares into governance tokens
        governanceTokens = vault.wrapShares(shares);

        emit SharesWrapped(vaultAddress, msg.sender, shares, governanceTokens);
    }

    function unwrapGovernanceTokens(
        address vaultAddress,
        uint256 governanceTokens
    ) external returns (uint256 shares) {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        // Get governance token address
        address govToken = vault.governanceToken();
        require(govToken != address(0), "Governance token not set");

        // Approve vault to burn governance tokens
        IERC20(govToken).safeApprove(vaultAddress, governanceTokens);

        // Unwrap governance tokens back to shares
        shares = vault.unwrapShares(governanceTokens);

        emit SharesUnwrapped(vaultAddress, msg.sender, governanceTokens, shares);
    }

    function getGovernanceVotingPower(
        address vaultAddress,
        address user
    ) external view returns (uint256 votingPower) {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        address govToken = vault.governanceToken();
        if (govToken == address(0)) return 0;

        // Voting power = governance token balance
        votingPower = IERC20(govToken).balanceOf(user);
    }
}
```

### Pattern 4: Multi-Asset Portfolio Management

Use this pattern for applications managing multi-asset portfolios.

```solidity
contract PortfolioManager {
    struct AssetAllocation {
        address token;
        uint256 balance;
        uint256 valueUSD;
        uint256 percentage; // Basis points (10000 = 100%)
    }

    function getPortfolioAllocation(
        address vaultAddress
    ) external view returns (AssetAllocation[] memory allocations) {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        address[] memory assets = vault.getAssets();
        uint256 totalValue = vault.totalValue();

        allocations = new AssetAllocation[](assets.length);

        for (uint256 i = 0; i < assets.length; i++) {
            address token = assets[i];
            uint256 balance = vault.getAssetBalance(token);
            uint256 valueUSD = _calculateAssetValue(vault, token, balance);
            uint256 percentage = totalValue > 0
                ? (valueUSD * 10000) / totalValue
                : 0;

            allocations[i] = AssetAllocation({
                token: token,
                balance: balance,
                valueUSD: valueUSD,
                percentage: percentage
            });
        }
    }

    function _calculateAssetValue(
        IERC_MAS vault,
        address token,
        uint256 balance
    ) internal view returns (uint256 valueUSD) {
        // Implementation depends on oracle integration
        // This is a simplified example
        return balance; // Replace with actual oracle price calculation
    }

    function rebalancePortfolio(
        address vaultAddress,
        uint256[] memory targetPercentages
    ) external {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        // Get current allocation
        AssetAllocation[] memory current = this.getPortfolioAllocation(vaultAddress);

        require(current.length == targetPercentages.length, "Length mismatch");

        // Calculate rebalancing trades
        // (Implementation depends on specific rebalancing strategy)

        // Execute trades through vault's strategy facets
        // (Requires Diamond pattern with rebalancing facet)
    }
}
```

---

## Code Examples

### Example 1: Simple Deposit and Withdraw

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC_MAS} from "./interfaces/IERC_MAS.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract SimpleVaultUser {
    IERC_MAS public immutable vault;

    constructor(address _vault) {
        vault = IERC_MAS(_vault);
    }

    /// @notice Deposit tokens into the vault
    /// @param token Address of the ERC-20 token to deposit
    /// @param amount Amount of tokens to deposit
    /// @return shares Number of shares minted
    function deposit(address token, uint256 amount) external returns (uint256 shares) {
        // 1. Transfer tokens from user to this contract
        IERC20(token).transferFrom(msg.sender, address(this), amount);

        // 2. Approve vault to spend tokens
        IERC20(token).approve(address(vault), amount);

        // 3. Deposit into vault
        shares = vault.deposit(token, amount);

        // 4. Shares are now credited to msg.sender in the vault
    }

    /// @notice Withdraw all shares from the vault
    /// @return success True if withdrawal was successful
    function withdrawAll() external returns (bool success) {
        // 1. Get user's share balance
        uint256 shares = vault.sharesOf(msg.sender);
        require(shares > 0, "No shares to withdraw");

        // 2. Withdraw all shares (proportional amounts of all assets)
        vault.withdraw(shares);

        // 3. Assets are now transferred to msg.sender
        return true;
    }
}
```

### Example 2: Vault Analytics Dashboard

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC_MAS} from "./interfaces/IERC_MAS.sol";

contract VaultAnalytics {
    struct VaultMetrics {
        uint256 totalShares;
        uint256 totalValueUSD;
        uint256 assetCount;
        uint256 sharePrice; // USD per share (18 decimals)
    }

    struct UserMetrics {
        uint256 shares;
        uint256 valueUSD;
        uint256 ownershipPercentage; // Basis points (10000 = 100%)
    }

    function getVaultMetrics(address vaultAddress)
        external
        view
        returns (VaultMetrics memory metrics)
    {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        metrics.totalShares = vault.totalShares();
        metrics.totalValueUSD = vault.totalValue();
        metrics.assetCount = vault.getAssets().length;
        metrics.sharePrice = metrics.totalShares > 0
            ? (metrics.totalValueUSD * 1e18) / metrics.totalShares
            : 1e18; // 1 USD per share initially
    }

    function getUserMetrics(address vaultAddress, address user)
        external
        view
        returns (UserMetrics memory metrics)
    {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        metrics.shares = vault.sharesOf(user);
        metrics.valueUSD = vault.valueOfShares(user);

        uint256 totalShares = vault.totalShares();
        metrics.ownershipPercentage = totalShares > 0
            ? (metrics.shares * 10000) / totalShares
            : 0;
    }
}
```

### Example 3: Batch Operations

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC_MAS} from "./interfaces/IERC_MAS.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract BatchVaultOperations {
    using SafeERC20 for IERC20;

    /// @notice Deposit multiple tokens in a single transaction
    /// @param vaultAddress Address of the vault
    /// @param tokens Array of token addresses to deposit
    /// @param amounts Array of token amounts to deposit
    /// @return totalShares Total shares minted across all deposits
    function batchDeposit(
        address vaultAddress,
        address[] calldata tokens,
        uint256[] calldata amounts
    ) external returns (uint256 totalShares) {
        require(tokens.length == amounts.length, "Length mismatch");

        IERC_MAS vault = IERC_MAS(vaultAddress);

        for (uint256 i = 0; i < tokens.length; i++) {
            // Transfer tokens from user
            IERC20(tokens[i]).safeTransferFrom(msg.sender, address(this), amounts[i]);

            // Approve vault
            IERC20(tokens[i]).safeApprove(vaultAddress, amounts[i]);

            // Deposit
            uint256 shares = vault.deposit(tokens[i], amounts[i]);
            totalShares += shares;
        }
    }

    /// @notice Get balances of all assets in the vault
    /// @param vaultAddress Address of the vault
    /// @return tokens Array of token addresses
    /// @return balances Array of token balances
    function getAllAssetBalances(address vaultAddress)
        external
        view
        returns (address[] memory tokens, uint256[] memory balances)
    {
        IERC_MAS vault = IERC_MAS(vaultAddress);

        tokens = vault.getAssets();
        balances = new uint256[](tokens.length);

        for (uint256 i = 0; i < tokens.length; i++) {
            balances[i] = vault.getAssetBalance(tokens[i]);
        }
    }
}
```

---

## Best Practices

### 1. Always Check Approvals

Before depositing tokens, ensure the vault has sufficient allowance:

```solidity
uint256 currentAllowance = IERC20(token).allowance(msg.sender, vaultAddress);
if (currentAllowance < amount) {
    IERC20(token).approve(vaultAddress, amount);
}
```

### 2. Handle Non-Transferable Shares

Remember that shares are non-transferable by default. If you need transferability, use the governance token wrapping feature:

```solidity
// ❌ This will fail - shares are non-transferable
// vault.transfer(recipient, shares);

// ✅ Correct approach - wrap to governance token first
uint256 govTokens = vault.wrapShares(shares);
IERC20(vault.governanceToken()).transfer(recipient, govTokens);
```

### 3. Use SafeERC20 for Token Operations

Always use OpenZeppelin's `SafeERC20` library to handle edge cases:

```solidity
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

using SafeERC20 for IERC20;

// ✅ Safe transfer
IERC20(token).safeTransfer(recipient, amount);

// ✅ Safe transferFrom
IERC20(token).safeTransferFrom(sender, recipient, amount);
```

### 4. Validate Oracle Prices

When integrating with price oracles, always validate the data:

```solidity
function validatePrice(AggregatorV3Interface priceFeed) internal view {
    (, int256 price, , uint256 updatedAt, ) = priceFeed.latestRoundData();

    require(price > 0, "Invalid price");
    require(block.timestamp - updatedAt < 1 hours, "Stale price");
}
```

### 5. Handle Multi-Asset Withdrawals

When withdrawing, remember that you receive proportional amounts of ALL assets:

```solidity
function withdrawAndHandleAssets(address vaultAddress, uint256 shares) external {
    IERC_MAS vault = IERC_MAS(vaultAddress);

    // Get assets before withdrawal
    address[] memory assets = vault.getAssets();
    uint256[] memory balancesBefore = new uint256[](assets.length);

    for (uint256 i = 0; i < assets.length; i++) {
        balancesBefore[i] = IERC20(assets[i]).balanceOf(msg.sender);
    }

    // Withdraw
    vault.withdraw(shares);

    // Handle received assets
    for (uint256 i = 0; i < assets.length; i++) {
        uint256 received = IERC20(assets[i]).balanceOf(msg.sender) - balancesBefore[i];
        // Process received tokens...
    }
}
```

### 6. Gas Optimization

For gas-efficient integrations:

```solidity
// ❌ Inefficient - multiple external calls
uint256 shares = vault.sharesOf(user);
uint256 value = vault.valueOfShares(user);
uint256 total = vault.totalValue();

// ✅ Efficient - batch view calls in a single contract
struct UserData {
    uint256 shares;
    uint256 value;
    uint256 totalValue;
}

function getUserDataBatch(address vaultAddress, address user)
    external
    view
    returns (UserData memory data)
{
    IERC_MAS vault = IERC_MAS(vaultAddress);
    data.shares = vault.sharesOf(user);
    data.value = vault.valueOfShares(user);
    data.totalValue = vault.totalValue();
}
```

### 7. Error Handling

Always handle potential errors gracefully:

```solidity
function safeDeposit(address vaultAddress, address token, uint256 amount)
    external
    returns (bool success, uint256 shares)
{
    try IERC_MAS(vaultAddress).deposit(token, amount) returns (uint256 _shares) {
        shares = _shares;
        success = true;
    } catch Error(string memory reason) {
        // Handle revert with reason
        emit DepositFailed(vaultAddress, token, amount, reason);
        success = false;
    } catch (bytes memory) {
        // Handle revert without reason
        emit DepositFailed(vaultAddress, token, amount, "Unknown error");
        success = false;
    }
}
```

---

## Troubleshooting

### Common Issues and Solutions

#### Issue 1: "ERC20: insufficient allowance"

**Cause:** Vault doesn't have approval to spend your tokens.

**Solution:**

```solidity
// Approve vault before depositing
IERC20(token).approve(vaultAddress, amount);
vault.deposit(token, amount);
```

#### Issue 2: "InsufficientShares" error on withdrawal

**Cause:** Trying to withdraw more shares than you own.

**Solution:**

```solidity
// Check balance before withdrawing
uint256 userShares = vault.sharesOf(msg.sender);
require(shares <= userShares, "Insufficient shares");
vault.withdraw(shares);
```

#### Issue 3: "NonTransferable" error when transferring shares

**Cause:** Shares are non-transferable by design.

**Solution:**

```solidity
// Wrap shares to governance token first
uint256 govTokens = vault.wrapShares(shares);
IERC20(vault.governanceToken()).transfer(recipient, govTokens);
```

#### Issue 4: "governance tokenNotConfigured" error when wrapping

**Cause:** Governance token not set in the vault.

**Solution:**

```solidity
// Check if governance token is configured
address govToken = vault.governanceToken();
require(govToken != address(0), "Governance token not configured");

// Then wrap
vault.wrapShares(shares);
```

#### Issue 5: "StalePrice" error on deposit/withdraw

**Cause:** Oracle price data is outdated.

**Solution:**

```solidity
// Wait for oracle to update, or use a different oracle
// Check oracle freshness before operations
(, , , uint256 updatedAt, ) = priceFeed.latestRoundData();
require(block.timestamp - updatedAt < 1 hours, "Price too old");
```

#### Issue 6: Gas limit exceeded on multi-asset operations

**Cause:** Too many assets in the vault.

**Solution:**

```solidity
// Use batch operations or split into multiple transactions
// Limit number of assets per vault (recommended: < 10)
```

### Debugging Tips

#### 1. Check Vault State

```solidity
function debugVaultState(address vaultAddress) external view returns (
    uint256 totalShares,
    uint256 totalValue,
    uint256 assetCount,
    address[] memory assets
) {
    IERC_MAS vault = IERC_MAS(vaultAddress);
    totalShares = vault.totalShares();
    totalValue = vault.totalValue();
    assets = vault.getAssets();
    assetCount = assets.length;
}
```

#### 2. Verify Token Approvals

```solidity
function checkApproval(address token, address owner, address spender)
    external
    view
    returns (uint256 allowance)
{
    allowance = IERC20(token).allowance(owner, spender);
}
```

#### 3. Simulate Operations

```solidity
// Use staticcall to simulate without state changes
(bool success, bytes memory result) = vaultAddress.staticcall(
    abi.encodeWithSelector(IERC_MAS.deposit.selector, token, amount)
);
```

### Reference Materials

- **GitHub Issues**: https://github.com/Sun-of-Siberia/BOLD-APEX/issues
- **Discussions**: https://github.com/Sun-of-Siberia/BOLD-APEX/issues/35
- **Reference Implementation**: https://github.com/Sun-of-Siberia/BOLD-APEX (reference implementation)
- **MAS Specification (Core)**: See `EIPS/EIP-MAS.md`

---

## Additional Resources

- **MAS Specification (Pre-EIP)**: `EIPS/EIP-MAS.md`
- **Draft with Governance Extension**: `EIPS/eip-draft-mas.md`
- **API Reference**: `EIPS/erc-mas-api-reference.md`
- **Security Guide**: `EIPS/erc-mas-security.md`
- **Migration from ERC-4626**: `EIPS/erc-mas-migration-from-erc4626.md`
- **Gas Optimization**: `EIPS/erc-mas-gas-optimization.md`
- **Compliance Mapping**: `EIPS/erc-mas-compliance.md`

---

**License:** CC0-1.0 (Public Domain)
**Author:** Bro (@Sun-of-Siberia)
**Last Updated:** 2025-11-20
