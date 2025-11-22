# ParamVote

A specialized governance smart contract for DeFi protocol configuration, enabling decentralized on-chain voting for protocol parameters, fee adjustments, and oracle updates on the Stacks blockchain.

## Overview

ParamVote provides a robust governance framework for DeFi protocols to manage critical configuration parameters through community-driven proposals and transparent voting mechanisms. Built with Clarity on the Stacks blockchain, this contract ensures secure, verifiable, and democratic parameter adjustments.

## Features

- **Decentralized Governance**: Community-driven proposal creation and voting system
- **Multiple Proposal Types**: Support for fee adjustments, oracle updates, and general configuration changes
- **Weighted Voting**: Voting power-based system for fair governance representation
- **Quorum Requirements**: Built-in quorum (20%) and approval threshold (51%) mechanisms
- **Time-Bound Voting**: Fixed voting periods of approximately 10 days per proposal
- **Parameter Protection**: Configurable parameter update permissions and validation
- **Transparent Execution**: On-chain proposal execution with clear status tracking
- **Vote Tracking**: Complete audit trail of all votes and proposal outcomes

## Technical Specifications

### Blockchain
- **Platform**: Stacks
- **Language**: Clarity 3
- **Contract Version**: 1.0.0

### Governance Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Voting Period | 1,440 blocks | Approximately 10 days (assuming 10-minute blocks) |
| Quorum Requirement | 20% | Minimum participation rate for valid proposals |
| Approval Threshold | 51% | Minimum approval rate for proposal passage |
| Minimum Deposit | 1,000,000 microSTX | 1 STX equivalent |

### Proposal Types

1. **Fee Proposals** (`proposal-type-fee` = 1): Adjustments to protocol fee structures
2. **Oracle Proposals** (`proposal-type-oracle` = 2): Oracle address and parameter updates
3. **Configuration Proposals** (`proposal-type-config` = 3): General protocol configuration changes

### Default Protocol Parameters

- `protocol-fee`: 100 basis points (1%)
- `withdrawal-fee`: 50 basis points (0.5%)
- `deposit-limit`: 1,000,000,000 microSTX
- `oracle-heartbeat`: 144 blocks (approximately 1 day)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing and development)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ParamVote
```

2. Navigate to the contract directory:
```bash
cd ParamVote_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify contract compilation:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Register as a Voter

Before participating in governance, users must register their voting power:

```clarity
(contract-call? .ParamVote register-voter u1000)
```

### Create a Proposal

Create a new proposal to update a protocol parameter:

```clarity
(contract-call? .ParamVote create-proposal
    u1  ;; proposal-type (fee)
    "protocol-fee"  ;; parameter-name
    u150  ;; proposed-value (1.5% in basis points)
    u"Increase protocol fee to 1.5% to support development"  ;; description
)
```

### Cast a Vote

Vote on an active proposal:

```clarity
;; Vote in favor
(contract-call? .ParamVote cast-vote u1 true)

;; Vote against
(contract-call? .ParamVote cast-vote u1 false)
```

### Execute a Proposal

After the voting period ends, execute the proposal if it meets quorum and approval requirements:

```clarity
(contract-call? .ParamVote execute-proposal u1)
```

### Query Proposal Status

Check the current status of a proposal:

```clarity
(contract-call? .ParamVote get-proposal-status u1)
```

### Check Quorum

Verify if a proposal has reached the required quorum:

```clarity
(contract-call? .ParamVote check-quorum u1)
```

## Contract Functions Documentation

### Public Functions

#### `register-voter`
```clarity
(define-public (register-voter (voting-power uint)))
```
Registers a participant's voting power in the governance system.

**Parameters:**
- `voting-power`: The amount of voting power to register (must be > 0)

**Returns:** `(ok true)` on success

**Errors:**
- `err-invalid-parameter` (u107): If voting power is 0

---

#### `update-voting-power`
```clarity
(define-public (update-voting-power (voter principal) (new-power uint)))
```
Updates a voter's voting power. Only callable by contract owner.

**Parameters:**
- `voter`: The principal whose voting power to update
- `new-power`: The new voting power value

