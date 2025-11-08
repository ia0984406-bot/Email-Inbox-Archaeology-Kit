# Email Inbox Archaeology Kit

> Unearths fossils from the Cretaceous Promotions layer of your inbox.

## Overview

The Email Inbox Archaeology Kit is a blockchain-based smart contract system built on the Stacks blockchain using Clarity. This project provides decentralized tracking and management of newsletter subscriptions and email response patterns, helping users understand their inbox behavior through immutable on-chain records.

## Description

This smart contract suite excavates the hidden truths about your inbox habits - from ambitious "I'll read this later" newsletters that remain eternally unread, to the diplomatic damage control needed when reply-all incidents occur. By leveraging blockchain technology, we create transparent, tamper-proof records of email behavior patterns.

## Smart Contracts

### newsletter-ambition-decoder

Tracks the lifecycle of newsletter subscriptions and reading intentions. This contract monitors:
- Newsletter subscription timestamps
- "Read later" commitments and their actual fulfillment rates
- Statistical decay rates of reading intentions
- User engagement patterns over time

**Key Features:**
- Subscribe to newsletters with on-chain commitment tracking
- Mark newsletters as "read later" with timestamp verification
- Calculate half-life metrics for reading intentions
- Generate engagement reports for individual users

### reply-all-fallout-shield

Manages reply-all incident containment and diplomatic resolution tracking. This contract handles:
- Detection and logging of reply-all incidents
- Apology and resolution tracking
- Incident severity scoring
- GIF-based diplomatic resolution metadata

**Key Features:**
- Record reply-all incidents with participant lists
- Track apology status and acceptance
- Store incident resolution strategies
- Maintain reputation scores based on incident handling

## Technical Stack

- **Language:** Clarity
- **Blockchain:** Stacks
- **Development Tool:** Clarinet
- **Testing Framework:** Vitest

## Project Structure

```
Email-Inbox-Archaeology-Kit/
├── contracts/
│   ├── newsletter-ambition-decoder.clar
│   └── reply-all-fallout-shield.clar
├── tests/
│   ├── newsletter-ambition-decoder.test.ts
│   └── reply-all-fallout-shield.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) installed
- Node.js (v16 or higher)
- Git

### Installation

1. Clone the repository:
```bash
git clone https://github.com/ia0984406-bot/Email-Inbox-Archaeology-Kit.git
cd Email-Inbox-Archaeology-Kit
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

### Development

Create a new contract:
```bash
clarinet contract new <contract-name>
```

Run tests:
```bash
npm test
```

### Testing

Run the test suite:
```bash
clarinet test
```

For continuous testing during development:
```bash
npm run test:watch
```

## Usage Examples

### Newsletter Ambition Decoder

```clarity
;; Subscribe to a newsletter
(contract-call? .newsletter-ambition-decoder subscribe-newsletter 
  "Tech Weekly Digest" 
  u1234567890)

;; Mark as read later
(contract-call? .newsletter-ambition-decoder mark-read-later 
  u1 
  u1234567891)

;; Calculate half-life
(contract-call? .newsletter-ambition-decoder get-reading-half-life tx-sender)
```

### Reply-All Fallout Shield

```clarity
;; Record a reply-all incident
(contract-call? .reply-all-fallout-shield log-incident 
  "Project Update Thread" 
  (list 'ST1... 'ST2... 'ST3...) 
  u5)

;; Submit apology
(contract-call? .reply-all-fallout-shield submit-apology 
  u1 
  "sorry-gif-url.com/img123")

;; Check incident status
(contract-call? .reply-all-fallout-shield get-incident-status u1)
```

## Contract Functions

### Newsletter Ambition Decoder Functions

- `subscribe-newsletter` - Register a new newsletter subscription
- `mark-read-later` - Flag a newsletter for future reading
- `mark-as-read` - Confirm newsletter was actually read
- `get-reading-half-life` - Calculate reading intention decay rate
- `get-subscription-stats` - Retrieve user subscription statistics
- `unsubscribe` - Remove newsletter subscription

### Reply-All Fallout Shield Functions

- `log-incident` - Record a reply-all incident
- `submit-apology` - Submit diplomatic apology for incident
- `accept-apology` - Accept apology from incident originator
- `escalate-incident` - Increase incident severity level
- `resolve-incident` - Mark incident as fully resolved
- `get-user-reputation` - Retrieve reputation score based on incidents

## Security Considerations

- All functions use sender verification via `tx-sender`
- Principal-based access control for sensitive operations
- Immutable incident records for accountability
- No cross-contract calls to minimize attack surface
- Read-only functions for safe data queries

## Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is open source and available under the MIT License.

## Acknowledgments

Built with Clarinet and the Stacks blockchain ecosystem.

## Support

For issues, questions, or contributions, please open an issue on GitHub.

---

**Note:** This is a demonstration project showcasing Clarity smart contract development patterns. Always conduct thorough testing and audits before deploying contracts to production networks.
