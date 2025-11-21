# QuestChain Smart Contract

A decentralized gaming platform built on the Stacks blockchain where quest-givers create challenges and adventurers earn rewards by completing them.

## Overview

QuestChain enables a trustless marketplace for task completion. Quest-givers post challenges with locked STX rewards, adventurers submit proof of completion, and quest-givers verify and release funds. The contract automatically handles fund escrow, verification workflows, and treasury taxes.

## Features

- **Quest Creation**: Anyone can post quests with STX bounties that are automatically escrowed
- **Completion Submission**: Adventurers submit proof-of-completion with cryptographic hashes
- **Verification System**: Quest-givers verify completions and trigger automatic fund distribution
- **Treasury Tax**: Configurable platform fee (default 5%) sent to contract master
- **Quest Abandonment**: Quest-givers can cancel open quests and receive refunds
- **State Tracking**: Comprehensive status management for quests and completions

## Contract Architecture

### Data Structures

**Quests Map**
```clarity
{
  quest-giver: principal,
  quest-name: (string-ascii 100),
  objectives: (string-utf8 500),
  treasure-amount: uint,
  quest-state: (string-ascii 20),  // "open", "completed", "cancelled"
  champion: (optional principal),
  posted-at: uint
}
```

**Completions Map**
```clarity
{
  quest-id: uint,
  adventurer: principal,
  proof-hash: (string-ascii 64),
  completion-notes: (string-utf8 300),
  completed-at: uint,
  quest-state: (string-ascii 20)  // "pending", "accepted"
}
```

### Error Codes

- `u100` - Master-only operation
- `u101` - Resource not found
- `u102` - Resource already exists
- `u103` - Unauthorized access
- `u104` - Invalid amount
- `u105` - Already claimed
- `u106` - Insufficient funds
- `u107` - Invalid status

## Public Functions

### `post-quest`

Creates a new quest with escrowed STX bounty.

```clarity
(post-quest 
  (quest-name (string-ascii 100))
  (objectives (string-utf8 500))
  (treasure-amount uint))
```

**Parameters:**
- `quest-name`: Short title for the quest
- `objectives`: Detailed description of what needs to be accomplished
- `treasure-amount`: STX bounty (must be > 0)

**Returns:** Quest ID

**Example:**
```clarity
(contract-call? .questchain post-quest 
  "Dragon Slayer" 
  u"Defeat the dragon in the northern mountains and bring back proof"
  u1000000)
```

### `submit-completion`

Adventurers submit proof that they've completed a quest.

```clarity
(submit-completion
  (quest-id uint)
  (proof-hash (string-ascii 64))
  (completion-notes (string-utf8 300)))
```

**Parameters:**
- `quest-id`: ID of the quest being completed
- `proof-hash`: Cryptographic hash of completion evidence
- `completion-notes`: Description of how the quest was completed

**Returns:** Completion ID

### `verify-completion`

Quest-giver approves a completion and releases funds.

```clarity
(verify-completion
  (quest-id uint)
  (completion-id uint))
```

**Parameters:**
- `quest-id`: ID of the quest
- `completion-id`: ID of the completion to verify

**Effects:**
- Marks quest as "completed"
- Marks completion as "accepted"
- Transfers (treasure - tax) to adventurer
- Transfers tax to contract master

### `abandon-quest`

Quest-giver cancels an open quest and receives a full refund.

```clarity
(abandon-quest (quest-id uint))
```

**Requirements:**
- Only quest-giver can abandon
- Quest must be in "open" state

### `set-treasury-tax`

Contract master updates the platform fee percentage.

```clarity
(set-treasury-tax (new-tax uint))
```

**Requirements:**
- Only contract master can call
- Tax must be ≤ 20%

## Read-Only Functions

### `get-quest`
Returns quest details for a given quest ID.

### `get-completion`
Returns completion details for a given completion ID.

### `get-treasury-tax`
Returns current treasury tax percentage.

### `get-quest-count`
Returns total number of quests created.

### `get-completion-count`
Returns total number of completions submitted.

### `is-completion-for-quest`
Checks if a completion is associated with a specific quest.

## Usage Workflow

### For Quest-Givers

1. **Post a Quest**: Call `post-quest` with quest details and STX bounty
2. **Wait for Submissions**: Adventurers will submit completions
3. **Verify Completion**: Review submissions and call `verify-completion` to release funds
4. **Or Abandon**: Call `abandon-quest` if you need to cancel

### For Adventurers

1. **Browse Quests**: Use read-only functions to find open quests
2. **Complete Quest**: Perform the required tasks off-chain
3. **Submit Proof**: Call `submit-completion` with proof hash and notes
4. **Receive Reward**: Funds automatically transfer upon verification

## Security Considerations

**Fund Escrow**: All quest bounties are immediately transferred to the contract upon quest creation, ensuring funds are available for verified completions.

**Access Control**: Only quest-givers can verify their own quests or abandon them. Only the contract master can modify treasury tax.

**State Validation**: All state transitions are validated. Quests must be "open" to accept completions or be abandoned. Completions can only be verified once.

**Proof Hashing**: Adventurers should store completion evidence off-chain and submit cryptographic hashes to prove authenticity without bloating blockchain storage.

## Economic Model

The treasury tax creates sustainability for platform development and maintenance. Default 5% fee strikes a balance between platform incentives and adventurer rewards.

**Example:**
- Quest bounty: 1,000,000 microSTX (1 STX)
- Treasury tax (5%): 50,000 microSTX
- Adventurer receives: 950,000 microSTX

## Best Practices

**For Quest-Givers:**
- Write clear, measurable objectives
- Set fair bounties relative to quest difficulty
- Verify completions promptly to maintain platform reputation
- Only abandon quests if absolutely necessary

**For Adventurers:**
- Document your completion process thoroughly
- Generate strong proof hashes (SHA-256 recommended)
- Include detailed completion notes
- Submit completions for review promptly

**Proof Hash Generation:**
```javascript
// Off-chain: Generate proof hash
const crypto = require('crypto');
const evidence = JSON.stringify({
  screenshots: ['url1', 'url2'],
  timestamp: Date.now(),
  metadata: {...}
});
const proofHash = crypto.createHash('sha256').update(evidence).digest('hex');
```

## Development Setup

1. Install [Clarinet](https://github.com/hirosystems/clarinet)
2. Clone this repository
3. Run tests: `clarinet test`
4. Deploy to testnet: `clarinet deploy --testnet`

## Future Enhancements

- Multi-completion quests (first N adventurers win)
- Reputation system for quest-givers and adventurers
- Dispute resolution mechanism
- Quest categories and tagging
- Time-limited quests with automatic cancellation
- Partial completion milestones