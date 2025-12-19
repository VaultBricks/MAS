---
eip: <to be assigned>
title: Multi-Asset Standard (MAS) — Personal Multi-Asset Vaults
description: A standard interface for personal, self-custodial, multi-asset vaults with USD-based accounting
author: VaultBricks Team (@VaultBricks)
discussions-to: https://github.com/VaultBricks/MAS/discussions
status: Draft
type: Standards Track
category: ERC
created: 2025-12-15
requires: 20, 165, 2535
license: CC0-1.0
---

## Abstract

This EIP proposes the Multi-Asset Standard (MAS), a novel interface for personal, self-custodial vaults that natively support multiple ERC-20 assets with USD-based share valuation. Unlike ERC-4626, which is designed for pooled single-asset vaults, MAS enables individual users to deploy and control their own multi-asset vault contracts with unified accounting, atomic rebalancing, and modular strategy execution.

## Motivation

### Limitations of Current Standards

ERC-4626 has successfully standardized single-asset vault operations. However, modern DeFi users require:

1. **Multi-Asset Portfolios**: Holding diversified positions (WETH, wstETH, rETH, USDC) in a unified vault
2. **Self-Custody**: Personal smart contract vaults rather than shares in pooled funds
3. **Fair Valuation**: USD-based accounting for accurate multi-asset share pricing
4. **Atomic Operations**: Proportional withdrawals and atomic rebalancing without MEV risk
5. **Modular Strategies**: Hot-swappable strategy modules without migrating funds

### Current Workarounds and Their Problems

Users currently resort to:
- **External aggregators**: Added complexity, fees, and trust assumptions
- **Multiple transactions**: Gas inefficiency and MEV exposure
- **Fragmented liquidity**: Managing positions across multiple vaults
- **Shared custody**: Trust in pool operators for pooled vaults

MAS solves these issues with a ground-up redesign for personal multi-asset vault management.

## Specification

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "NOT RECOMMENDED", "MAY", and "OPTIONAL" in this document are to be interpreted as described in RFC 2119 and RFC 8174.

### Core Interface

