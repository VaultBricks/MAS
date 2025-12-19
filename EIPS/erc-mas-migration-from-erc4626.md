# Migrating from ERC-4626 to ERC-MAS

**Version:** 1.0
**Last Updated:** 2025-11-20
**Author:** Bro (@Sun-of-Siberia)
**License:** CC0-1.0 (Public Domain)

---

## Table of Contents

1. [Overview](#overview)
2. [Key Differences](#key-differences)
3. [Function Mapping](#function-mapping)
4. [Migration Steps](#migration-steps)
5. [Code Examples](#code-examples)
6. [Compatibility Considerations](#compatibility-considerations)

---

## Overview

This guide helps developers migrate from **ERC-4626 (Tokenized Vault Standard)** to **ERC-MAS (Multi-Asset Standard Standard)**.

### When to Use Each Standard

| Use Case                                       | ERC-4626             | ERC-MAS                       |
| ---------------------------------------------- | -------------------- | ------------------------------ |
| Pooled vault (multiple users, single contract) | ✅ Ideal             | ❌ Not suitable                |
| Personal vault (one user per contract)         | ❌ Overkill          | ✅ Ideal                       |
| Single asset strategy                          | ✅ Designed for this | ⚠️ Possible but not optimal    |
| Multi-asset portfolio                          | ❌ Not supported     | ✅ Designed for this           |
| Transferable shares                            | ✅ Default           | ❌ Non-transferable by default |
| Modular strategies (Diamond pattern)           | ❌ Not standard      | ✅ Built-in                    |
| Self-custody requirement                       | ⚠️ Shared custody    | ✅ 100% self-custody           |

---

## Key Differences

### 1. Vault Ownership Model

**ERC-4626:**

- **Pooled vault**: Multiple users deposit into a single contract
- **Shared custody**: All users trust the same vault operator
- **Shared strategy**: All users follow the same investment strategy

**ERC-MAS:**

- **Personal vault**: Each user has their own vault contract
- **Self-custody**: Each user owns their vault contract
- **Personalized strategy**: Each vault can have different strategy facets

### 2. Asset Support

**ERC-4626:**

```solidity
// Single underlying asset
address public asset; // e.g., USDC

function deposit(uint256 assets, address receiver) external returns (uint256 shares);
```

**ERC-MAS:**

```solidity
// Multiple assets supported
function getAssets() external view returns (address[] memory);

function deposit(address[] calldata assets, uint256[] calldata amounts)
    external
    returns (uint256 shares);
```

### 3. Share Transferability

**ERC-4626:**

- Shares are **transferable** ERC-20 tokens
- Users can trade shares on secondary markets
- Enables speculation and liquidity

**ERC-MAS:**

- Shares are **non-transferable** by default
- Prevents speculation and wash trading
- Optional wrapping into transferable governance tokens

### 4. Valuation Method

**ERC-4626:**

```solidity
// Share price based on single asset
uint256 sharePrice = totalAssets() / totalSupply();
```

**ERC-MAS:**

```solidity
// Share price based on USD value of all assets
uint256 sharePrice = totalValue() / totalShares(); // USD-denominated
```

### 5. Architecture

**ERC-4626:**

- Monolithic contract
- Strategy changes require redeployment or complex upgrade patterns

**ERC-MAS:**

- Diamond pattern (ERC-2535)
- Modular strategy facets can be added/removed dynamically

---

## Function Mapping

### Core Functions

| ERC-4626                                                    | MAS                                           | Notes                                      |
| ----------------------------------------------------------- | --------------------------------------------- | ------------------------------------------ |
| `deposit(uint256 assets, address receiver)`                 | `deposit(address[] assets, uint256[] amounts)` | Multi-asset support                        |
| `mint(uint256 shares, address receiver)`                    | N/A                                           | Not in MAS core (use deposit)             |
| `withdraw(uint256 assets, address receiver, address owner)` | `withdraw(uint256 shares)`                    | Returns all assets proportionally          |
| `redeem(uint256 shares, address receiver, address owner)`   | `withdraw(uint256 shares)`                    | Same as withdraw in MAS                    |
| N/A                                                         | `wrapShares(uint256 shares)`                  | New: Wrap to governance token              |
| N/A                                                         | `unwrapShares(uint256 governanceTokens)`      | New: Unwrap from governance token          |

### View Functions

| ERC-4626                          | MAS                             | Notes                                     |
| --------------------------------- | ------------------------------- | ----------------------------------------- |
| `asset()`                         | `getAssets()`                    | Returns array instead of single address   |
| `totalAssets()`                   | `totalValue()`                   | Returns USD value instead of asset amount |
| `convertToShares(uint256 assets)` | N/A                              | Use deposit preview instead               |
| `convertToAssets(uint256 shares)` | `valueOfShares(address user)`    | Returns USD value                         |
| `maxDeposit(address)`             | N/A                              | No deposit limits in standard MAS         |
| `maxMint(address)`                | N/A                              | No mint limits in standard MAS            |
| `maxWithdraw(address owner)`      | `sharesOf(address user)`         | User can withdraw all shares              |
| `maxRedeem(address owner)`        | `sharesOf(address user)`         | Same as maxWithdraw                       |
| `previewDeposit(uint256 assets)`  | N/A                              | Calculate manually using totalValue       |
| `previewMint(uint256 shares)`     | N/A                              | Not applicable                            |
| `previewWithdraw(uint256 assets)` | N/A                              | Not applicable (multi-asset)              |
| `previewRedeem(uint256 shares)`   | `valueOfShares(address user)`    | Returns USD value                         |
| N/A                               | `getAssetBalance(address asset)` | New: Get balance of specific asset        |
| N/A                               | `governanceToken()`              | New: Get governance token address         |
| N/A                               | `sharesTransferable()`           | New: Check if shares are transferable     |

### ERC-20 Functions (Shares)

| ERC-4626                     | ERC-MAS            | Notes                       |
| ---------------------------- | ------------------- | --------------------------- |
| `totalSupply()`              | `totalShares()`     | Renamed for clarity         |
| `balanceOf(address)`         | `sharesOf(address)` | Renamed for clarity         |
| `transfer(address, uint256)` | ❌ Not supported    | Shares are non-transferable |

### Step 3: Handle Multi-Asset Deposits

**ERC-4626 (Single Asset):**

```solidity
// Deposit 1000 USDC
uint256 shares = vault.deposit(1000e6, msg.sender);
```

**ERC-MAS (Multi-Asset):**

```solidity
// Deposit 1 WETH + 0.05 WBTC
address[] memory assets = new address[](2);
assets[0] = address(weth);
assets[1] = address(wbtc);

uint256[] memory amounts = new uint256[](2);
amounts[0] = 1 ether;
amounts[1] = 0.05e8;

uint256 shares = vault.deposit(assets, amounts);
```

### Step 4: Update Withdrawal Logic

**ERC-4626:**

```solidity
// Withdraw specific amount of underlying asset
uint256 assetsReceived = vault.withdraw(1000e6, msg.sender, msg.sender);
```

**ERC-MAS:**

```solidity
// Withdraw proportional amounts of ALL assets
uint256 sharesToWithdraw = vault.sharesOf(msg.sender);
(address[] memory assets, uint256[] memory amounts) = vault.withdraw(sharesToWithdraw);

// Handle received assets
for (uint256 i = 0; i < assets.length; i++) {
    // Process each asset...
}
```

### Step 5: Handle Share Transfers

**ERC-4626 (Transferable Shares):**

```solidity
// Transfer shares to another user
vault.transfer(recipient, 100e18);
```

**ERC-MAS (Non-Transferable Shares):**

```solidity
// ❌ This will fail - shares are non-transferable
// vault.transfer(recipient, 100e18);

// ✅ Correct approach - wrap to governance token first
uint256 govTokens = vault.wrapShares(100e18);
IERC20(vault.governanceToken()).transfer(recipient, govTokens);
```

### Step 6: Update Valuation Calculations

**ERC-4626:**

```solidity
// Get total value in underlying asset
uint256 totalAssets = vault.totalAssets(); // e.g., 1000000 USDC (6 decimals)

// Get user's asset value
uint256 userShares = vault.balanceOf(user);
uint256 userAssets = vault.convertToAssets(userShares);
```

**ERC-MAS:**

```solidity
// Get total value in USD
uint256 totalValue = vault.totalValue(); // e.g., 1000000e18 USD (18 decimals)

// Get user's USD value
uint256 userValue = vault.valueOfShares(user); // USD value (18 decimals)

// Get individual asset balances
address[] memory assets = vault.getAssets();
for (uint256 i = 0; i < assets.length; i++) {
    uint256 balance = vault.getAssetBalance(assets[i]);
}
```

---

## Code Examples

### Example 1: Migrating a Simple Deposit Function

**Before (ERC-4626):**

```solidity
function depositToVault(IERC4626 vault, uint256 amount) external {
    address asset = vault.asset();
    IERC20(asset).transferFrom(msg.sender, address(this), amount);
    IERC20(asset).approve(address(vault), amount);
    uint256 shares = vault.deposit(amount, msg.sender);
}
```

**After (ERC-MAS):**

```solidity
function depositToVault(IERC_MAS vault, address token, uint256 amount) external {
    IERC20(token).transferFrom(msg.sender, address(this), amount);
    IERC20(token).approve(address(vault), amount);

    address[] memory assets = new address[](1);
    assets[0] = token;

    uint256[] memory amounts = new uint256[](1);
    amounts[0] = amount;

    uint256 shares = vault.deposit(assets, amounts);
}
```

### Example 2: Migrating a Withdrawal Function

**Before (ERC-4626):**

```solidity
function withdrawFromVault(IERC4626 vault, uint256 assets) external {
    uint256 shares = vault.withdraw(assets, msg.sender, msg.sender);
}
```

**After (ERC-MAS):**

```solidity
function withdrawFromVault(IERC_MAS vault, uint256 shares) external {
    (address[] memory assets, uint256[] memory amounts) = vault.withdraw(shares);

    // Assets are automatically transferred to msg.sender
    // Handle received assets as needed
}
```

### Example 3: Migrating a Dashboard View

**Before (ERC-4626):**

```solidity
struct VaultInfo {
    address asset;
    uint256 totalAssets;
    uint256 totalSupply;
    uint256 sharePrice;
}

function getVaultInfo(IERC4626 vault) external view returns (VaultInfo memory info) {
    info.asset = vault.asset();
    info.totalAssets = vault.totalAssets();
    info.totalSupply = vault.totalSupply();
    info.sharePrice = vault.convertToAssets(1e18); // Price per share
}
```

**After (ERC-MAS):**

```solidity
struct VaultInfo {
    address[] assets;
    uint256 totalValue;
    uint256 totalShares;
    uint256 sharePrice;
}

function getVaultInfo(IERC_MAS vault) external view returns (VaultInfo memory info) {
    info.assets = vault.getAssets();
    info.totalValue = vault.totalValue();
    info.totalShares = vault.totalShares();
    info.sharePrice = info.totalShares > 0
        ? (info.totalValue * 1e18) / info.totalShares
        : 1e18; // 1 USD per share initially
}
```

---

## Compatibility Considerations

### 1. Breaking Changes

The following ERC-4626 features are **NOT** supported in ERC-MAS:

- ❌ `mint()` function (use `deposit()` instead)
- ❌ `redeem()` function (use `withdraw()` instead)
- ❌ Share transfers (`transfer()`, `transferFrom()`)
- ❌ Share approvals (`approve()`, `allowance()`)
- ❌ Preview functions (`previewDeposit()`, `previewMint()`, etc.)
- ❌ Max functions (`maxDeposit()`, `maxMint()`, etc.)

### 2. New Features in ERC-MAS

The following features are **NEW** in ERC-MAS:

- ✅ Multi-asset support (`getAssets()`, `getAssetBalance()`)
- ✅ Governance token wrapping (`wrapShares()`, `unwrapShares()`)
- ✅ USD-based valuation (`totalValue()`, `valueOfShares()`)
- ✅ Non-transferable shares by default
- ✅ Diamond pattern for modular strategies

### 3. Decimal Handling

**ERC-4626:**

- Share decimals match underlying asset decimals
- Example: USDC vault → 6 decimal shares

**ERC-MAS:**

- Shares always use 18 decimals (USD-denominated)
- Governance tokens may use different decimals (e.g., 6 for governance token)

```solidity
// ERC-4626
uint256 shares = 1000e6; // 1000 shares (6 decimals, matches USDC)

// ERC-MAS
uint256 shares = 1000e18; // 1000 shares (18 decimals, USD-denominated)
uint256 govTokens = 1000e6; // 1000 governance token (6 decimals)
```

### 4. Event Differences

**ERC-4626 Events:**

```solidity
event Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares);
event Withdraw(address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares);
```

**ERC-MAS Events:**

```solidity
event Deposited(address indexed user, address[] assets, uint256[] amounts, uint256 sharesMinted, uint256 totalValue);
event Withdrawn(address indexed user, address[] assets, uint256[] amounts, uint256 sharesBurned, uint256 totalValue);
event SharesWrapped(address indexed user, uint256 sharesBurned, uint256 governanceTokensMinted, uint256 usdValue);
event SharesUnwrapped(address indexed user, uint256 governanceTokensBurned, uint256 sharesMinted, uint256 usdValue);
```

---

## Migration Checklist

- [ ] Understand the personal vault paradigm (one vault per user)
- [ ] Update contract interfaces from `IERC4626` to `IERC_MAS`
- [ ] Modify deposit functions to support multi-asset arrays
- [ ] Update withdrawal logic to handle proportional multi-asset withdrawals
- [ ] Remove share transfer functionality (or implement governance token wrapping)
- [ ] Update valuation calculations to use USD-based pricing
- [ ] Handle 18-decimal shares instead of asset-matched decimals
- [ ] Update event listeners for new event signatures
- [ ] Test with multi-asset scenarios
- [ ] Implement governance token wrapping if transferability is needed
- [ ] Update documentation and user interfaces

---

## Additional Resources

- **MAS Specification (Pre-EIP)**: `EIPS/EIP-MAS.md`
- **Draft with Governance Extension**: `EIPS/eip-draft-mas.md`
- **API Reference**: `EIPS/erc-mas-api-reference.md`
- **Integration Guide**: `EIPS/erc-mas-integration-guide.md`
- **Security Guide**: `EIPS/erc-mas-security.md`
- **Gas Optimization**: `EIPS/erc-mas-gas-optimization.md`
- **Compliance Mapping**: `EIPS/erc-mas-compliance.md`

---

**License:** CC0-1.0 (Public Domain)
**Author:** Bro (@Sun-of-Siberia)
**Last Updated:** 2025-11-20

---

## Migration Steps

### Step 1: Understand the Paradigm Shift

**Before (ERC-4626):**

```
┌─────────────────────────────┐
│      Pooled Vault (ERC-4626)│
│  ┌─────────────────────────┐│
│  │  User A: 100 shares     ││
│  │  User B: 200 shares     ││
│  │  User C: 150 shares     ││
│  └─────────────────────────┘│
│  Total Assets: 1000 USDC    │
└─────────────────────────────┘
```

**After (ERC-MAS):**

```
┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│ Vault A      │  │ Vault B      │  │ Vault C      │
│ (User A)     │  │ (User B)     │  │ (User C)     │
│ 100 shares   │  │ 200 shares   │  │ 150 shares   │
│ WETH + WBTC  │  │ WETH + PAXG  │  │ WETH only    │
└──────────────┘  └──────────────┘  └──────────────┘
```

### Step 2: Update Contract Interfaces

**ERC-4626 Code:**

```solidity
import {IERC4626} from "@openzeppelin/contracts/interfaces/IERC4626.sol";

contract MyDApp {
    IERC4626 public vault;

    function depositToVault(uint256 amount) external {
        IERC20(vault.asset()).approve(address(vault), amount);
        vault.deposit(amount, msg.sender);
    }
}
```

**ERC-MAS Code:**

```solidity
import {IERC_MAS} from "./interfaces/IERC_MAS.sol";

contract MyDApp {
    IERC_MAS public vault;

    function depositToVault(address token, uint256 amount) external {
        IERC20(token).approve(address(vault), amount);

        address[] memory assets = new address[](1);
        assets[0] = token;

        uint256[] memory amounts = new uint256[](1);
        amounts[0] = amount;

        vault.deposit(assets, amounts);
    }
}
```
