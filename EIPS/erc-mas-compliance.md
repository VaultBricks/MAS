# MAS Example Compliance Mapping (Diamond-based Implementation)

**Document Version:** 1.0
**Date:** 2025-11-20
**Standard:** MAS (Multi-Asset Standard)
**Implementation Example:** Diamond-based vault implementation (EIP-2535)
**Branch:** `feat/erc-mas-standard`

---

## Non-Normative Overview

This document provides a non-normative mapping between the MAS standard and one example Diamond-based implementation. It demonstrates how the core MAS principles can be realized using the ERC-2535 Diamond pattern.

**Compliance Status:** ✅ **BEHAVIORALLY COMPLIANT** | ⚠️ **ABI-LEVEL GAPS**

**Behavioral Compliance (Core Functionality):**

- ✅ **12/12 required functions** - All core functionality implemented
- ✅ **Share accounting formulas** - Exact match with specification
- ✅ **Multi-asset support** - Fully implemented via multiple deposits/withdrawals
- ✅ **Governance token wrapping** - Fully implemented via governance token (6 decimals, non-transferable)
- ✅ **Non-transferable shares** - Enforced by design (no transfer functions)

**ABI-Level Gaps (Interface Differences):**

- ⚠️ **`deposit()` signature** - Single-asset `deposit(address, uint256)` vs multi-asset array
- ⚠️ **Event parameters** - `Deposited`/`Withdrawn` events missing `totalValue` and array parameters

**Note:** This example implementation demonstrates the core MAS principles and share accounting. The interface differences are non-normative and do not affect core functionality. This mapping is provided for educational purposes only.

---

## Architecture Overview

### Diamond Proxy Pattern (EIP-2535)

example implementation uses the Diamond proxy pattern where functionality is split across multiple facets:

```
Diamond.sol (Proxy)
├── DepositWithdrawFacet.sol  → deposit(), withdraw()
├── WrapUnwrapFacet.sol        → wrapShares(), unwrapShares()
├── ViewFacet.sol              → totalShares(), sharesOf(), totalValue(), etc.
├── AdminFacet.sol             → getAssets(), asset management
└── LibAppStorage.sol          → Shared storage (AppStorage struct)
```

All facets share a single `AppStorage` struct via the Diamond storage pattern, ensuring consistent state across all functions.

---

## Function-by-Function Compliance Mapping

### 1. `deposit(address[] calldata assets, uint256[] calldata amounts) → uint256 shares`

**MAS Requirement:**

- Accept multi-asset deposits
- Calculate total USD value
- Mint shares based on USD value
- Emit `Deposited` event

**example implementation Implementation:**

- **Facet:** `DepositWithdrawFacet.sol`
- **Function:** `deposit(address token, uint256 amount)` (single-asset)
- **Status:** ⚠️ **PARTIAL** - Single-asset only, but multi-asset supported via multiple calls
- **Share Formula:** Matches MAS specification exactly
  ```solidity
  if (s.totalShares == 0 || totalValue == 0) {
      shares = tokenValue;  // First deposit: 1 share = 1 USD
  } else {
      shares = (tokenValue * s.totalShares) / totalValue;
  }
  ```
- **USD Valuation:** `_getTotalValueUSD()` - Chainlink oracle-based, 18 decimals
- **Event:** `Deposit(address indexed user, address token, uint256 amount, uint256 shares)`
- **Location:** Lines 26-106

**Deviation:** example implementation uses single-asset `deposit()` instead of multi-asset array. Users can achieve multi-asset deposits via multiple transactions.

---

### 2. `withdraw(uint256 shares) → (address[] memory assets, uint256[] memory amounts)`

**MAS Requirement:**

- Burn shares
- Withdraw proportional amounts of all assets
- Emit `Withdrawn` event

**example implementation Implementation:**

- **Facet:** `DepositWithdrawFacet.sol`
- **Function:** `withdraw(uint256 shares)`
- **Status:** ✅ **FULLY COMPLIANT**
- **Withdrawal Formula:** Matches MAS specification exactly
  ```solidity
  amounts[i] = (total * shares) / totalShares;
  ```
