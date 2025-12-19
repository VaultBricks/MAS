# ERC-MAS Gas Optimization Guide

**Version:** 1.0  
**Last Updated:** 2025-11-20  
**Author:** Bro (@Sun-of-Siberia)  
**License:** CC0-1.0 (Public Domain)

---

## Table of Contents

1. [Overview](#overview)
2. [Gas Cost Analysis](#gas-cost-analysis)
3. [Optimization Techniques](#optimization-techniques)
4. [Comparison with ERC-4626](#comparison-with-erc-4626)
5. [Best Practices](#best-practices)

---

## Overview

This document provides gas optimization strategies for **ERC-MAS** implementations. Personal vaults benefit from gas efficiency since users pay for all operations.

### Key Principles

1. **Minimize storage writes** (most expensive operation)
2. **Batch operations** when possible
3. **Use memory over storage** for temporary data
4. **Optimize loops** and array operations
5. **Pack storage variables** efficiently

---

## Gas Cost Analysis

### Typical Gas Costs (Ethereum Mainnet)

| Operation          | Gas Cost       | Notes                     |
| ------------------ | -------------- | ------------------------- |
| SSTORE (new value) | ~20,000        | Writing to storage        |
| SSTORE (update)    | ~5,000         | Updating existing storage |
| SLOAD              | ~2,100         | Reading from storage      |
| Memory expansion   | ~3 per word    | Temporary data            |
| External call      | ~2,600 base    | Plus called function cost |
| Event emission     | ~375 + data    | Per event                 |
| SafeERC20 transfer | ~50,000-65,000 | Includes external call    |

### ERC-MAS Function Gas Estimates

| Function                    | Estimated Gas    | Breakdown                                      |
| --------------------------- | ---------------- | ---------------------------------------------- |
| `deposit()` (single asset)  | ~120,000-150,000 | Token transfer + storage updates + oracle call |
| `deposit()` (multi-asset)   | ~200,000-300,000 | Multiple transfers + oracle calls              |
| `withdraw()` (single asset) | ~100,000-130,000 | Token transfer + storage updates               |
| `withdraw()` (multi-asset)  | ~180,000-280,000 | Multiple transfers                             |
| `wrapShares()`              | ~80,000-100,000  | Token mint + storage updates                   |
| `unwrapShares()`            | ~80,000-100,000  | Token burn + storage updates                   |
| `totalValue()`              | ~30,000-60,000   | Oracle calls (view function)                   |
| `sharesOf()`                | ~2,100           | Single SLOAD                                   |

---

## Optimization Techniques

### 1. Storage Packing

**Before (Inefficient):**

```solidity
// ❌ Each variable uses a full 32-byte slot
contract MyMASVault {
    uint256 public totalShares;        // Slot 0
    uint128 public lastUpdateTime;     // Slot 1 (wastes 16 bytes)
    uint128 public depositCount;       // Slot 2 (wastes 16 bytes)
    address public governanceToken;    // Slot 3 (wastes 12 bytes)
    bool public isPaused;              // Slot 4 (wastes 31 bytes)
}
```

**After (Optimized):**

```solidity
// ✅ Pack variables into fewer slots
contract MyMASVault {
    uint256 public totalShares;        // Slot 0

    // Slot 1: Pack address (20 bytes) + uint128 (16 bytes) = 36 bytes (uses 2 slots)
    address public governanceToken;    // Slot 1 (20 bytes)
    uint128 public lastUpdateTime;     // Slot 1 (16 bytes)

    // Slot 2: Pack uint128 + bool
    uint128 public depositCount;       // Slot 2 (16 bytes)
    bool public isPaused;              // Slot 2 (1 byte)
}
// Saves 2 storage slots = ~40,000 gas on deployment
```

### 2. Caching Storage Variables

**Before (Inefficient):**

```solidity
// ❌ Multiple SLOADs
function withdraw(uint256 shares) external {
    require(shares <= userShares[msg.sender], "Insufficient shares");

    uint256 amount = (shares * totalShares) / totalValue(); // SLOAD totalShares
    userShares[msg.sender] -= shares; // SLOAD + SSTORE
    totalShares -= shares; // SLOAD + SSTORE
}
```

**After (Optimized):**

```solidity
// ✅ Cache storage variables in memory
function withdraw(uint256 shares) external {
    uint256 _userShares = userShares[msg.sender]; // Single SLOAD
    require(shares <= _userShares, "Insufficient shares");

    uint256 _totalShares = totalShares; // Single SLOAD
    uint256 amount = (shares * _totalShares) / totalValue();

    userShares[msg.sender] = _userShares - shares; // Single SSTORE
    totalShares = _totalShares - shares; // Single SSTORE
}
// Saves ~4,200 gas (2 SLOADs)
```

### 3. Batch Operations

**Before (Inefficient):**

```solidity
// ❌ Multiple separate deposits
for (uint256 i = 0; i < 5; i++) {
    vault.deposit([assets[i]], [amounts[i]]);
}
// Cost: ~120,000 * 5 = 600,000 gas
```

**After (Optimized):**

```solidity
// ✅ Single batched deposit
vault.deposit(assets, amounts);
// Cost: ~200,000 gas
// Saves: ~400,000 gas (67% reduction)
```

### 4. Unchecked Arithmetic

**Before (Inefficient):**

```solidity
// ❌ Overflow checks on every operation
function calculateFee(uint256 amount) internal pure returns (uint256) {
    return (amount * 100) / 10000; // 1% fee
}
```

**After (Optimized):**

```solidity
// ✅ Skip overflow checks when safe
function calculateFee(uint256 amount) internal pure returns (uint256) {
    unchecked {
        // Safe: amount * 100 won't overflow for reasonable amounts
        return (amount * 100) / 10000;
    }
}
// Saves ~20-40 gas per operation
```

### 5. Short-Circuit Evaluation

**Before (Inefficient):**

```solidity
// ❌ Always evaluates both conditions
function isValidDeposit(address asset, uint256 amount) internal view returns (bool) {
    return isAssetSupported(asset) && amount > minDepositAmount;
}
```

**After (Optimized):**

```solidity
// ✅ Short-circuit: cheap check first
function isValidDeposit(address asset, uint256 amount) internal view returns (bool) {
    // Check amount first (cheaper than external call)
    return amount > minDepositAmount && isAssetSupported(asset);
}
// Saves gas when amount check fails
```

### 6. Calldata vs Memory

**Before (Inefficient):**

```solidity
// ❌ Copies calldata to memory
function deposit(address[] memory assets, uint256[] memory amounts)
    external
    returns (uint256)
{
    // ...
}
```

**After (Optimized):**

```solidity
// ✅ Use calldata directly (no copy)
function deposit(address[] calldata assets, uint256[] calldata amounts)
    external
    returns (uint256)
{
    // ...
}
// Saves ~3 gas per word + copy cost
```

### 7. Custom Errors

**Before (Inefficient):**

```solidity
// ❌ String error messages (expensive)
require(shares > 0, "Shares must be greater than zero");
require(assets.length == amounts.length, "Array length mismatch");
```

**After (Optimized):**

```solidity
// ✅ Custom errors (cheaper)
error ZeroShares();
error ArrayLengthMismatch();

if (shares == 0) revert ZeroShares();
if (assets.length != amounts.length) revert ArrayLengthMismatch();
// Saves ~50-100 gas per revert
```

### 8. Minimize Array Iterations

**Before (Inefficient):**

```solidity
// ❌ Multiple loops over same array
function processAssets(address[] calldata assets) external {
    // Loop 1: Validate
    for (uint256 i = 0; i < assets.length; i++) {
        require(isAssetSupported(assets[i]), "Invalid asset");
    }

    // Loop 2: Transfer
    for (uint256 i = 0; i < assets.length; i++) {
        IERC20(assets[i]).transferFrom(msg.sender, address(this), amounts[i]);
    }
}
```

**After (Optimized):**

```solidity
// ✅ Single loop
function processAssets(address[] calldata assets) external {
    for (uint256 i = 0; i < assets.length; i++) {
        require(isAssetSupported(assets[i]), "Invalid asset");
        IERC20(assets[i]).transferFrom(msg.sender, address(this), amounts[i]);
    }
}
// Saves loop overhead
```

---

## Comparison with ERC-4626

### Single-Asset Deposit

| Standard       | Gas Cost | Notes                              |
| -------------- | -------- | ---------------------------------- |
| ERC-4626       | ~100,000 | Single asset, simpler logic        |
| ERC-MAS       | ~120,000 | Multi-asset support, oracle calls  |
| **Difference** | **+20%** | Acceptable for added functionality |

### Multi-Asset Deposit

| Standard    | Gas Cost | Notes                            |
| ----------- | -------- | -------------------------------- |
| ERC-4626    | N/A      | Not supported                    |
| ERC-MAS    | ~200,000 | 2 assets in single transaction   |
| **Savings** | **~40%** | vs. 2 separate ERC-4626 deposits |

### Withdrawal

| Standard       | Gas Cost | Notes                              |
| -------------- | -------- | ---------------------------------- |
| ERC-4626       | ~80,000  | Single asset                       |
| ERC-MAS       | ~100,000 | Proportional multi-asset           |
| **Difference** | **+25%** | Acceptable for multi-asset support |

---

## Best Practices

### 1. Use Diamond Pattern Efficiently

```solidity
// ✅ Separate read-heavy and write-heavy facets
// ViewFacet: Read-only operations (cheaper)
// DepositWithdrawFacet: State-changing operations
```

### 2. Optimize Oracle Calls

```solidity
// ✅ Cache oracle prices within same transaction
mapping(address => uint256) private _priceCache;
uint256 private _priceCacheTimestamp;

function getAssetPrice(address asset) internal returns (uint256) {
    if (block.timestamp == _priceCacheTimestamp) {
        return _priceCache[asset]; // Use cached price
    }

    uint256 price = _fetchOraclePrice(asset);
    _priceCache[asset] = price;
    _priceCacheTimestamp = block.timestamp;
    return price;
}
```

### 3. Limit Array Sizes

```solidity
// ✅ Enforce maximum array length
uint256 public constant MAX_ASSETS = 10;

function deposit(address[] calldata assets, uint256[] calldata amounts)
    external
    returns (uint256)
{
    require(assets.length <= MAX_ASSETS, "Too many assets");
    // ...
}
```

### 4. Use Events Wisely

```solidity
// ✅ Emit events for off-chain indexing, not on-chain logic
emit Deposited(msg.sender, assets, amounts, shares, totalValue);
// Don't query events on-chain (very expensive)
```

### 5. Optimize Storage Layout

```solidity
// ✅ Use AppStorage pattern for Diamond
struct AppStorage {
    // Pack frequently accessed variables together
    uint128 totalShares;
    uint128 lastUpdateTime;

    // Mappings at the end
    mapping(address => uint256) userShares;
    mapping(address => AssetInfo) assets;
}
```

---

## Additional Resources

- **Solidity Gas Optimization**: https://github.com/iskdrews/awesome-solidity-gas-optimization
- **EVM Opcodes**: https://www.evm.codes/
- **Gas Reporter**: https://github.com/cgewecke/hardhat-gas-reporter

---

**License:** CC0-1.0 (Public Domain)  
**Author:** Bro (@Sun-of-Siberia)  
**Last Updated:** 2025-11-20
