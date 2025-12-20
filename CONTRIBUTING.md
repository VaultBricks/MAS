# Contributing to MAS (Multi-Asset Standard)

Thank you for your interest in contributing to the Multi-Asset Standard!

## About MAS

MAS is an Ethereum standards proposal (pre-EIP) for personal, self-custodial, multi-asset vaults with USD-based accounting. This repository contains the specification, reference implementations, and documentation.

## How to Contribute

### 1. Discussions

For general questions, ideas, and feedback:
- Use [GitHub Discussions](https://github.com/VaultBricks/MAS/discussions)
- Categories: General, Ideas, Q&A, Show and Tell

### 2. Issues

For specific bugs, improvements, or EIP feedback:
- Check existing issues first
- Use appropriate issue templates
- Provide clear, detailed information

### 3. Pull Requests

We welcome PRs for:
- Bug fixes in specification or reference implementation
- Documentation improvements
- Test cases
- Gas optimizations
- Security enhancements

#### PR Guidelines

1. **Fork and Branch**: Create a feature branch from main
2. **Clear Description**: Explain what and why
3. **Standards Compliance**: Follow EIP standards and Solidity style guide
4. **Testing**: Add tests for code changes
5. **Documentation**: Update relevant docs
6. **One PR, One Purpose**: Keep PRs focused

#### PR Checklist

- [ ] Follows Solidity style guide (if code changes)
- [ ] Maintains backwards compatibility (or documents breaking changes)
- [ ] Updates EIP specification (if applicable)
- [ ] Updates reference implementation (if applicable)
- [ ] Adds/updates tests (if applicable)
- [ ] Updates documentation
- [ ] Passes all checks

### 4. Standards Process

MAS follows the Ethereum EIP process:

1. **Draft**: Current stage - open for feedback
2. **Review**: Community review period
3. **Last Call**: Final review before finalization
4. **Final**: Accepted standard

## Code of Conduct

### Our Standards

- **Respectful**: Treat everyone with respect
- **Constructive**: Provide constructive feedback
- **Collaborative**: Work together towards better standards
- **Inclusive**: Welcome diverse perspectives

### Unacceptable Behavior

- Harassment, discrimination, or personal attacks
- Trolling or inflammatory comments
- Publishing others' private information
- Other unprofessional conduct

## Development Setup

### Prerequisites

- Node.js 18+
- Git

### Local Setup

\\\ash
git clone https://github.com/VaultBricks/MAS.git
cd MAS
npm install
\\\

### Running Tests

\\\ash
npm test
\\\

## Specification Guidelines

When contributing to the EIP specification:

1. **Clarity**: Use clear, unambiguous language
2. **Completeness**: Cover all edge cases
3. **Rationale**: Explain design decisions
4. **Security**: Address security implications
5. **Backwards Compatibility**: Document any breaking changes
6. **Reference Implementation**: Provide working code examples

## Reference Implementation Guidelines

When contributing code:

1. **Solidity 0.8.24+**: Use latest stable Solidity
2. **NatSpec**: Document all public functions
3. **Gas Efficiency**: Optimize for gas where reasonable
4. **Security**: Follow security best practices
5. **Testing**: Comprehensive test coverage
6. **Style**: Follow Solidity style guide

## Documentation Guidelines

- Use clear, concise language
- Provide code examples
- Include diagrams where helpful
- Keep it up-to-date with specification

## Questions?

- **General Questions**: [GitHub Discussions](https://github.com/VaultBricks/MAS/discussions)
- **Security Issues**: security@vaultbricks.io
- **Other**: support@vaultbricks.io

## License

By contributing, you agree that your contributions will be licensed under CC0-1.0 (Creative Commons Zero), placing them in the public domain.

---

**Thank you for helping improve the Multi-Asset Standard!**
