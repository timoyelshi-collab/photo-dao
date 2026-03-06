## Overview

PhotoDAO is a smart contract system that enables photographers to:
- Pool photography equipment for shared use
- Distribute earnings from collective photography work
- Manage membership and governance through tokenized participation
- Track equipment usage and maintenance
- Handle rental fees and profit sharing

## Core Features

### Equipment Management
- Register photography equipment (cameras, lenses, lighting, etc.)
- Track equipment availability and condition
- Handle equipment reservations and check-outs
- Manage equipment maintenance schedules

### Membership System
- Join the co-op by staking tokens
- Earn membership tokens through participation
- Vote on co-op decisions and equipment purchases
- Access levels based on token holdings and contribution history

### Revenue Sharing
- Pool earnings from photography jobs
- Distribute profits based on participation and token holdings
- Handle equipment rental fees from external users
- Track individual and collective earnings

### Governance
- Vote on new equipment purchases
- Set rental rates and membership fees
- Approve new members and major decisions
- Manage co-op treasury and reserves

## Technical Architecture

The system consists of a single Clarity smart contract that handles:
- Equipment registry and availability tracking
- Member management and token distribution
- Revenue pooling and profit sharing
- Governance voting and proposal management
- Reservation system for equipment usage

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks testnet account
- Basic understanding of Clarity smart contracts

### Installation
```bash
git clone [repository-url]
cd photo-dao
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## Contract Functions

### Public Functions
- `join-coop`: Become a member by staking tokens
- `register-equipment`: Add equipment to the shared pool
- `reserve-equipment`: Reserve equipment for specific dates
- `return-equipment`: Return equipment and update availability
- `contribute-earnings`: Add earnings to the shared pool
- `claim-rewards`: Withdraw earned rewards
- `vote-on-proposal`: Participate in governance decisions

### Read-Only Functions
- `get-member-info`: View member details and token balance
- `get-equipment-info`: Check equipment status and availability
- `get-total-earnings`: View total co-op earnings
- `get-proposal-details`: Check governance proposal status

## License

This project is licensed under the MIT License.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make changes and add tests
4. Submit a pull request

## Support

For questions and support, please open an issue in the repository.