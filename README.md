# Tollbit - Tokenized Road Tolls Smart Contract System

## Overview

Tollbit is a blockchain-based tokenized road toll system that enables users to pay for road usage through verified checkpoints. The system operates on the Stacks blockchain using Clarity smart contracts, providing a transparent, secure, and efficient way to manage toll payments.

## Core Features

### 🛣️ Checkpoint Management
- Register and manage toll checkpoints across road networks
- Set dynamic pricing based on distance, traffic, and time
- Track checkpoint usage statistics and revenue

### 💰 Token-Based Payments
- Pay tolls using STX tokens for verified checkpoint passages
- Automatic fare calculation based on route distance and pricing tiers
- Instant payment processing with blockchain confirmation

### ✅ Journey Verification
- Cryptographic verification of checkpoint passages
- Anti-fraud mechanisms to prevent double-spending
- Journey tracking with start/end checkpoint validation

### 📊 Administrative Controls
- Owner-controlled checkpoint registration and management
- Revenue collection and distribution mechanisms
- Emergency pause functionality for system maintenance

## System Architecture

The Tollbit system consists of two main smart contracts:

### 1. Toll Manager Contract (`toll-manager.clar`)
- **Checkpoint Registration**: Add and configure toll checkpoints
- **Pricing Management**: Set and update toll rates per checkpoint
- **Administrative Functions**: Owner controls and system governance
- **Revenue Tracking**: Monitor earnings and fee collection

### 2. Toll Payment Contract (`toll-payment.clar`)
- **Journey Initiation**: Start toll journey at entry checkpoint
- **Payment Processing**: Handle STX token payments for toll passages
- **Verification System**: Validate checkpoint passages and prevent fraud
- **Journey Completion**: End journey and finalize toll calculations

## Technical Specifications

### Smart Contract Details
- **Language**: Clarity (Stacks blockchain)
- **Token Standard**: STX native tokens
- **Security Model**: Owner-based access control with multi-signature support
- **Data Storage**: On-chain checkpoint and journey data

### Key Data Structures
- **Checkpoints**: ID, name, coordinates, base price, status
- **Journeys**: User, start/end checkpoints, total cost, timestamps
- **Payments**: Amount, checkpoint, transaction hash, verification status

## Usage Workflow

1. **Checkpoint Setup**: System administrators register toll checkpoints with pricing
2. **Journey Start**: Users initiate toll journey at entry checkpoint
3. **Passage Verification**: System verifies legitimate checkpoint passages
4. **Payment Processing**: Automatic STX token deduction for verified passages
5. **Journey End**: Complete journey with total toll calculation and receipt

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd tollbit
npm install
```

### Development
```bash
# Check contract syntax
clarinet check

# Run tests
npm test

# Start local development environment
clarinet console
```

## Contract Functions

### Toll Manager Functions
- `register-checkpoint`: Add new toll checkpoint
- `update-checkpoint-price`: Modify checkpoint pricing
- `get-checkpoint-info`: Retrieve checkpoint details
- `collect-revenue`: Owner revenue collection

### Toll Payment Functions
- `start-journey`: Begin toll journey
- `pay-toll`: Process checkpoint toll payment
- `end-journey`: Complete toll journey
- `get-journey-status`: Check current journey details

## Security Features

- **Owner-only Administration**: Critical functions restricted to contract owner
- **Input Validation**: All user inputs validated for correctness
- **Overflow Protection**: Safe arithmetic operations throughout
- **Reentrancy Guards**: Protection against recursive attacks
- **Journey Integrity**: Cryptographic verification of checkpoint passages

## Testing

The project includes comprehensive test suites covering:
- Checkpoint registration and management
- Payment processing and verification
- Journey lifecycle management
- Edge cases and error conditions
- Security and access control

## Deployment

1. Configure deployment settings in `settings/` directory
2. Deploy contracts using Clarinet
3. Initialize system with initial checkpoints
4. Set up administrative permissions

## Contributing

1. Fork the repository
2. Create feature branch
3. Implement changes with tests
4. Submit pull request

## License

This project is licensed under the MIT License - see LICENSE file for details.

## Support

For technical support and questions:
- Create GitHub issues for bugs and feature requests
- Review documentation and examples
- Join the Stacks developer community

---

**Tollbit** - Making road tolls transparent, efficient, and blockchain-powered.