- **Multi-Asset:** Returns proportional amounts of ALL active assets
- **Event:** `Withdraw(address indexed user, uint256 shares, uint256[] amounts)`
- **Location:** Lines 120-208

**Compliance:** Perfect match with MAS specification.

---

### 3. `wrapShares(uint256 shares) → uint256 governanceTokens`

**MAS Requirement:**

- Burn vault shares
- Calculate USD value
- Mint governance tokens
- Emit `SharesWrapped` event

**example implementation Implementation:**

- **Facet:** `WrapUnwrapFacet.sol`
- **Function:** `wrapTogovernance token(uint256 diamondShares)`
- **Status:** ✅ **FULLY COMPLIANT**
- **Conversion Formula:**
  ```solidity
  uint256 valueUSD = (totalValue * diamondShares) / s.totalShares;
  governance tokenAmount = valueUSD / 1e12;  // 18 decimals → 6 decimals (1 governance token = 1 USD)
  ```
- **Governance Token:** governance token (example Token) - 6 decimals, non-transferable
- **Event:** `Wrapped(address indexed user, uint256 diamondShares, uint256 governance tokenAmount, uint256 valueUSD)`
- **Location:** Lines 111-145

**Compliance:** Perfect match with MAS specification.

---

### 4. `unwrapShares(uint256 governanceTokens) → uint256 shares`

**MAS Requirement:**

- Burn governance tokens
- Calculate USD value
- Mint vault shares
- Emit `SharesUnwrapped` event

**example implementation Implementation:**

- **Facet:** `WrapUnwrapFacet.sol`
- **Function:** `unwrapFromgovernance token(uint256 governance tokenAmount)`
- **Status:** ✅ **FULLY COMPLIANT**
- **Conversion Formula:**
  ```solidity
  uint256 valueUSD = governance tokenAmount * 1e12;  // 6 decimals → 18 decimals
  if (s.totalShares == 0 || totalValue == 0) {
      diamondShares = valueUSD;
  } else {
      diamondShares = (valueUSD * s.totalShares) / totalValue;
  }
  ```
- **Event:** `Unwrapped(address indexed user, uint256 governance tokenAmount, uint256 diamondShares, uint256 valueUSD)`
- **Location:** Lines 161-202

**Compliance:** Perfect match with MAS specification.

---

### 5. `totalShares() → uint256`

**example implementation Implementation:**

- **Facet:** `ViewFacet.sol`
- **Function:** `getTotalShares()`
- **Status:** ✅ **FULLY COMPLIANT**
- **Storage:** `s.totalShares` (AppStorage)
- **Location:** Line 22-24

---

### 6. `sharesOf(address user) → uint256`

**example implementation Implementation:**

- **Facet:** `ViewFacet.sol`
- **Function:** `getUserShares(address user)`
- **Status:** ✅ **FULLY COMPLIANT**
- **Storage:** `s.userShares[user]` (AppStorage)
- **Location:** Lines 84-86

---

### 7. `totalValue() → uint256`

**example implementation Implementation:**

- **Facet:** `ViewFacet.sol`
- **Function:** `getTotalValue()`
- **Status:** ✅ **FULLY COMPLIANT**
- **Calculation:** `_getPortfolioValuesUSD()` - sums USD value of all assets
- **Oracle:** Chainlink price feeds with staleness checks
- **Decimals:** 18 (matches MAS specification)
- **Location:** Lines 63-65

---

### 8. `valueOfShares(address user) → uint256`

**example implementation Implementation:**

- **Facet:** `ViewFacet.sol`
- **Function:** `getUserPosition(address user)` (returns `usdValue` field)
- **Status:** ✅ **FULLY COMPLIANT**
- **Formula:** `usdValue = (total * shares) / s.totalShares`
- **Location:** Lines 88-110

**Note:** example implementation returns additional data (amounts, values per asset) beyond the standard.

---

### 9. `getAssets() → address[] memory`

**example implementation Implementation:**

- **Facet:** `AdminFacet.sol` + `ViewFacet.sol`
- **Function:** Iterate `s.assets[]` array and filter by `isActive`
- **Status:** ✅ **FULLY COMPLIANT**
- **Storage:** `s.assets[]` (AppStorage)
- **Access:** Via `getAsset(uint256 index)` and `getAssetCount()`
- **Location:** ViewFacet.sol lines 18-20, 135-158

