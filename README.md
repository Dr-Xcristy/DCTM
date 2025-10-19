# TrialChain Manager - DCTM

A decentralized clinical trial management system built on the Stacks blockchain using Clarity smart contracts.

## 📋 Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Architecture](#architecture)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Data Structures](#data-structures)
- [Security](#security)
- [Testing](#testing)
- [Contributing](#contributing)
- [License](#license)

## 🔍 Overview

TrialChain Manager is a blockchain-based smart contract that enables transparent, secure, and immutable management of clinical trials. It provides functionality for trial creation, participant enrollment, data recording, and multi-party authorization.

### Key Benefits

- **Transparency**: All trial data and actions are recorded immutably on the blockchain
- **Security**: Role-based access control ensures only authorized parties can perform sensitive operations
- **Auditability**: Complete audit trail of all trial activities
- **Data Integrity**: Cryptographic hashing ensures data cannot be tampered with
- **Decentralization**: No single point of failure or control

## ✨ Features

### Core Functionality

- ✅ Create and manage clinical trials
- ✅ Enroll participants with consent tracking
- ✅ Record and verify participant data
- ✅ Multi-party authorization (sponsors, researchers)
- ✅ Status tracking for trials and participants
- ✅ Immutable audit trail
- ✅ Data hash storage for off-chain data integrity

### Role-Based Access Control

- **Contract Owner**: Full administrative access
- **Trial Sponsors**: Create trials, manage researchers, enroll participants
- **Researchers**: Record data, verify records, manage participants
- **Participants**: Tracked with consent and status

## 🏗️ Architecture

### Data Models

The contract uses three primary data structures:

1. **Trials**: Store trial metadata and status
2. **Participants**: Track enrolled participants and their consent
3. **Data Records**: Record participant data with verification status

### Authorization Model

```
Contract Owner
    └── Trial Sponsor
            ├── Researcher 1
            ├── Researcher 2
            └── Researcher N
```

## 📦 Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v0.31.1 or higher
- [Stacks CLI](https://docs.stacks.co/docs/nodes-and-miners/stacks-node-configuration)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd trialchain-manager
```

2. Install dependencies:
```bash
clarinet install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## 🚀 Usage

### Creating a Trial

```clarity
(contract-call? .trialchain-manager create-trial
  "Phase III Diabetes Study"
  "QmHash123..."  ;; IPFS hash of trial description
  u1704067200     ;; Start date (Unix timestamp)
  u1735689600     ;; End date (Unix timestamp)
)
```

### Adding a Researcher

```clarity
(contract-call? .trialchain-manager add-researcher
  u1              ;; Trial ID
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
)
```

### Enrolling a Participant

```clarity
(contract-call? .trialchain-manager enroll-participant
  u1              ;; Trial ID
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  "QmConsent456..." ;; IPFS hash of consent form
)
```

### Recording Data

```clarity
(contract-call? .trialchain-manager record-data
  u1              ;; Trial ID
  u1              ;; Participant ID
  "Blood pressure measurement"
  "QmData789..."  ;; IPFS hash of data
)
```

### Verifying Data

```clarity
(contract-call? .trialchain-manager verify-data-record
  u1              ;; Record ID
)
```

## 📚 Contract Functions

### Public Functions

#### Trial Management

| Function | Parameters | Description | Authorization |
|----------|------------|-------------|---------------|
| `create-trial` | name, description-hash, start-date, end-date | Creates a new clinical trial | Any user |
| `update-trial-status` | trial-id, new-status | Updates trial status | Authorized users |
| `add-researcher` | trial-id, researcher | Adds researcher to trial | Sponsor/Owner |
| `remove-researcher` | trial-id, researcher | Removes researcher from trial | Sponsor/Owner |

#### Participant Management

| Function | Parameters | Description | Authorization |
|----------|------------|-------------|---------------|
| `enroll-participant` | trial-id, participant-address, consent-hash | Enrolls participant | Authorized users |
| `update-participant-status` | participant-id, new-status | Updates participant status | Authorized users |

#### Data Management

| Function | Parameters | Description | Authorization |
|----------|------------|-------------|---------------|
| `record-data` | trial-id, participant-id, description, data-hash | Records participant data | Authorized users |
| `verify-data-record` | record-id | Verifies data record | Authorized users |

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-trial` | trial-id | Trial data or none | Retrieves trial information |
| `get-participant` | participant-id | Participant data or none | Retrieves participant information |
| `get-data-record` | record-id | Record data or none | Retrieves data record |
| `get-trial-nonce` | - | uint | Current trial counter |
| `get-participant-nonce` | - | uint | Current participant counter |
| `get-data-record-nonce` | - | uint | Current data record counter |
| `is-trial-researcher` | trial-id, researcher | bool | Checks if address is researcher |
| `get-trial-sponsor` | trial-id | principal or none | Gets trial sponsor |

## 🗄️ Data Structures

### Trial

```clarity
{
  name: (string-ascii 256),
  description-hash: (string-ascii 256),
  sponsor: principal,
  start-date: uint,
  end-date: uint,
  status: (string-ascii 20),
  participant-count: uint,
  created-at: uint
}
```

### Participant

```clarity
{
  trial-id: uint,
  participant-address: principal,
  consent-hash: (string-ascii 256),
  enrolled-at: uint,
  status: (string-ascii 20)
}
```

### Data Record

```clarity
{
  trial-id: uint,
  participant-id: uint,
  data-hash: (string-ascii 256),
  description: (string-ascii 256),
  recorded-by: principal,
  recorded-at: uint,
  verified: bool
}
```

## 🔒 Security

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Action requires contract owner |
| u101 | `err-not-found` | Resource not found |
| u102 | `err-unauthorized` | Caller not authorized |
| u103 | `err-already-exists` | Resource already exists |
| u104 | `err-invalid-status` | Invalid status value |
| u105 | `err-invalid-date` | Invalid date range |

### Best Practices

1. **Data Hashing**: Store only hashes on-chain, keep sensitive data off-chain (IPFS/Arweave)
2. **Authorization**: Always verify caller authorization before state changes
3. **Validation**: Validate all inputs (dates, status values, etc.)
4. **Immutability**: Critical data (consent, enrollment) is append-only
5. **Transparency**: All actions are publicly auditable

### Security Considerations

- ⚠️ Sensitive participant data should be encrypted off-chain
- ⚠️ Hashes should use strong cryptographic functions (SHA-256 or better)
- ⚠️ Implement proper key management for participant addresses
- ⚠️ Consider implementing time-locks for critical operations
- ⚠️ Regular security audits recommended before mainnet deployment

## 🧪 Testing

### Run All Tests

```bash
clarinet test
```

### Run Specific Test File

```bash
clarinet test tests/trialchain-manager_test.ts
```

### Check Contract

```bash
clarinet check
```

### Console Testing

```bash
clarinet console
```

Then in the console:
```clarity
(contract-call? .trialchain-manager create-trial "Test Trial" "QmHash" u1000 u2000)
```

## 📈 Roadmap

- [ ] Add participant consent revocation
- [ ] Implement data access control lists
- [ ] Add trial milestone tracking
- [ ] Integrate with decentralized identity (DID)
- [ ] Add NFT-based certificates for trial completion
- [ ] Implement multi-signature requirements for sensitive operations
- [ ] Add event emissions for better indexing
- [ ] Create SDK for easier integration

## 🤝 Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/AmazingFeature`)
3. Commit your changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

### Development Guidelines

- Follow Clarity best practices
- Add tests for new functionality
- Update documentation
- Ensure `clarinet check` passes
- Maintain backward compatibility

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- Built on [Stacks](https://www.stacks.co/) blockchain
- Powered by [Clarity](https://clarity-lang.org/) smart contract language
- Developed with [Clarinet](https://github.com/hirosystems/clarinet)

## 📞 Support

For questions, issues, or contributions:

- 🐛 [Report Issues](https://github.com/yourusername/trialchain-manager/issues)
- 💬 [Discussions](https://github.com/yourusername/trialchain-manager/discussions)
- 📧 Email: support@trialchain.example.com

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/docs/write-smart-contracts/clarity-language)
- [Clarinet Documentation](https://docs.hiro.so/clarinet/getting-started)

---

**Note**: This contract is provided as-is for educational and development purposes. Conduct thorough security audits before deploying to mainnet or handling real clinical trial data.