# Grid-Congestion-Rebate

## Overview

The Grid-Congestion-Rebate system provides automated rebates for electric vehicle (EV) fleets when Locational Marginal Price (LMP) congestion spikes occur during charging windows. This smart contract system helps EV fleet operators manage energy costs more efficiently by monitoring real-time grid conditions and calculating appropriate rebates.

## Problem Statement

EV fleet operators face unpredictable energy costs due to grid congestion during peak charging periods. When congestion occurs, LMP components can spike significantly, leading to unexpectedly high charging costs. Traditional tariff structures don't adequately compensate for these volatile conditions, leaving fleet operators financially exposed.

## Solution

This project implements a decentralized rebate system that:

- **Monitors Real-Time Grid Data**: Tracks node LMP and congestion components continuously
- **Calculates Fair Rebates**: Computes per-session rebates by comparing actual costs against baseline tariffs
- **Automates Settlements**: Provides transparent, blockchain-based rebate settlements
- **Incentivizes Off-Peak Charging**: Encourages behavior that benefits grid stability

## Architecture

The system consists of two primary smart contracts:

### 1. LMP Congestion Oracle (`lmp-congestion-oracle.clar`)

This contract streams and stores node LMP data and congestion components:

- Collects real-time price data from grid operators
- Maintains historical congestion metrics
- Provides query interfaces for price lookups
- Validates data integrity and freshness

### 2. Rebate Settlement (`rebate-settlement.clar`)

This contract handles rebate calculation and distribution:

- Tracks individual charging sessions
- Compares session costs against baseline tariffs
- Calculates rebate amounts based on congestion severity
- Processes and records rebate payments
- Maintains audit trails for all settlements

## Key Features

- **Transparent Pricing**: All LMP and congestion data stored on-chain
- **Automated Rebates**: Smart contract-based calculation eliminates manual processing
- **Immutable Records**: Blockchain ensures tamper-proof settlement history
- **Real-Time Processing**: Immediate rebate calculations as charging sessions complete
- **Fair Baselines**: Established baseline tariffs provide consistent comparison points

## Use Cases

1. **Fleet Operators**: Reduce operational costs through automated rebate collection
2. **Utility Providers**: Incentivize demand response and grid-friendly behavior
3. **Charging Networks**: Offer competitive pricing that accounts for grid conditions
4. **Energy Traders**: Access real-time congestion data for market decisions

## Technical Specifications

- **Blockchain**: Stacks (Bitcoin Layer 2)
- **Smart Contract Language**: Clarity
- **Data Frequency**: Real-time LMP updates
- **Settlement Period**: Per charging session
- **Rebate Calculation**: (Actual Cost - Baseline Tariff) × Rebate Rate

## Benefits

- **Cost Savings**: Immediate financial relief during high-congestion periods
- **Grid Support**: Encourages behavior that reduces overall grid stress
- **Transparency**: All calculations visible and verifiable on-chain
- **Scalability**: Supports multiple nodes and unlimited fleet participants
- **Trustless Operation**: No intermediaries required for settlement

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone https://github.com/emmylastborn40-blip/Grid-Congestion-Rebate.git

# Navigate to project directory
cd Grid-Congestion-Rebate

# Install dependencies
npm install

# Run contract checks
clarinet check

# Run tests
npm test
```

## Development

### Project Structure

```
Grid-Congestion-Rebate/
├── contracts/
│   ├── lmp-congestion-oracle.clar
│   └── rebate-settlement.clar
├── tests/
│   ├── lmp-congestion-oracle.test.ts
│   └── rebate-settlement.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

### Testing

```bash
# Run all tests
clarinet test

# Check contract syntax
clarinet check

# Run in console mode
clarinet console
```

## Roadmap

- **Phase 1**: Core oracle and settlement contracts
- **Phase 2**: Multi-node support and aggregation
- **Phase 3**: Machine learning-based baseline optimization
- **Phase 4**: Integration with major charging networks
- **Phase 5**: Cross-chain bridge for broader adoption

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with clear description

## License

MIT License - See LICENSE file for details

## Support

For questions, issues, or contributions:
- Open an issue on GitHub
- Contact: emmylastborn40-blip

## Acknowledgments

Built with Clarinet and deployed on Stacks blockchain. Special thanks to the Stacks and Clarity developer community for their excellent documentation and support.

---

**Note**: This is a development project. Always test thoroughly before deploying to production environments.