```solidity
// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.0;

/**
 * @title IERC_MAS
 * @dev Multi-Asset Standard interface for personal vaults
 */
interface IERC_MAS {
    
    // ============ Deposit Operations ============
    
    /**
     * @notice Deposits multiple assets into the vault
     * @dev MUST emit Deposited event
     * @dev MUST revert if msg.sender is not the vault owner (for personal vaults)
     * @dev MUST validate oracle prices are fresh (< MAX_PRICE_AGE)
     * @dev MUST follow Checks-Effects-Interactions pattern
     * @param assets Array of ERC-20 token addresses to deposit
     * @param amounts Array of token amounts (must match assets length)
     * @return shares Amount of shares minted to depositor
     */
    function deposit(
        address[] calldata assets,
        uint256[] calldata amounts
    ) external returns (uint256 shares);
    
    /**
     * @notice Preview shares for a hypothetical deposit (view-only)
     * @dev SHOULD NOT revert under normal conditions
     * @param assets Array of ERC-20 token addresses
     * @param amounts Array of token amounts
     * @return shares Estimated shares that would be minted
     */
    function previewDeposit(
        address[] calldata assets,
        uint256[] calldata amounts
    ) external view returns (uint256 shares);
    
    // ============ Withdrawal Operations ============
    
    /**
     * @notice Withdraws assets from the vault by burning shares
     * @dev MUST emit Withdrawn event
     * @dev MUST return assets proportional to vault composition
     * @dev MUST revert if msg.sender has insufficient shares
     * @dev MUST follow Checks-Effects-Interactions pattern
     * @param shares Amount of shares to burn
     * @return assets Array of asset addresses withdrawn
     * @return amounts Array of asset amounts withdrawn
     */
    function withdraw(uint256 shares) external returns (
        address[] memory assets,
        uint256[] memory amounts
    );
    
    /**
     * @notice Preview assets for a hypothetical withdrawal (view-only)
     * @dev SHOULD NOT revert under normal conditions
     * @param shares Amount of shares to burn
     * @return assets Array of asset addresses
     * @return amounts Array of asset amounts
     */
    function previewWithdraw(uint256 shares) external view returns (
        address[] memory assets,
        uint256[] memory amounts
    );
    
    // ============ Share Accounting ============
    
    /**
     * @notice Total shares issued by the vault
     * @dev MUST return current total supply of non-transferable shares
     * @return Total shares in existence
     */
    function totalShares() external view returns (uint256);
    
    /**
     * @notice Shares owned by an account
     * @dev MUST return 0 for accounts with no shares
     * @param account Address to query
     * @return Share balance of the account
     */
    function sharesOf(address account) external view returns (uint256);
    
    // ============ Valuation ============
    
    /**
     * @notice Total vault value in USD (scaled by VALUATION_DECIMALS)
     * @dev MUST aggregate all asset values using oracle prices
     * @dev MUST validate oracle prices are fresh
     * @dev MUST revert if oracle data is stale or invalid
     * @return Total vault value in USD
     */
    function totalValueUSD() external view returns (uint256);
    
    /**
     * @notice Convert shares to USD value
     * @dev MUST use formula: (shares * totalValueUSD()) / totalShares()
     * @dev MUST return 0 if totalShares() == 0
     * @param shares Amount of shares to convert
     * @return usdValue USD value of the shares
     */
    function shareToUSD(uint256 shares) external view returns (uint256 usdValue);
    
    /**
     * @notice Convert USD value to shares
     * @dev MUST use formula: (usdValue * totalShares()) / totalValueUSD()
     * @dev MUST return 0 if totalValueUSD() == 0
     * @param usdValue USD value to convert
     * @return shares Equivalent shares for the USD value
     */
    function usdToShares(uint256 usdValue) external view returns (uint256 shares);
    
    // ============ Asset Management ============
    
    /**
     * @notice Get all assets held by the vault
     * @dev MUST return array of ERC-20 addresses with non-zero balances
     * @return Array of asset addresses
     */
    function getAssets() external view returns (address[] memory);
    
    /**
     * @notice Get balance of a specific asset
     * @dev MUST return 0 for assets not held by vault
     * @param asset ERC-20 token address
     * @return Balance of the asset in vault
     */
    function getAssetBalance(address asset) external view returns (uint256);
    
    /**
     * @notice Get asset allocation as percentage (basis points)
     * @dev MUST return value in basis points (10000 = 100%)
     * @dev MUST return 0 if asset not in vault
     * @param asset ERC-20 token address
     * @return Allocation percentage in basis points
     */
    function getAssetAllocation(address asset) external view returns (uint256);
    
    // ============ Governance Token Wrapping (OPTIONAL) ============
    
    /**
     * @notice Wrap non-transferable shares into transferable governance tokens
     * @dev OPTIONAL - MAY be implemented for DeFi composability
     * @dev MUST emit SharesWrapped event if implemented
     * @dev MUST burn shares and mint equivalent governance tokens
     * @param shares Amount of shares to wrap
     * @return governanceTokens Amount of governance tokens minted
     */
    function wrapShares(uint256 shares) external returns (uint256 governanceTokens);
    
    /**
     * @notice Unwrap governance tokens back into non-transferable shares
     * @dev OPTIONAL - MAY be implemented for DeFi composability
     * @dev MUST emit SharesUnwrapped event if implemented
     * @dev MUST burn governance tokens and mint equivalent shares
     * @param governanceTokens Amount of governance tokens to unwrap
     * @return shares Amount of shares minted
     */
    function unwrapTokens(uint256 governanceTokens) external returns (uint256 shares);
    
    // ============ Events ============
    
    /**
     * @notice Emitted when assets are deposited
     * @param user Address of depositor
     * @param assets Array of deposited asset addresses
     * @param amounts Array of deposited amounts
     * @param sharesMinted Amount of shares minted
     * @param totalValueUSD Total vault value in USD after deposit
     */
    event Deposited(
        address indexed user,
        address[] assets,
        uint256[] amounts,
        uint256 sharesMinted,
        uint256 totalValueUSD
    );
    
    /**
     * @notice Emitted when assets are withdrawn
     * @param user Address of withdrawer
     * @param assets Array of withdrawn asset addresses
     * @param amounts Array of withdrawn amounts
     * @param sharesBurned Amount of shares burned
     * @param totalValueUSD Total vault value in USD after withdrawal
     */
    event Withdrawn(
        address indexed user,
        address[] assets,
        uint256[] amounts,
        uint256 sharesBurned,
        uint256 totalValueUSD
    );
    
    /**
     * @notice Emitted when shares are wrapped into governance tokens
     * @param user Address of wrapper
     * @param sharesBurned Amount of shares burned
     * @param governanceTokensMinted Amount of governance tokens minted
     * @param usdValue USD value at time of wrapping
     */
    event SharesWrapped(
        address indexed user,
        uint256 sharesBurned,
        uint256 governanceTokensMinted,
        uint256 usdValue
    );
    
    /**
     * @notice Emitted when governance tokens are unwrapped into shares
     * @param user Address of unwrapper
     * @param governanceTokensBurned Amount of governance tokens burned
     * @param sharesMinted Amount of shares minted
     * @param usdValue USD value at time of unwrapping
     */
    event SharesUnwrapped(
        address indexed user,
        uint256 governanceTokensBurned,
        uint256 sharesMinted,
        uint256 usdValue
    );
}
```

