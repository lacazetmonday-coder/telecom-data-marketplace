
A blockchain-based platform enabling mobile users to monetize their unused cellular data by listing and selling it to others in a peer-to-peer marketplace.

## Overview

This smart contract allows mobile network subscribers to:
- List their unused mobile data packages for sale with custom pricing
- Purchase data packages from other users directly on-chain
- Track data package transfers and ownership
- Manage their data inventory and wallet balances
- Review transaction history and marketplace statistics

## Core Features

### Data Package Listings
- Sellers can create listings with data amount (MB), price (STX), and expiration time
- Each listing is uniquely identified and tracked on-chain
- Packages can be withdrawn or updated before purchase

### Purchase & Transfer System
- Buyers can browse available listings and purchase data packages
- Automatic STX transfer from buyer to seller upon successful purchase
- Data ownership transfers instantly after payment confirmation
- Built-in validation to prevent double-spending and expired listings

### User Management
- Track total data sold and purchased per user
- Maintain reputation scores based on transaction volume
- View individual user statistics and transaction counts
- Wallet balance tracking for sellers

### Marketplace Analytics
- Total marketplace volume tracking
- Transaction counter for all completed sales
- Active listing monitoring
- Platform fee collection (optional configuration)

## Technical Specifications

- **Language**: Clarity
- **Blockchain**: Stacks
- **Data Units**: Megabytes (MB)
- **Currency**: STX (Stacks tokens)
- **Contract Type**: Single contract, no external dependencies

## Project Structure

```
telecom-data-marketplace/
├── contracts/
│   └── data-marketplace.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
└── package.json
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
cd telecom-data-marketplace
clarinet check
```

### Testing

```bash
clarinet test
```

## Usage Examples

### List Data Package
Sellers list their unused data with amount, price, and validity period.

### Purchase Data
Buyers select listings and complete purchase with STX payment.

### Check Balance
Users can query their total available data and transaction history.

## Security Considerations

- All transactions are validated before execution
- Only listing owners can withdraw their packages
- Expired listings cannot be purchased
- STX transfers are atomic with data transfers
- No external contract dependencies reduce attack surface

## License

MIT License