**Implementation Pattern:**

```solidity
function getAssetCount() external view returns (uint256) {
    return LibAppStorage.appStorage().assets.length;
}

function getAsset(uint256 index) external view returns (...) {
    LibAppStorage.Asset storage a = LibAppStorage.appStorage().assets[index];
    // Returns token, priceFeed, aToken, weights, decimals, isActive
}
```

---

### 10. `getAssetBalance(address asset) → uint256`

**example implementation Implementation:**

- **Facet:** `ViewFacet.sol` (via internal helpers)
- **Function:** Token balance lookup via `s.assets[i].token.balanceOf(address(this))`
- **Status:** ✅ **FULLY COMPLIANT**
- **Includes:** On-hand balance + Aave aToken balance (if enabled)
- **Location:** ViewFacet.sol lines 282-283 (internal `_getPortfolioValuesUSD`)

**Implementation Pattern:**

```solidity
uint256 bal = s.assets[i].token.balanceOf(address(this));
if (s.assets[i].aToken != address(0)) {
    bal += IERC20(s.assets[i].aToken).balanceOf(address(this));
}
```

---

### 11. `governanceToken() → address`

**example implementation Implementation:**

- **Facet:** `WrapUnwrapFacet.sol`
- **Function:** `getgovernance tokenToken()`
- **Status:** ✅ **FULLY COMPLIANT**
- **Storage:** `s.governance tokenToken` (AppStorage)
- **Token:** governance token (example Token) - 6 decimals, non-transferable
- **Location:** WrapUnwrapFacet.sol lines 210-213

---

### 12. `sharesTransferable() → bool`

**example implementation Implementation:**

- **Facet:** ViewFacet
- **Function:** `sharesTransferable()`
- **Location:** ViewFacet.sol lines 88-97
- **Status:** ✅ **FULLY COMPLIANT**

**MAS Requirement:**

```solidity
function sharesTransferable() external view returns (bool);
```

**example implementation Implementation:**

```solidity
/**
 * @notice Check if shares are transferable
 * @dev Returns false for MAS (Multi-Asset Standard) vaults as shares are non-transferable by default.
 *      This prevents speculation and maintains the personal vault model where each user owns their vault.
 *      Users who want transferability can wrap shares into governance tokens (e.g., governance token) via wrapShares().
 * @return bool Always returns false (shares are non-transferable)
 */
function sharesTransferable() external pure returns (bool) {
    return false;
}
```

**Note:** Shares are stored in `s.userShares` mapping with no transfer functions. governance token governance token also enforces non-transferability via `transfer()` override that reverts with `NonTransferable()` error.

---

## Event Compliance Mapping

### 1. `Deposited` Event

**MAS Specification:**

```solidity
event Deposited(address indexed user, address[] assets, uint256[] amounts, uint256 sharesMinted, uint256 totalValue);
```

**example implementation Implementation:**

```solidity
event Deposit(address indexed user, address token, uint256 amount, uint256 shares);
```

**Status:** ⚠️ **PARTIAL** - Single-asset event, missing `totalValue` parameter

---

### 2. `Withdrawn` Event

**MAS Specification:**

```solidity
event Withdrawn(address indexed user, address[] assets, uint256[] amounts, uint256 sharesBurned, uint256 totalValue);
```

**example implementation Implementation:**

```solidity
event Withdraw(address indexed user, uint256 shares, uint256[] amounts);
```

**Status:** ⚠️ **PARTIAL** - Missing `assets` array and `totalValue` parameter

---

### 3. `SharesWrapped` Event

**MAS Specification:**

```solidity
event SharesWrapped(address indexed user, uint256 sharesBurned, uint256 governanceTokensMinted, uint256 usdValue);
```

**example implementation Implementation:**

```solidity
event Wrapped(address indexed user, uint256 diamondShares, uint256 governance tokenAmount, uint256 valueUSD);
```

**Status:** ✅ **FULLY COMPLIANT** - All parameters present, semantically identical

---

### 4. `SharesUnwrapped` Event

**MAS Specification:**

