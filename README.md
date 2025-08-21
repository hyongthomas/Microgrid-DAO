# 🌞 Gridlink - Microgrid DAO

**Neighborhood-controlled solar energy distribution**

A decentralized autonomous organization that enables communities to manage, trade, and distribute solar energy within their neighborhoods. Built on the Stacks blockchain using Clarity smart contracts.

## ⚡ Features

- 🏠 **Community Membership**: Join as energy producer or consumer
- 🔋 **Energy Trading**: Buy and sell energy credits within the neighborhood
- 🗳️ **DAO Governance**: Vote on energy rates and community policies
- 📊 **Transparent Tracking**: Monitor energy production, consumption, and efficiency
- 💰 **Energy Credits**: Fungible token system for energy transactions
- 🔐 **Decentralized**: No central authority controlling energy distribution

## 🚀 Quick Start

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation
```bash
git clone https://github.com/your-username/Microgrid-DAO
cd Microgrid-DAO
clarinet check
```

## 📋 Usage Instructions

### 1. Join the DAO
```clarity
(contract-call? .Gridlink join-dao "producer")
;; or
(contract-call? .Gridlink join-dao "consumer")
```

### 2. Produce Energy (for producers)
```clarity
(contract-call? .Gridlink produce-energy u1000)  ;; Produce 1000 units of energy
```

### 3. Buy Energy (for consumers)
```clarity
(contract-call? .Gridlink buy-energy u500 'SP123456789...)  ;; Buy 500 units from producer
```

### 4. Create Governance Proposals
```clarity
(contract-call? .Gridlink create-proposal 
  "rate-change" 
  (some u150) 
  none 
  "Increase base energy rate to 150 credits per unit")
```

### 5. Vote on Proposals
```clarity
(contract-call? .Gridlink vote-on-proposal u1 true)  ;; Vote yes on proposal #1
```

### 6. Execute Approved Proposals
```clarity
(contract-call? .Gridlink execute-proposal u1)
```

## 🔍 Read-Only Functions

### Get Member Information
```clarity
(contract-call? .Gridlink get-member-data 'SP123456789...)
```

### Check Energy Statistics
```clarity
(contract-call? .Gridlink get-energy-stats)
```

### View Proposals
```clarity
(contract-call? .Gridlink get-proposal u1)
```

### Check Balances
```clarity
(contract-call? .Gridlink get-user-balance 'SP123456789...)
```

## 📊 Contract Architecture

### Core Components
- **Energy Credits**: Fungible tokens representing energy units
- **Member Management**: Registration and tracking of producers/consumers
- **Trading System**: Peer-to-peer energy transactions
- **Governance**: DAO voting mechanism for community decisions
- **Analytics**: Energy production and consumption tracking

### Data Storage
- Members with production/consumption history
- Proposals and voting records
- Energy transaction history
- Global energy statistics

## 🛠️ Development

### Testing
```bash
clarinet test
```

### Contract Deployment
```bash
clarinet deploy --testnet
```

### Local Development
```bash
clarinet console
```

## 🌐 Governance Model

The DAO allows community members to:
- 📈 Vote on energy pricing rates
- 👥 Approve/remove community members
- 📜 Modify contract parameters
- 🏛️ Make collective decisions about energy distribution policies

Voting power is equal among all active members, ensuring democratic participation in neighborhood energy management.

## 🔒 Security Features

- Member verification system
- Proposal expiration mechanisms
- Balance checks for energy purchases
- Deactivation capabilities for inactive members
- Transparent transaction history

## 📈 Energy Efficiency Tracking

The contract automatically calculates:
- Total energy produced vs consumed
- Community energy efficiency ratio
- Individual member contribution metrics
- Historical transaction patterns

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

This project is open source and available under the [MIT License](LICENSE).

---

**Building the future of decentralized energy distribution, one neighborhood at a time** 🌱⚡
