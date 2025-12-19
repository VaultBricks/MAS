# MAS (Multi-Asset Standard) API Reference

**Version:** 1.0
**Last Updated:** 2025-11-20
**Author:** Bro (@Sun-of-Siberia)
**License:** CC0-1.0 (Public Domain)

---

## Table of Contents

1. [Overview](#overview)
2. [Core Functions](#core-functions)
3. [View Functions](#view-functions)
4. [Events](#events)
5. [Error Codes](#error-codes)

---

## Overview

This document provides a complete API reference for the **MAS (Multi-Asset Standard)** interface family. All
implementations described here MUST conform to this interface to be considered MAS-compliant.

### Interface Identifier

```solidity
interface IERC_MAS {
    // Interface ID: 0x???????? (TBD after finalization)
}
```

> Note: `IERC_MAS` in this document refers to the extended MAS interface that includes governance-wrapping and
> additional view helpers on top of the core interface defined in `EIPS/EIP-MAS.md`.

### Solidity Version

- **Minimum:** `^0.8.0`
- **Recommended:** `^0.8.24`

---

## Core Functions

### deposit()

Deposit assets into the vault and receive shares.

```solidity
function deposit(address[] calldata assets, uint256[] calldata amounts)
    external
    returns (uint256 shares);
```

#### Parameters

| Name      | Type        | Description                                        |
| --------- | ----------- | -------------------------------------------------- |
| `assets`  | `address[]` | Array of ERC-20 token addresses to deposit         |
| `amounts` | `uint256[]` | Array of amounts to deposit (same order as assets) |

#### Returns

| Name     | Type      | Description                             |
| -------- | --------- | --------------------------------------- |
| `shares` | `uint256` | Number of vault shares minted to caller |

#### Requirements

- MUST revert if `assets.length != amounts.length`
- MUST revert if any amount is zero
- MUST revert if any asset is not supported by the vault
- MUST calculate shares based on total USD value of deposited assets
- MUST emit `Deposited` event
- MUST transfer tokens from caller to vault
- MUST mint shares to caller

#### Share Calculation Formula

```solidity
// Initial deposit (totalShares == 0)
shares = depositValueUSD  // depositValueUSD is in 18 decimals; 1 share = 1 USD (18 decimals)

// Subsequent deposits
shares = (depositValueUSD * totalShares) / totalValue
```

#### Example Usage

```solidity
IERC_MAS vault = IERC_MAS(vaultAddress);

// Approve tokens
IERC20(weth).approve(vaultAddress, 1 ether);
IERC20(wbtc).approve(vaultAddress, 0.05e8);

// Deposit multiple assets
address[] memory assets = new address[](2);
assets[0] = address(weth);
assets[1] = address(wbtc);

uint256[] memory amounts = new uint256[](2);
amounts[0] = 1 ether;      // 1 WETH
amounts[1] = 0.05e8;       // 0.05 WBTC

uint256 shares = vault.deposit(assets, amounts);
```

#### Events Emitted

- `Deposited(user, assets, amounts, sharesMinted, totalValue)`

---

### withdraw()

Withdraw assets from the vault by burning shares.

```solidity
function withdraw(uint256 shares)
    external
    returns (address[] memory assets, uint256[] memory amounts);
```

#### Parameters

| Name     | Type      | Description                    |
| -------- | --------- | ------------------------------ |
| `shares` | `uint256` | Number of vault shares to burn |

#### Returns

| Name      | Type        | Description                                       |
| --------- | ----------- | ------------------------------------------------- |
| `assets`  | `address[]` | Array of token addresses withdrawn                |
| `amounts` | `uint256[]` | Array of amounts withdrawn (same order as assets) |

#### Requirements

- MUST revert if `shares` exceeds caller's balance
- MUST withdraw proportional amounts of ALL vault assets
- MUST emit `Withdrawn` event
- MUST burn shares from caller
- MUST transfer assets to caller

#### Withdrawal Calculation Formula

```solidity
// For each asset in the vault:
withdrawAmount = (shares * assetBalance) / totalShares
```

#### Example Usage

```solidity
IERC_MAS vault = IERC_MAS(vaultAddress);

// Withdraw all user's shares
uint256 userShares = vault.sharesOf(msg.sender);
(address[] memory assets, uint256[] memory amounts) = vault.withdraw(userShares);

// Process withdrawn assets
for (uint256 i = 0; i < assets.length; i++) {
    // Handle received tokens...
}
```

#### Events Emitted

- `Withdrawn(user, assets, amounts, sharesBurned, totalValue)`

---

### wrapShares()

Wrap vault shares into transferable governance tokens.

```solidity
function wrapShares(uint256 shares) external returns (uint256 governanceTokens);
```

#### Parameters

| Name     | Type      | Description                    |
| -------- | --------- | ------------------------------ |
| `shares` | `uint256` | Number of vault shares to wrap |

#### Returns

| Name               | Type      | Description                        |
| ------------------ | --------- | ---------------------------------- |
| `governanceTokens` | `uint256` | Number of governance tokens minted |

#### Requirements

- MUST revert if `shares` exceeds caller's balance
- MUST revert if governance token is not configured
- MUST burn vault shares from caller
- MUST mint governance tokens to caller
- MUST emit `SharesWrapped` event
- MUST maintain 1:1 USD value equivalence

#### Wrapping Formula

```solidity
// Governance token typically has different decimals (e.g., 6 for governance token)
// Conversion maintains USD value equivalence
governanceTokens = (sharesValueUSD * 10^govTokenDecimals) / 1e18
```

#### Example Usage

```solidity
IERC_MAS vault = IERC_MAS(vaultAddress);

// Wrap 1000 shares into governance tokens
uint256 shares = 1000e18;
uint256 govTokens = vault.wrapShares(shares);

// Governance tokens can now be transferred
address govToken = vault.governanceToken();
IERC20(govToken).transfer(recipient, govTokens);
```

#### Events Emitted

- `SharesWrapped(user, sharesBurned, governanceTokensMinted, usdValue)`

---

### unwrapShares()

Unwrap governance tokens back into vault shares.

```solidity
function unwrapShares(uint256 governanceTokens) external returns (uint256 shares);
```

#### Parameters

| Name               | Type      | Description                           |
| ------------------ | --------- | ------------------------------------- |
| `governanceTokens` | `uint256` | Number of governance tokens to unwrap |

#### Returns

| Name     | Type      | Description                   |
| -------- | --------- | ----------------------------- |
| `shares` | `uint256` | Number of vault shares minted |

#### Requirements

- MUST revert if `governanceTokens` exceeds caller's balance
- MUST revert if governance token is not configured
- MUST burn governance tokens from caller
- MUST mint vault shares to caller
- MUST emit `SharesUnwrapped` event
- MUST maintain 1:1 USD value equivalence

#### Unwrapping Formula

```solidity
// Reverse of wrapping formula
shares = (governanceTokensValueUSD * 1e18) / sharePrice
```

#### Example Usage

```solidity
IERC_MAS vault = IERC_MAS(vaultAddress);
address govToken = vault.governanceToken();

// Approve vault to burn governance tokens
IERC20(govToken).approve(vaultAddress, govTokenAmount);

// Unwrap governance tokens back to shares
uint256 shares = vault.unwrapShares(govTokenAmount);
```

#### Events Emitted

- `SharesUnwrapped(user, governanceTokensBurned, sharesMinted, usdValue)`

---

## View Functions

### totalShares()

Get the total number of shares in the vault.

```solidity
function totalShares() external view returns (uint256);
```

#### Returns

| Name      | Type      | Description                  |
| --------- | --------- | ---------------------------- |
| (unnamed) | `uint256` | Total supply of vault shares |

#### Example Usage

```solidity
uint256 total = vault.totalShares();
```

---

### sharesOf()

Get the number of shares owned by an address.

```solidity
function sharesOf(address user) external view returns (uint256);
```

#### Parameters

| Name   | Type      | Description      |
| ------ | --------- | ---------------- |
| `user` | `address` | Address to query |

#### Returns

| Name      | Type      | Description                    |
| --------- | --------- | ------------------------------ |
| (unnamed) | `uint256` | Number of shares owned by user |

#### Example Usage

```solidity
uint256 userShares = vault.sharesOf(msg.sender);
```

---

### totalValue()

Get the total USD value of all assets in the vault.

```solidity
function totalValue() external view returns (uint256);
```

#### Returns

| Name      | Type      | Description                            |
| --------- | --------- | -------------------------------------- |
| (unnamed) | `uint256` | Total vault value in USD (18 decimals) |

#### Requirements

- MUST use oracle prices for valuation
- MUST return value in 18 decimals
- MUST include all assets in the vault

#### Example Usage

```solidity
uint256 vaultValue = vault.totalValue(); // e.g., 100000e18 = $100,000
```

---

### valueOfShares()

Get the USD value of a user's shares.

```solidity
function valueOfShares(address user) external view returns (uint256);
```

#### Parameters

| Name   | Type      | Description      |
| ------ | --------- | ---------------- |
| `user` | `address` | Address to query |

#### Returns

| Name      | Type      | Description                              |
| --------- | --------- | ---------------------------------------- |
| (unnamed) | `uint256` | USD value of user's shares (18 decimals) |

#### Calculation Formula

```solidity
userValue = (userShares * totalValue) / totalShares
```

#### Example Usage

```solidity
uint256 myValue = vault.valueOfShares(msg.sender); // e.g., 5000e18 = $5,000
```

---

### getAssets()

Get list of all assets held by the vault.

```solidity
function getAssets() external view returns (address[] memory);
```

#### Returns

| Name      | Type        | Description                     |
| --------- | ----------- | ------------------------------- |
| (unnamed) | `address[]` | Array of ERC-20 token addresses |

#### Example Usage

```solidity
address[] memory assets = vault.getAssets();
for (uint256 i = 0; i < assets.length; i++) {
    // Process each asset...
}
```

---

### getAssetBalance()

Get the balance of a specific asset in the vault.

```solidity
function getAssetBalance(address asset) external view returns (uint256);
```

#### Parameters

| Name    | Type      | Description          |
| ------- | --------- | -------------------- |
| `asset` | `address` | ERC-20 token address |

#### Returns

| Name      | Type      | Description          |
| --------- | --------- | -------------------- |
| (unnamed) | `uint256` | Balance of the asset |

#### Example Usage

```solidity
uint256 wethBalance = vault.getAssetBalance(address(weth));
```

---

### governanceToken()

Get the governance token address.

```solidity
function governanceToken() external view returns (address);
```

#### Returns

| Name      | Type      | Description                                             |
| --------- | --------- | ------------------------------------------------------- |
| (unnamed) | `address` | Address of the governance token (address(0) if not set) |

#### Example Usage

```solidity
address govToken = vault.governanceToken();
if (govToken != address(0)) {
    // Governance token is configured
}
```

---

### sharesTransferable()

Check if shares are transferable.

```solidity
function sharesTransferable() external view returns (bool);
```

#### Returns

| Name      | Type   | Description                                        |
| --------- | ------ | -------------------------------------------------- |
| (unnamed) | `bool` | True if shares can be transferred, false otherwise |

#### Requirements

- MUST return `false` for standard MAS vaults (non-transferable shares)
- MAY return `true` for custom implementations

#### Example Usage

```solidity
bool canTransfer = vault.sharesTransferable(); // false for standard MAS vaults
```

---

## Events

### Deposited

Emitted when assets are deposited into the vault.

```solidity
event Deposited(
    address indexed user,
    address[] assets,
    uint256[] amounts,
    uint256 sharesMinted,
    uint256 totalValue
);
```

#### Parameters

| Name           | Type        | Indexed | Description                                       |
| -------------- | ----------- | ------- | ------------------------------------------------- |
| `user`         | `address`   | Yes     | The address depositing assets                     |
| `assets`       | `address[]` | No      | Array of token addresses deposited                |
| `amounts`      | `uint256[]` | No      | Array of amounts deposited                        |
| `sharesMinted` | `uint256`   | No      | Number of vault shares minted                     |
| `totalValue`   | `uint256`   | No      | Total USD value of deposited assets (18 decimals) |

---

### Withdrawn

Emitted when assets are withdrawn from the vault.

```solidity
event Withdrawn(
    address indexed user,
    address[] assets,
    uint256[] amounts,
    uint256 sharesBurned,
    uint256 totalValue
);
```

#### Parameters

| Name           | Type        | Indexed | Description                                       |
| -------------- | ----------- | ------- | ------------------------------------------------- |
| `user`         | `address`   | Yes     | The address withdrawing assets                    |
| `assets`       | `address[]` | No      | Array of token addresses withdrawn                |
| `amounts`      | `uint256[]` | No      | Array of amounts withdrawn                        |
| `sharesBurned` | `uint256`   | No      | Number of vault shares burned                     |
| `totalValue`   | `uint256`   | No      | Total USD value of withdrawn assets (18 decimals) |

---

### SharesWrapped

Emitted when shares are wrapped into governance tokens.

```solidity
event SharesWrapped(
    address indexed user,
    uint256 sharesBurned,
    uint256 governanceTokensMinted,
    uint256 usdValue
);
```

#### Parameters

| Name                     | Type      | Indexed | Description                               |
| ------------------------ | --------- | ------- | ----------------------------------------- |
| `user`                   | `address` | Yes     | The address wrapping shares               |
| `sharesBurned`           | `uint256` | No      | Number of vault shares burned             |
| `governanceTokensMinted` | `uint256` | No      | Number of governance tokens minted        |
| `usdValue`               | `uint256` | No      | USD value of wrapped shares (18 decimals) |

---

### SharesUnwrapped

Emitted when governance tokens are unwrapped back to shares.

```solidity
event SharesUnwrapped(
    address indexed user,
    uint256 governanceTokensBurned,
    uint256 sharesMinted,
    uint256 usdValue
);
```

#### Parameters

| Name                     | Type      | Indexed | Description                                 |
| ------------------------ | --------- | ------- | ------------------------------------------- |
| `user`                   | `address` | Yes     | The address unwrapping governance tokens    |
| `governanceTokensBurned` | `uint256` | No      | Number of governance tokens burned          |
| `sharesMinted`           | `uint256` | No      | Number of vault shares minted               |
| `usdValue`               | `uint256` | No      | USD value of unwrapped tokens (18 decimals) |

---

## Error Codes

### Common Errors

Implementations SHOULD use custom errors for gas efficiency and clarity.

#### ZeroAddress

```solidity
error ZeroAddress();
```

**Cause:** An address parameter is `address(0)` when it shouldn't be.

---

#### ZeroAmount

```solidity
error ZeroAmount();
```

**Cause:** An amount parameter is zero when it shouldn't be.

---

#### ArrayLengthMismatch

```solidity
error ArrayLengthMismatch();
```

**Cause:** Array parameters have mismatched lengths (e.g., `assets.length != amounts.length`).

---

#### InsufficientShares

```solidity
error InsufficientShares();
```

**Cause:** Attempting to withdraw or wrap more shares than the user owns.

---

#### InvalidAsset

```solidity
error InvalidAsset();
```

**Cause:** Attempting to deposit an asset that is not supported by the vault.

---

#### GovernanceTokenNotSet

```solidity
error GovernanceTokenNotSet();
```

**Cause:** Attempting to wrap/unwrap shares when governance token is not configured.

---

#### StalePrice

```solidity
error StalePrice();
```

**Cause:** Oracle price data is too old (exceeds staleness threshold).

---

#### Reentrancy

```solidity
error Reentrancy();
```

**Cause:** Reentrancy attack detected.

---

## Additional Resources

- **MAS Specification (Pre-EIP)**: `EIPS/EIP-MAS.md`
- **Draft with Governance Extension**: `EIPS/eip-draft-mas.md`
- **Integration Guide**: `EIPS/erc-mas-integration-guide.md`
- **Security Guide**: `EIPS/erc-mas-security.md`
- **Migration from ERC-4626**: `EIPS/erc-mas-migration-from-erc4626.md`
- **Gas Optimization**: `EIPS/erc-mas-gas-optimization.md`
- **Compliance Mapping**: `EIPS/erc-mas-compliance.md`

---

**License:** CC0-1.0 (Public Domain)
**Author:** Bro (@Sun-of-Siberia)
**Last Updated:** 2025-11-20