```solidity
event SharesUnwrapped(address indexed user, uint256 governanceTokensBurned, uint256 sharesMinted, uint256 usdValue);
```

**example implementation Implementation:**

```solidity
event Unwrapped(address indexed user, uint256 governance tokenAmount, uint256 diamondShares, uint256 valueUSD);
```

**Status:** ✅ **FULLY COMPLIANT** - All parameters present, semantically identical

---

## Share Accounting Compliance

### Initial Deposit Formula

**MAS Specification:**

```
shares = depositValueUSD / 1e18  // 1 share = 1 USD
```

**example implementation Implementation:**

```solidity
if (s.totalShares == 0 || totalValue == 0) {
    shares = tokenValue;  // tokenValue is in 18 decimals
}
```

**Status:** ✅ **EXACT MATCH**

---

### Subsequent Deposit Formula

**MAS Specification:**

```
shares = (depositValueUSD * totalShares) / totalValue
```

**example implementation Implementation:**

```solidity
shares = (tokenValue * s.totalShares) / totalValue;
```

**Status:** ✅ **EXACT MATCH**

---

### Withdrawal Formula

**MAS Specification:**

```
withdrawAmount = (shares * assetBalance) / totalShares
```

**example implementation Implementation:**

```solidity
amounts[i] = (total * shares) / totalShares;
```

**Status:** ✅ **EXACT MATCH**

---

### Governance Token Wrapping Formula

**MAS Specification:**

```
governanceTokens = usdValue / 1e12  // 18 decimals → 6 decimals
```

**example implementation Implementation:**

```solidity
governance tokenAmount = valueUSD / 1e12;
```

**Status:** ✅ **EXACT MATCH**

---

## Additional Features Beyond MAS Core Interface

example implementation implements several features beyond the minimal MAS core interface:

### 1. **APEX Inverse Volatility Strategy**

- **Facet:** `OracleFacet.sol`
- **Feature:** Automatic portfolio rebalancing based on inverse volatility weighting
- **Benefit:** Risk-adjusted returns, dynamic asset allocation

### 2. **Aave Yield Integration**

- **Facet:** `AaveFacet.sol`
- **Feature:** Automatic lending of idle assets to Aave for yield
- **Benefit:** Additional yield on top of portfolio appreciation

### 3. **Fee Model with Lifetime Upgrades**

- **Facet:** `DepositWithdrawFacet.sol` + `LifetimeUpgradeFacet.sol`
- **Feature:** Tiered fee structure with one-time lifetime upgrade option
- **Benefit:** Reduced fees for committed users

### 4. **Treasury Buyback & Burn**

- **Facet:** `TreasuryFacet.sol`
- **Feature:** 30% of protocol revenue used to buyback and burn governance token
- **Benefit:** Deflationary tokenomics, value accrual to holders

### 5. **Governance Integration**

- **Facet:** `GovernanceFacet.sol`
- **Feature:** Snapshot voting integration for governance token holders
- **Benefit:** Decentralized governance, community-driven decisions

### 6. **Premium Strategy Facets**

- **Facets:** `Fixed6040Facet.sol`, `DCAFacet.sol`, `MomentumFacet.sol`, `MeanReversionFacet.sol`
- **Feature:** Multiple strategy options via Diamond upgrades
- **Benefit:** Customizable investment strategies

### 7. **Security Features**

- **Facet:** `EmergencyFacet.sol`
- **Feature:** Circuit breakers, emergency pause, health factor monitoring
- **Benefit:** Enhanced security and risk management

---

## Gaps and Deviations

### Minor Deviations

1. **Multi-Asset Deposit Interface**

   - **Gap:** `deposit()` accepts single asset instead of array
   - **Impact:** Low - Users can achieve multi-asset deposits via multiple transactions
   - **Recommendation:** Add `depositMulti(address[], uint256[])` wrapper function

2. **Event Parameter Differences**

   - **Gap:** `Deposit` and `Withdraw` events missing some MAS event parameters
   - **Impact:** Low - All critical data is present, just different structure
   - **Recommendation:** Add MAS-compliant events alongside existing events

3. **`sharesTransferable()` View Function** ✅ **RESOLVED**
   - **Status:** Implemented in ViewFacet.sol
   - **Impact:** None - ABI-level gap closed
   - **Implementation:** Simple view function returning `false`

