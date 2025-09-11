# Knowledge Bounty System 💰🧠

A decentralized knowledge marketplace on Stacks blockchain where users can create bounties for questions and earn STX tokens for providing the best answers and tutorials.

## 🚀 Features

- 💡 **Create Bounties**: Post questions with STX rewards
- 📝 **Submit Answers**: Provide tutorials and solutions  
- 🗳️ **Community Voting**: Vote on best answers
- 🏆 **Auto Rewards**: Winners get STX tokens automatically
- 📊 **User Stats**: Track contributions and earnings
- ⏰ **Time-Limited**: Bounties expire after set duration

## 🛠️ Contract Functions

### Public Functions

#### `create-bounty`
Create a new bounty with STX reward
```clarity
(contract-call? .Knowledge-Bounty-System create-bounty 
  "How to deploy Clarity contracts?" 
  "Need step-by-step tutorial" 
  u1000000 
  u1000)
```

#### `submit-answer`
Submit an answer to earn the bounty
```clarity
(contract-call? .Knowledge-Bounty-System submit-answer 
  u1 
  "Here's how to deploy: 1. Install Clarinet 2. Run clarinet deploy...")
```

#### `vote-answer`
Vote for the best answer
```clarity
(contract-call? .Knowledge-Bounty-System vote-answer u1)
```

#### `finalize-bounty`
Distribute rewards after expiry (anyone can call)
```clarity
(contract-call? .Knowledge-Bounty-System finalize-bounty u1)
```

### Read-Only Functions

#### `get-bounty`
Get bounty details
```clarity
(contract-call? .Knowledge-Bounty-System get-bounty u1)
```

#### `get-answer` 
Get answer details
```clarity
(contract-call? .Knowledge-Bounty-System get-answer u1)
```

#### `get-user-stats`
Get user statistics
```clarity
(contract-call? .Knowledge-Bounty-System get-user-stats 'SP1234...)
```

## 🎯 Usage Flow

1. **Create Bounty** 📋
   - Specify question, description, reward amount, and duration
   - STX tokens are locked in contract

2. **Submit Answers** ✍️
   - Community members provide solutions
   - Each user can submit one answer per bounty

3. **Vote on Answers** 🗳️
   - Community votes for best answers
   - Cannot vote for your own answer

4. **Claim Rewards** 💎
   - After expiry, anyone can finalize the bounty
   - Highest voted answer wins all STX
   - No answers = refund to creator

## 📈 User Stats Tracking

The contract tracks:
- 📊 Bounties created
- ✅ Answers submitted  
- 🏅 Bounties won
- 💰 Total STX earned

## 🔧 Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- Node.js & npm

### Setup
```bash
clarinet new knowledge-bounty
cd knowledge-bounty
# Copy contract files
clarinet check
clarinet test
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## 📝 Contract Details

- **Network**: Stacks Blockchain
- **Language**: Clarity
- **Token**: STX (native Stacks token)
- **Max Title**: 100 characters
- **Max Description**: 500 characters  
- **Max Answer**: 1000 characters

## ⚠️ Important Notes

- Bounties expire after specified block duration
- STX tokens are locked until bounty finalization
- Winners are determined by community votes
- No votes = creator gets refunded
- One answer per user per bounty

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Add tests for new features
4. Submit pull request

## 📄 License

MIT License - see LICENSE file for details

---

Built with ❤️ on Stacks Blockchain 🚀
