// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.0;

/**
 * @title IERC_MAS - Multi-Asset Standard Interface
 * @notice Standard interface for personal self-custody multi-asset vaults with modular strategies
 * @dev This interface defines the core functionality for Multi-Asset Standard (MAS).
 *      Each vault is a Diamond proxy (ERC-2535) that holds multi-asset portfolios and generates
 *      yield through modular strategy facets. Shares are non-transferable by default but can be
 *      wrapped into transferable governance tokens.
 *
 * Key Features:
 * - 100% Self-Custody: Each user owns their own vault contract
 * - Multi-Asset Support: Vaults can hold multiple ERC-20 tokens simultaneously
 * - Modular Strategies: Add/remove strategy facets via Diamond pattern
 * - Non-Transferable Shares: Prevents speculation while allowing governance token wrapping
 * - USD-Based Valuation: Fair share calculation across different assets
 * - Single-Asset Operations: Simplified deposit/withdraw with automatic routing
 *
 * Specification: See EIPS/EIP-MAS.md (core MAS specification) and
 * EIPS/eip-draft-mas.md (governance and single-asset extension draft)
 */
interface IERC_MAS {
    // ============ Events ============

    /**
     * @notice Emitted when assets are deposited into the vault
     * @param user The address depositing assets
     * @param assets Array of token addresses deposited
     * @param amounts Array of amounts deposited (same order as assets)
     * @param sharesMinted Number of vault shares minted to user
     * @param totalValue Total USD value of deposited assets (18 decimals)
     */
    event Deposited(
        address indexed user,
        address[] assets,
        uint256[] amounts,
        uint256 sharesMinted,
        uint256 totalValue
    );

    /**
     * @notice Emitted when assets are withdrawn from the vault
     * @param user The address withdrawing assets
     * @param assets Array of token addresses withdrawn
     * @param amounts Array of amounts withdrawn (same order as assets)
     * @param sharesBurned Number of vault shares burned from user
     * @param totalValue Total USD value of withdrawn assets (18 decimals)
     */
    event Withdrawn(
        address indexed user,
        address[] assets,
        uint256[] amounts,
        uint256 sharesBurned,
        uint256 totalValue
    );

    /**
     * @notice Emitted when shares are wrapped into governance tokens
     * @param user The address wrapping shares
     * @param sharesBurned Number of vault shares burned
     * @param governanceTokensMinted Number of governance tokens minted
     * @param usdValue USD value of wrapped shares (18 decimals)
     */
    event SharesWrapped(
        address indexed user,
        uint256 sharesBurned,
        uint256 governanceTokensMinted,
        uint256 usdValue
    );

    /**
     * @notice Emitted when governance tokens are unwrapped back to shares
     * @param user The address unwrapping governance tokens
     * @param governanceTokensBurned Number of governance tokens burned
     * @param sharesMinted Number of vault shares minted
     * @param usdValue USD value of unwrapped governance tokens (18 decimals)
     */
    event SharesUnwrapped(
        address indexed user,
        uint256 governanceTokensBurned,
        uint256 sharesMinted,
        uint256 usdValue
    );

    // ============ Core Functions ============

    /**
     * @notice Deposit assets into the vault and receive shares
     * @dev MUST emit Deposited event
     * @dev MUST revert if arrays length mismatch
     * @dev MUST revert if any amount is zero
     * @dev MUST calculate shares based on total USD value of assets
     * @param assets Array of ERC-20 token addresses to deposit
     * @param amounts Array of amounts to deposit (same order as assets)
     * @return shares Number of vault shares minted to caller
     */
    function deposit(address[] calldata assets, uint256[] calldata amounts) 
        external 
        returns (uint256 shares);

    /**
     * @notice Withdraw assets from the vault by burning shares
     * @dev MUST emit Withdrawn event
     * @dev MUST revert if shares exceed caller's balance
     * @dev MUST withdraw proportional amounts of all vault assets
     * @param shares Number of vault shares to burn
     * @return assets Array of token addresses withdrawn
     * @return amounts Array of amounts withdrawn (same order as assets)
     */
    function withdraw(uint256 shares) 
        external 
        returns (address[] memory assets, uint256[] memory amounts);