**Returns:** `(ok true)` on success

**Errors:**
- `err-owner-only` (u100): If caller is not contract owner

---

#### `create-proposal`
```clarity
(define-public (create-proposal
    (proposal-type uint)
    (parameter-name (string-ascii 64))
    (proposed-value uint)
    (description (string-utf8 256))))
```
Creates a new governance proposal.

**Parameters:**
- `proposal-type`: Type of proposal (1=fee, 2=oracle, 3=config)
- `parameter-name`: Name of the parameter to update
- `proposed-value`: New value for the parameter
- `description`: Human-readable description of the proposal

**Returns:** `(ok proposal-id)` with the new proposal ID

**Errors:**
- `err-unauthorized` (u108): If caller has no voting power
- `err-not-found` (u101): If parameter doesn't exist
- `err-invalid-parameter` (u107): If parameter is not updatable or proposal type is invalid

---

#### `cast-vote`
```clarity
(define-public (cast-vote (proposal-id uint) (vote-for bool)))
```
Casts a vote on an active proposal.

**Parameters:**
- `proposal-id`: The ID of the proposal to vote on
- `vote-for`: `true` to vote in favor, `false` to vote against

**Returns:** `(ok true)` on success

**Errors:**
- `err-not-found` (u101): If proposal doesn't exist
- `err-unauthorized` (u108): If voter has no voting power
- `err-already-voted` (u102): If voter has already voted on this proposal
- `err-proposal-expired` (u103): If voting period has ended
- `err-proposal-active` (u104): If voting period hasn't started

---

#### `execute-proposal`
```clarity
(define-public (execute-proposal (proposal-id uint)))
```
Executes a proposal after the voting period ends, if it meets quorum and approval requirements.

**Parameters:**
- `proposal-id`: The ID of the proposal to execute

**Returns:** `(ok { success: bool, passed: bool })` with execution result

**Errors:**
- `err-not-found` (u101): If proposal doesn't exist
- `err-proposal-active` (u104): If voting period hasn't ended
- `err-already-executed` (u106): If proposal was already executed
- `err-insufficient-votes` (u105): If quorum wasn't reached

---

#### `update-oracle-address`
```clarity
(define-public (update-oracle-address (new-oracle principal)))
```
Updates the oracle address. Only callable by contract owner.

**Parameters:**
- `new-oracle`: The new oracle principal address

**Returns:** `(ok true)` on success

**Errors:**
- `err-owner-only` (u100): If caller is not contract owner

---

### Read-Only Functions

#### `get-proposal`
```clarity
(define-read-only (get-proposal (proposal-id uint)))
```
Retrieves complete details of a proposal.

**Returns:** Proposal object or `none`

---

#### `get-vote`
```clarity
(define-read-only (get-vote (proposal-id uint) (voter principal)))
```
Retrieves vote details for a specific voter on a proposal.

**Returns:** Vote object or `none`

---

#### `get-voter-power`
```clarity
(define-read-only (get-voter-power (voter principal)))
```
Gets the voting power of a specific voter.

**Returns:** Voting power as uint (0 if not registered)

---

#### `get-parameter`
```clarity
(define-read-only (get-parameter (param-name (string-ascii 64))))
```
Retrieves current value and metadata of a protocol parameter.

**Returns:** Parameter object or `none`

---

#### `get-protocol-fee-rate`
```clarity
(define-read-only (get-protocol-fee-rate))
```
Gets the current protocol fee rate.

**Returns:** `(ok fee-rate)` in basis points

---

#### `get-oracle-address`
```clarity
(define-read-only (get-oracle-address))
```
Gets the current oracle address.

**Returns:** `(ok principal)` of oracle

---

#### `get-total-voting-power`
```clarity
(define-read-only (get-total-voting-power))
```
Gets the total registered voting power in the system.

**Returns:** `(ok total-power)` as uint

---

#### `get-proposal-count`
```clarity
(define-read-only (get-proposal-count))
```
Gets the total number of proposals created.

**Returns:** `(ok count)` as uint

---

#### `check-quorum`
```clarity
(define-read-only (check-quorum (proposal-id uint)))
```
Checks if a proposal has reached the required quorum.