### Constants

```solidity
/**
 * @notice Decimals for USD valuation (18 decimals = 1 USD)
 */
uint256 constant VALUATION_DECIMALS = 18;

/**
 * @notice Maximum price age for oracle data (e.g., 3600 seconds = 1 hour)
 */
uint256 constant MAX_PRICE_AGE = 3600;
```

### Share Accounting Rules

1. **Non-Transferable by Default**: Shares MUST be account-bound and non-transferable unless explicitly wrapped into governance tokens.

2. **USD-Based Valuation**: Share price MUST be calculated as:
   ```
   sharePrice = totalValueUSD() / totalShares()
   ```

3. **Proportional Withdrawals**: Withdrawals MUST return assets in proportion to vault composition at time of withdrawal.

4. **Fair Entry/Exit**: New deposits MUST mint shares at current `sharePrice`, ensuring fair entry regardless of portfolio composition.

### Oracle Requirements

Implementations MUST:

1. **Validate Price Freshness**: Reject oracle data older than `MAX_PRICE_AGE`
2. **Validate Price Bounds**: Reject prices of 0 or unreasonably high values
3. **Support Standard Oracles**: SHOULD support Chainlink, Uniswap v3 TWAP, or equivalent
4. **Graceful Fallbacks**: SHOULD implement fallback price sources for robustness

### Security Requirements

Implementations MUST:

1. **Reentrancy Protection**: Use `nonReentrant` modifier or equivalent for state-changing functions
2. **Checks-Effects-Interactions**: Follow CEI pattern for external calls
3. **Access Control**: Restrict deposit/withdraw to vault owner for personal vaults
4. **Oracle Validation**: Validate all oracle data before use
5. **Safe Math**: Use overflow/underflow protection (e.g., Solidity ^0.8.0 or SafeMath)

### Modular Architecture (RECOMMENDED)

Implementations SHOULD use ERC-2535 (Diamond Standard) for:

- **Strategy Modularity**: Hot-swappable strategy facets without migrating funds
- **Upgrade Safety**: Core deposit/withdraw logic remains immutable
- **Unlimited Functionality**: No contract size limitations
- **Risk Isolation**: Exploits in strategy facets don't affect core logic

## Rationale

### Why USD-Based Accounting?

ERC-4626's single-asset model uses `assets / shares` for pricing, which fails for multi-asset portfolios:

- **Problem**: Which asset do you value against? WETH? USDC? First deposit?
- **Solution**: Universal USD pricing via oracles provides fair, consistent valuation

### Why Personal Vaults?

Pooled vaults (ERC-4626) require trust in operators and shared risk:

