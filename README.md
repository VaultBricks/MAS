# MAS - Multi-Asset Standard

A standard interface for personal, self-custodial, multi-asset vaults with USD-based accounting and modular strategy support.

## Overview

MAS (Multi-Asset Standard) is an Ethereum standards proposal that enables individual users to deploy and control their own multi-asset vault contracts. Unlike ERC-4626, which focuses on pooled single-asset vaults, MAS provides a foundation for personal vaults that natively support multiple ERC-20 assets with unified USD-based accounting.

**Current Status**: Draft Specification (Pre-EIP)

## Key Features

- **Multi-Asset Support**: Hold multiple ERC-20 tokens in a single vault
- **Self-Custody**: Personal smart contract vaults, not pooled funds
- **USD-Based Accounting**: Fair share valuation across different assets
- **Modular Architecture**: Compatible with ERC-2535 Diamond pattern for strategy modularity
- **Non-Transferable Shares**: Prevents speculation while allowing governance token wrapping
- **Atomic Operations**: Proportional withdrawals without MEV risk

## Documentation

- **[EIP-MAS.md](./EIPS/EIP-MAS.md)** - Core specification (main reference)
- **[eip-draft-mas.md](./EIPS/eip-draft-mas.md)** - Extended interface draft with governance features
- **[erc-mas-api-reference.md](./EIPS/erc-mas-api-reference.md)** - Complete API reference
- **[erc-mas-integration-guide.md](./EIPS/erc-mas-integration-guide.md)** - Integration guide for implementers
- **[erc-mas-migration-from-erc4626.md](./EIPS/erc-mas-migration-from-erc4626.md)** - Migration guide from ERC-4626
- **[erc-mas-security.md](./EIPS/erc-mas-security.md)** - Security considerations
- **[erc-mas-gas-optimization.md](./EIPS/erc-mas-gas-optimization.md)** - Gas optimization strategies
- **[erc-mas-compliance.md](./EIPS/erc-mas-compliance.md)** - Compliance mapping

## Implementation

### Solidity Interface

- **[contracts/interfaces/IERC_MAS.sol](./contracts/interfaces/IERC_MAS.sol)** - Core MAS interface

### Reference Implementation

- **[contracts/examples/MinimalMAS.sol](./contracts/examples/MinimalMAS.sol)** - Minimal reference implementation

## Contributing

This is a standards specification repository. Contributions, discussions, and feedback are welcome.

- **Discussions**: [GitHub Discussions](https://github.com/VaultBricks/MAS/discussions)
- **Issues**: [GitHub Issues](https://github.com/VaultBricks/MAS/issues)
- **Contact**: support@vaultbricks.io

## License

All content in this repository is licensed under [CC0-1.0](./LICENSE) (Creative Commons Zero), placing it in the public domain.

## References

- [ERC-4626: Tokenized Vault Standard](https://eips.ethereum.org/EIPS/eip-4626)
- [ERC-2535: Diamond Proxy Pattern](https://eips.ethereum.org/EIPS/eip-2535)
- [ERC-20: Token Standard](https://eips.ethereum.org/EIPS/eip-20)

