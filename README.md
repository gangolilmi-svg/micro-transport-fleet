
A decentralized platform for co-owning and profiting from tricycles and minibuses through transparent blockchain-based profit distribution.

## Overview

This smart contract system allows multiple investors to collectively own and operate micro-transport vehicles (tricycles, minibuses, etc.) with automated profit sharing. Each vehicle is represented as a tokenized asset, enabling fractional ownership and transparent revenue distribution.

## Core Features

### Vehicle Management
- Register new vehicles with detailed specifications
- Track vehicle status and operational metrics
- Update vehicle conditions and maintenance records

### Ownership & Shares
- Issue fractional ownership shares for each vehicle
- Transfer shares between investors
- Query ownership percentages and holdings

### Revenue Distribution
- Record daily revenue per vehicle
- Automatically calculate profit splits based on ownership
- Withdraw earned profits on demand
- Track maintenance costs and operational expenses

### Fleet Analytics
- Monitor total fleet value
- View individual vehicle performance
- Calculate investor returns

## Technical Architecture

### Data Structures

**Vehicle Registry**
- Vehicle ID (unique identifier)
- Type (tricycle, minibus, etc.)
- Purchase price
- Total shares issued
- Accumulated revenue
- Maintenance costs
- Registration timestamp

**Ownership Records**
- Investor principal
- Vehicle ID
- Share quantity
- Share percentage
- Last profit claim block

**Revenue Tracking**
- Daily earnings per vehicle
- Expense deductions
- Net profit calculations

## Usage Scenarios

### Fleet Operators
1. Register new vehicles entering the fleet
2. Record daily revenue collections
3. Update maintenance expenses
4. Monitor vehicle performance

### Investors
1. Purchase ownership shares in vehicles
2. View portfolio across multiple vehicles
3. Claim accumulated profits
4. Trade shares with other investors

### Administrators
1. Verify vehicle documentation
2. Approve new vehicle registrations
3. Audit revenue reports

## Security Features

- Owner-only administrative functions
- Immutable vehicle registration records
- Transparent profit calculations
- Protected withdrawal mechanisms

## Smart Contract Functions

### Public Functions
- `register-vehicle`: Add new vehicle to fleet
- `purchase-shares`: Buy ownership stake in vehicle
- `record-revenue`: Log daily earnings
- `claim-profits`: Withdraw earned income
- `transfer-shares`: Move shares between investors
- `update-maintenance-cost`: Record repair expenses

### Read-Only Functions
- `get-vehicle-details`: Retrieve vehicle information
- `get-ownership`: Check investor holdings
- `calculate-claimable-profit`: View pending earnings
- `get-total-fleet-value`: Sum all vehicle values
- `get-vehicle-roi`: Calculate return on investment

## Development

Built with Clarity smart contract language on the Stacks blockchain.

### Prerequisites
- Clarinet CLI
- Node.js and npm

### Testing
```bash
clarinet check
clarinet test
```

## License

MIT License