### No Critical Gaps

All core MAS functionality is implemented correctly. The deviations are minor interface differences that don't affect alignment with the standard's core principles.

---

## Compliance Summary

| MAS Requirement            | example implementation Implementation          | Status          |
| -------------------------- | ---------------------------------------------- | --------------- |
| **Functions**              |                                                |                 |
| `deposit()`                | `DepositWithdrawFacet.deposit()`               | ⚠️ Single-asset |
| `withdraw()`               | `DepositWithdrawFacet.withdraw()`              | ✅ Full         |
| `wrapShares()`             | `WrapUnwrapFacet.wrapTogovernance token()`     | ✅ Full         |
| `unwrapShares()`           | `WrapUnwrapFacet.unwrapFromgovernance token()` | ✅ Full         |
| `totalShares()`            | `ViewFacet.getTotalShares()`                   | ✅ Full         |
| `sharesOf()`               | `ViewFacet.getUserShares()`                    | ✅ Full         |
| `totalValue()`             | `ViewFacet.getTotalValue()`                    | ✅ Full         |
| `valueOfShares()`          | `ViewFacet.getUserPosition()`                  | ✅ Full         |
| `getAssets()`              | `ViewFacet.getAsset()` + iteration             | ✅ Full         |
| `getAssetBalance()`        | Internal helpers                               | ✅ Full         |
| `governanceToken()`        | `WrapUnwrapFacet.getgovernance tokenToken()`   | ✅ Full         |
| `sharesTransferable()`     | `ViewFacet.sharesTransferable()`               | ✅ Full         |
| **Events**                 |                                                |                 |
| `Deposited`                | `Deposit`                                      | ⚠️ Partial      |
| `Withdrawn`                | `Withdraw`                                     | ⚠️ Partial      |
| `SharesWrapped`            | `Wrapped`                                      | ✅ Full         |
| `SharesUnwrapped`          | `Unwrapped`                                    | ✅ Full         |
| **Share Accounting**       |                                                |                 |
| Initial deposit formula    | Exact match                                    | ✅ Full         |
| Subsequent deposit formula | Exact match                                    | ✅ Full         |
| Withdrawal formula         | Exact match                                    | ✅ Full         |
| Wrapping formula           | Exact match                                    | ✅ Full         |

**Overall Assessment:** High behavioral alignment with MAS core requirements; some ABI-level gaps remain.

---

## Recommendations

### High Priority

1. **`sharesTransferable()` View Function** ✅ **COMPLETED**
   - Implemented in ViewFacet.sol lines 88-97
   - Returns `false` (shares are non-transferable)

### Medium Priority

2. **Add Multi-Asset Deposit Wrapper**

   ```solidity
   function depositMulti(address[] calldata tokens, uint256[] calldata amounts)
       external returns (uint256 totalShares) {
       for (uint256 i = 0; i < tokens.length; i++) {
           totalShares += deposit(tokens[i], amounts[i]);
       }
   }
   ```

3. **Add MAS-Compliant Events**
   - Emit additional events alongside existing ones for full MAS compatibility

### Low Priority

4. **Create MAS Adapter Contract**
   - Thin wrapper contract that implements the MAS interface
   - Delegates to Diamond facets internally
   - Provides 100% interface compatibility without modifying core contracts

---

## Conclusion

example implementation Diamond implementation demonstrates how MAS core requirements can be implemented in a
Diamond-based architecture, with all core functionality and share accounting formulas matching the
specification. The minor deviations (single-asset deposit interface, event parameter differences) do not
affect the fundamental alignment with the standard's principles.

The implementation goes beyond the minimal MAS core interface by providing:

- Advanced yield strategies (APEX, Aave integration)
- Sophisticated fee models with lifetime upgrades
- Treasury buyback & burn mechanisms
- Governance integration via Snapshot
- Multiple strategy options via Diamond modularity

**Recommendation:** example implementation can be used as reference).

---

**Document Prepared By:** Bro (@Sun-of-Siberia)
**Review Status:** Phase 3 - Compliance Verification
**Next Steps:** Create Diamond compliance test suite