- **Problem**: One exploit affects all depositors, shared strategy decisions
- **Solution**: Each user deploys their own vault contract with full control

### Why Non-Transferable Shares?

ERC-20 shares enable speculation and wash-trading on vault positions:

- **Problem**: Speculative markets on personal savings, compliance issues
- **Solution**: Account-bound shares with optional governance token wrapping for DeFi composability

### Why Proportional Withdrawals?

Selective asset withdrawal introduces MEV risk and pricing complexity:

- **Problem**: Users game the system by withdrawing only profitable assets
- **Solution**: Atomic proportional withdrawal maintains vault integrity

## Backwards Compatibility

MAS is **intentionally not backwards compatible** with ERC-4626 due to fundamental differences:

| Aspect                      | ERC-4626                          | MAS                                |
|-----------------------------|-----------------------------------|------------------------------------|
| **Vault Model**             | Pooled (shared custody)           | Personal (self-custody)            |
| **Underlying Assets**       | Single token                      | Multiple tokens natively           |
| **Share Valuation**         | Asset-based (`assets/shares`)     | USD oracle-based pricing           |
| **Share Transferability**   | Transferable (ERC-20)             | Non-transferable (default)         |
| **Deposit/Withdraw**        | Single asset                      | Proportional multi-asset           |
| **Rebalancing**             | External or manual                | Atomic, single transaction         |
| **Strategy Application**    | Per-asset or external             | Unified across portfolio           |
| **Architecture**            | Monolithic contract               | Modular (ERC-2535 Diamond)         |
| **Risk Isolation**          | Shared (one exploit affects all)  | Per-vault (isolated)               |
| **Gas Efficiency**          | High for simple cases             | Optimized for portfolios           |

Migration from ERC-4626 requires:
1. Withdraw from ERC-4626 vault
2. Deploy personal MAS vault
3. Deposit assets into MAS vault

## Reference Implementation

A reference implementation is available at:
- **Repository**: https://github.com/VaultBricks/BOLD-APEX
- **Contracts**: `contracts/facets/` (Diamond-based implementation)

Key components include:
- `DepositWithdrawFacet.sol`: Core deposit/withdraw logic
- `ViewFacet.sol`: Share accounting and valuation
- `DiamondCutFacet.sol`: Strategy module upgrades
- `VaultGuardFacet.sol`: Security protections (timelocks, circuit breakers)

This implementation is non-normative and provided as an example; other MAS-compatible designs are encouraged.

## Security Considerations

### Oracle Manipulation

**Risk**: Attacker manipulates price oracles to mint shares at incorrect valuations

**Mitigations**:
- MUST validate price freshness (`< MAX_PRICE_AGE`)
- SHOULD use multiple oracle sources and median pricing
- SHOULD implement circuit breakers for abnormal price movements
- SHOULD use time-weighted average prices (TWAP) for volatile assets

### Reentrancy Attacks

**Risk**: Attacker exploits external calls to re-enter vault functions

**Mitigations**:
- MUST use `nonReentrant` modifier for state-changing functions
- MUST follow Checks-Effects-Interactions pattern
- MUST update state before external calls

### Flash Loan Attacks

**Risk**: Attacker uses flash loans to manipulate share pricing

**Mitigations**:
- Use time-weighted oracle prices (resistant to single-block manipulation)
- Implement minimum deposit amounts
- Add withdrawal delays for large amounts (OPTIONAL)

### Upgrade Risks (If Using ERC-2535)

**Risk**: Malicious or buggy strategy facet compromises vault

**Mitigations**:
- Implement timelocks for facet upgrades (e.g., 24-48 hours)
- Use multisig or DAO governance for upgrade proposals
- Isolate core deposit/withdraw logic from upgradeable facets
- Implement emergency pause mechanisms

### Asset De-pegging

**Risk**: Stablecoin or liquid staking token loses peg, causing incorrect valuations

**Mitigations**:
- Monitor price deviations from expected values
- Implement circuit breakers for >5% deviations
- Allow manual price overrides with governance approval

## Copyright

Copyright and related rights waived via [CC0](../LICENSE.md).