    /**
     * @notice Wrap vault shares into transferable governance tokens
     * @dev MUST emit SharesWrapped event
     * @dev MUST revert if shares exceed caller's balance
     * @dev MUST burn vault shares and mint governance tokens
     * @dev Governance token address MUST be set via setGovernanceToken()
     * @param shares Number of vault shares to wrap
     * @return governanceTokens Number of governance tokens minted
     */
    function wrapShares(uint256 shares) external returns (uint256 governanceTokens);

    /**
     * @notice Unwrap governance tokens back into vault shares
     * @dev MUST emit SharesUnwrapped event
     * @dev MUST revert if governance tokens exceed caller's balance
     * @dev MUST burn governance tokens and mint vault shares
     * @param governanceTokens Number of governance tokens to unwrap
     * @return shares Number of vault shares minted
     */
    function unwrapShares(uint256 governanceTokens) external returns (uint256 shares);

    // ============ View Functions ============

    /**
     * @notice Get the total number of shares in the vault
     * @return Total supply of vault shares
     */
    function totalShares() external view returns (uint256);

    /**
     * @notice Get the number of shares owned by an address
     * @param user Address to query
     * @return Number of shares owned by user
     */
    function sharesOf(address user) external view returns (uint256);

    /**
     * @notice Get the total USD value of all assets in the vault
     * @dev MUST use oracle prices for valuation
     * @dev MUST return value in 18 decimals
     * @return Total vault value in USD (18 decimals)
     */
    function totalValue() external view returns (uint256);

    /**
     * @notice Get the USD value of a user's shares
     * @param user Address to query
     * @return USD value of user's shares (18 decimals)
     */
    function valueOfShares(address user) external view returns (uint256);

    /**
     * @notice Get list of all assets held by the vault
     * @return Array of ERC-20 token addresses
     */
    function getAssets() external view returns (address[] memory);

    /**
     * @notice Get the balance of a specific asset in the vault
     * @param asset ERC-20 token address
     * @return Balance of the asset
     */
    function getAssetBalance(address asset) external view returns (uint256);

    /**
     * @notice Get the governance token address
     * @return Address of the governance token (address(0) if not set)
     */
    function governanceToken() external view returns (address);

    /**
     * @notice Check if shares are transferable
     * @dev MUST return false for standard MAS vaults (non-transferable shares)
     * @return True if shares can be transferred, false otherwise
     */
    function sharesTransferable() external view returns (bool);

    // ============ MAS Enhancement Functions ============

    /**
     * @notice Check if a token is supported by this vault
     * @dev Part of MAS extended standard for token validation
     * @param token Address of the token to check
     * @return supported True if the token is in the vault's active asset list
     */
    function supportsToken(address token) external view returns (bool supported);

    /**
     * @notice Get current asset allocation as tokens and percentages
     * @dev Part of MAS extended standard for composability with external protocols
     * @return tokens Array of asset addresses in the vault
     * @return percentages Array of percentages in basis points (10000 = 100%)
     */
    function getCurrentAllocation()
        external
        view
        returns (address[] memory tokens, uint256[] memory percentages);

    /**
     * @notice Deposit single asset into multi-asset vault (MAS extended standard)
     * @dev Part of MAS extended standard for simplified vault interaction
     * @dev MUST validate token is supported
     * @dev MUST enforce slippage protection via minShares
     * @param token Address of the token to deposit
     * @param amount Amount of tokens to deposit
     * @param minShares Minimum shares to receive (slippage protection)
     * @return shares Number of vault shares minted
     */
    function depositSingle(address token, uint256 amount, uint256 minShares)
        external
        returns (uint256 shares);

    /**
     * @notice Withdraw vault shares and receive single target asset (MAS extended standard)
     * @dev Part of MAS extended standard for simplified vault interaction
     * @dev MUST validate token is supported
     * @dev MUST enforce slippage protection via minAmount
     * @param token Address of the token to receive
     * @param shares Number of vault shares to burn
     * @param minAmount Minimum token amount to receive (slippage protection)
     * @return amount Amount of target token received
     */
    function withdrawSingle(address token, uint256 shares, uint256 minAmount)
        external
        returns (uint256 amount);
}