**Returns:** `(ok bool)` indicating quorum status

**Errors:**
- `err-not-found` (u101): If proposal doesn't exist

---

#### `is-proposal-passing`
```clarity
(define-read-only (is-proposal-passing (proposal-id uint)))
```
Checks if a proposal is currently passing based on votes.

**Returns:** `(ok bool)` indicating if proposal would pass

**Errors:**
- `err-not-found` (u101): If proposal doesn't exist

---

#### `get-proposal-status`
```clarity
(define-read-only (get-proposal-status (proposal-id uint)))
```
Gets comprehensive status information about a proposal.

**Returns:** Status object containing:
- `active`: Whether proposal is in voting period
- `executed`: Whether proposal has been executed
- `passed`: Whether proposal passed (if executed)
- `votes-for`: Total votes in favor
- `votes-against`: Total votes against

**Errors:**
- `err-not-found` (u101): If proposal doesn't exist

---

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .ParamVote register-voter u1000)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p ./deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Review and configure mainnet settings in `settings/Mainnet.toml`

2. Audit the contract thoroughly before deployment

3. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p ./deployments/default.mainnet-plan.yaml
```

4. Verify contract on Stacks Explorer

## Security Notes

### Critical Considerations

1. **Access Control**: Only the contract owner can update voting power and oracle addresses. Ensure the owner key is properly secured.

2. **Voting Power Management**: The contract relies on external voting power registration. Integrate with a token-based system or secure distribution mechanism.

3. **Parameter Validation**: All parameter updates must pass through governance. Ensure updatable flags are correctly set.

4. **Time Assumptions**: Block times are assumed to be approximately 10 minutes. Actual block times may vary.

5. **Quorum Attacks**: With only 20% quorum, ensure sufficient participation to avoid governance capture.

6. **Front-Running**: Votes are public on-chain. Consider this in your governance design.

### Best Practices

- Always verify proposal details before voting
- Monitor proposal execution after voting periods end
- Regularly audit total voting power distribution
- Use multi-signature wallets for contract owner operations
- Test all parameter changes on testnet first
- Implement additional off-chain governance discussion processes
- Consider implementing proposal deposits to prevent spam
- Monitor for unusual voting patterns or governance attacks

### Audit Recommendations

Before mainnet deployment:
- Conduct professional smart contract audit
- Perform comprehensive testing including edge cases
- Simulate various attack vectors
- Verify all arithmetic operations for overflow/underflow
- Test with realistic voting power distributions
- Validate all access control mechanisms

## Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-found | Requested resource not found |
| u102 | err-already-voted | Voter has already cast a vote on this proposal |
| u103 | err-proposal-expired | Voting period has ended |
| u104 | err-proposal-active | Proposal is still in voting period |
| u105 | err-insufficient-votes | Proposal did not reach quorum |
| u106 | err-already-executed | Proposal has already been executed |
| u107 | err-invalid-parameter | Invalid parameter value or configuration |
| u108 | err-unauthorized | Caller lacks required authorization |

## Development

### Project Structure

```
ParamVote/
├── ParamVote_contract/
│   ├── contracts/
│   │   └── ParamVote.clar       # Main contract
│   ├── settings/
│   │   ├── Devnet.toml          # Devnet configuration
│   │   ├── Testnet.toml         # Testnet configuration
│   │   └── Mainnet.toml         # Mainnet configuration
│   ├── Clarinet.toml            # Clarinet configuration
│   └── package.json             # Node dependencies
└── README.md                    # This file
```

### Testing

To add comprehensive tests, create test files in the `tests/` directory:

```bash
mkdir tests
touch tests/ParamVote_test.ts
```

Run tests with:
```bash
clarinet test
```

## License

Please refer to the LICENSE file in the repository for licensing information.

## Contributing

Contributions are welcome! Please:
1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## Support

For issues, questions, or contributions, please open an issue in the repository.

## Changelog

### Version 1.0.0
- Initial release
- Core governance functionality
- Proposal creation and voting
- Parameter update execution
- Quorum and approval threshold mechanisms
