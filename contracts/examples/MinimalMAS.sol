// SPDX-License-Identifier: CC0-1.0
pragma solidity ^0.8.24;

import {IERC_MAS} from "../interfaces/IERC_MAS.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AggregatorV3Interface} from "@chainlink/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";

/**
 * @title MinimalMAS
 * @notice Minimal reference implementation of the ERC-MAS (Multi-Asset Standard)
 * @dev This is a simplified implementation for demonstration purposes.
 *      Production implementations should use the Diamond pattern (ERC-2535) for modularity.
 *
 * Features Demonstrated:
 * - Multi-asset deposits and withdrawals
 * - USD-based share accounting
 * - Non-transferable shares
 * - Governance token wrapping/unwrapping
 * - Oracle-based asset valuation
 * - Reentrancy protection
 * - Access control
 * - MAS enhancement functions (supportsToken, getCurrentAllocation, depositSingle, withdrawSingle)
 *
 * Limitations:
 * - No Diamond pattern (not modular)
 * - Simplified oracle integration
 * - No advanced yield strategies
 * - No emergency pause functionality
 *
 * For production use, see BOLD-APEX implementation at:
 * https://github.com/Sun-of-Siberia/BOLD-APEX
 */
contract MinimalMAS is IERC_MAS {
    using SafeERC20 for IERC20;

    // ============ Errors ============

    error ZeroAddress();
    error ZeroAmount();
    error ArrayLengthMismatch();
    error InsufficientShares();
    error InvalidAsset();
    error GovernanceTokenNotSet();
    error Reentrancy();
    error Unauthorized();
    error StalePrice();

    // ============ State Variables ============

    /// @notice Vault owner (can add assets, set governance token)
    address public owner;

    /// @notice Reentrancy guard status
    uint256 private _reentrancyStatus;
    uint256 private constant _NOT_ENTERED = 1;
    uint256 private constant _ENTERED = 2;

    /// @notice Total vault shares
    uint256 private _totalShares;

    /// @notice User share balances (non-transferable)
    mapping(address => uint256) private _userShares;

    /// @notice Supported assets
    address[] private _assets;
    mapping(address => bool) private _isAsset;

    /// @notice Oracle price feeds for each asset
    mapping(address => AggregatorV3Interface) private _priceFeeds;

    /// @notice Asset decimals
    mapping(address => uint8) private _assetDecimals;

    /// @notice Governance token address
    address private _governanceToken;

    /// @notice Maximum price staleness (1 hour)
    uint256 private constant MAX_PRICE_AGE = 1 hours;

    // ============ Modifiers ============

    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    modifier nonReentrant() {
        if (_reentrancyStatus == _ENTERED) revert Reentrancy();
        _reentrancyStatus = _ENTERED;
        _;
        _reentrancyStatus = _NOT_ENTERED;
    }

    // ============ Constructor ============

    constructor(address _owner) {
        if (_owner == address(0)) revert ZeroAddress();
        owner = _owner;
        _reentrancyStatus = _NOT_ENTERED;
    }

    // ============ Admin Functions ============

    /**
     * @notice Add a supported asset with its price feed
     * @param asset ERC-20 token address
     * @param priceFeed Chainlink price feed address
     */
    function addAsset(address asset, address priceFeed) external onlyOwner {
        if (asset == address(0) || priceFeed == address(0)) revert ZeroAddress();
        if (_isAsset[asset]) return; // Already added

        _assets.push(asset);
        _isAsset[asset] = true;
        _priceFeeds[asset] = AggregatorV3Interface(priceFeed);
        _assetDecimals[asset] = IERC20Metadata(asset).decimals();
    }

    /**
     * @notice Set the governance token address
     * @param token Governance token address
     */
    function setGovernanceToken(address token) external onlyOwner {
        if (token == address(0)) revert ZeroAddress();
        _governanceToken = token;
    }

    // ============ Core Functions (IERC_PYBV) ============

    /**
     * @notice Deposit assets into the vault and receive shares
     * @dev Implements IERC_PYBV.deposit()
     * @param assets Array of ERC-20 token addresses to deposit
     * @param amounts Array of amounts to deposit (same order as assets)
     * @return shares Number of vault shares minted to caller
     */
    function deposit(address[] calldata assets, uint256[] calldata amounts)
        external
        nonReentrant
        returns (uint256 shares)
    {
        if (assets.length != amounts.length) revert ArrayLengthMismatch();
        if (assets.length == 0) revert ZeroAmount();

        // Calculate total USD value of deposit
        uint256 depositValue = 0;
        for (uint256 i = 0; i < assets.length; i++) {
            if (!_isAsset[assets[i]]) revert InvalidAsset();
            if (amounts[i] == 0) revert ZeroAmount();

            depositValue += _getAssetValueUSD(assets[i], amounts[i]);
        }

        // Calculate shares to mint
        uint256 vaultValue = totalValue();
        if (_totalShares == 0 || vaultValue == 0) {
            // First deposit: 1 share = 1 USD
            shares = depositValue;
        } else {
            shares = (depositValue * _totalShares) / vaultValue;
        }

        if (shares == 0) revert ZeroAmount();

        // Transfer tokens from user
        for (uint256 i = 0; i < assets.length; i++) {
            IERC20(assets[i]).safeTransferFrom(msg.sender, address(this), amounts[i]);
        }

        // Mint shares
        _totalShares += shares;
        _userShares[msg.sender] += shares;

        emit Deposited(msg.sender, assets, amounts, shares, depositValue);
        return shares;
    }

    /**
     * @notice Withdraw assets from the vault by burning shares
     * @dev Implements IERC_PYBV.withdraw()
     * @param shares Number of vault shares to burn
     * @return assets_ Array of token addresses withdrawn
     * @return amounts Array of amounts withdrawn (same order as assets)
     */
    function withdraw(uint256 shares)
        external
        nonReentrant
        returns (address[] memory assets_, uint256[] memory amounts)
    {
        if (shares == 0) revert ZeroAmount();
        if (_userShares[msg.sender] < shares) revert InsufficientShares();

        // Calculate proportional withdrawal for each asset
        uint256 assetCount = _assets.length;
        assets_ = new address[](assetCount);
        amounts = new uint256[](assetCount);

        uint256 withdrawValue = 0;
        for (uint256 i = 0; i < assetCount; i++) {
            address asset = _assets[i];
            uint256 balance = IERC20(asset).balanceOf(address(this));
            uint256 amount = (balance * shares) / _totalShares;

            assets_[i] = asset;
            amounts[i] = amount;

            if (amount > 0) {
                IERC20(asset).safeTransfer(msg.sender, amount);
                withdrawValue += _getAssetValueUSD(asset, amount);
            }
        }

        // Burn shares
        _totalShares -= shares;
        _userShares[msg.sender] -= shares;

        emit Withdrawn(msg.sender, shares, assets_, amounts, withdrawValue);
    }

    // ============ View Functions (IERC_PYBV) ============

    /// @inheritdoc IERC_MAS
    function totalShares() external view returns (uint256) {
        return _totalShares;
    }

    /// @inheritdoc IERC_MAS
    function sharesOf(address account) external view returns (uint256) {
        return _userShares[account];
    }

    /// @inheritdoc IERC_MAS
    function totalValue() public view returns (uint256) {
        uint256 value = 0;
        for (uint256 i = 0; i < _assets.length; i++) {
            address asset = _assets[i];
            uint256 balance = IERC20(asset).balanceOf(address(this));
            if (balance > 0) {
                value += _getAssetValueUSD(asset, balance);
            }
        }
        return value;
    }

    /// @inheritdoc IERC_MAS
    function supportsToken(address asset) external view returns (bool) {
        return _isAsset[asset];
    }

    /// @inheritdoc IERC_MAS
    function getAssets() external view returns (address[] memory) {
        return _assets;
    }

    /// @inheritdoc IERC_MAS
    function getCurrentAllocation()
        external
        view
        returns (address[] memory assets_, uint256[] memory usdValues)
    {
        uint256 assetCount = _assets.length;
        assets_ = new address[](assetCount);
        usdValues = new uint256[](assetCount);

        for (uint256 i = 0; i < assetCount; i++) {
            address asset = _assets[i];
            uint256 balance = IERC20(asset).balanceOf(address(this));
            assets_[i] = asset;
            usdValues[i] = _getAssetValueUSD(asset, balance);
        }
    }

    /// @inheritdoc IERC_MAS
    function governanceToken() external view returns (address) {
        return _governanceToken;
    }

    /// @inheritdoc IERC_MAS
    function sharesTransferable() external pure returns (bool) {
        return false;
    }

    // ============ MAS Enhancement Functions ============

    /// @inheritdoc IERC_MAS
    function depositSingle(address asset, uint256 amount)
        external
        nonReentrant
        returns (uint256 shares)
    {
        address[] memory assets = new address[](1);
        uint256[] memory amounts = new uint256[](1);
        assets[0] = asset;
        amounts[0] = amount;
        return deposit(assets, amounts);
    }

    /// @inheritdoc IERC_MAS
    function withdrawSingle(address asset, uint256 shares)
        external
        nonReentrant
        returns (uint256 amount)
    {
        if (shares == 0) revert ZeroAmount();
        if (_userShares[msg.sender] < shares) revert InsufficientShares();
        if (!_isAsset[asset]) revert InvalidAsset();

        uint256 assetBalance = IERC20(asset).balanceOf(address(this));
        amount = (assetBalance * shares) / _totalShares;

        _totalShares -= shares;
        _userShares[msg.sender] -= shares;

        IERC20(asset).safeTransfer(msg.sender, amount);

        address[] memory assets = new address[](1);
        uint256[] memory amounts = new uint256[](1);
        assets[0] = asset;
        amounts[0] = amount;

        emit Withdrawn(msg.sender, shares, assets, amounts, _getAssetValueUSD(asset, amount));
    }

    /// @inheritdoc IERC_MAS
    function wrapShares(uint256 shares)
        external
        nonReentrant
        returns (uint256 governanceTokens)
    {
        if (shares == 0) revert ZeroAmount();
        if (_userShares[msg.sender] < shares) revert InsufficientShares();
        if (_governanceToken == address(0)) revert GovernanceTokenNotSet();

        _userShares[msg.sender] -= shares;

        // For simplicity, 1 share = 1 governance token
        governanceTokens = shares;

        IERC20(_governanceToken).safeTransfer(msg.sender, governanceTokens);
    }

    /// @inheritdoc IERC_MAS
    function unwrapShares(uint256 governanceTokens)
        external
        nonReentrant
        returns (uint256 shares)
    {
        if (governanceTokens == 0) revert ZeroAmount();
        if (_governanceToken == address(0)) revert GovernanceTokenNotSet();

        // For simplicity, 1 governance token = 1 share
        shares = governanceTokens;

        IERC20(_governanceToken).safeTransferFrom(msg.sender, address(this), governanceTokens);
        _userShares[msg.sender] += shares;
        _totalShares += shares;
    }

    // ============ Internal Helpers ============

    function _getAssetValueUSD(address asset, uint256 amount) internal view returns (uint256) {
        AggregatorV3Interface feed = _priceFeeds[asset];
        if (address(feed) == address(0)) revert InvalidAsset();

        (
            ,
            int256 price,
            ,
            uint256 updatedAt,
            
        ) = feed.latestRoundData();

        if (price <= 0) revert StalePrice();
        if (block.timestamp - updatedAt > MAX_PRICE_AGE) revert StalePrice();

        uint8 decimals = _assetDecimals[asset];
        uint256 priceUint = uint256(price);

        // Normalize asset amount to 18 decimals, then apply price (8 decimals typical for USD feeds)
        uint256 amount18 = amount * (10 ** (18 - decimals));
        return (amount18 * priceUint) / 1e8;
    }
}
