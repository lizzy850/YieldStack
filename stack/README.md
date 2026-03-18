
## `README.md`

#  YieldStack

> **Decentralized STX savings vault with auto-compounding Stacking rewards — built on the Stacks blockchain.**

YieldStack lets users deposit STX into a shared vault and passively earn yield from Stacking rewards. Share-based accounting ensures every depositor earns proportionally, and rewards are distributed automatically by increasing the share price rather than minting new tokens.

---

###  How It Works
```
User Deposits STX
      │
      ▼
Shares Minted (proportional to pool)
      │
      ▼
Owner Stacks pooled STX → earns BTC-backed rewards
      │
      ▼
Rewards injected via add-yield()
      │
      ▼
Share price increases (no new shares minted)
      │
      ▼
User withdraws → gets back STX + yield
```

**Share-Based Accounting**

| Action | Effect |
|--------|--------|
| First deposit | Shares minted 1:1 with microSTX |
| Subsequent deposits | Shares minted proportional to current pool |
| `add-yield` | Total STX in pool increases, shares unchanged → price goes up |
| Withdraw | Shares burned, user receives proportional STX |

---

###  Project Structure
```
yieldstack/
├── contracts/
│   └── yield-stack.clar
├── tests/
│   └── yield-stack_test.ts
├── Clarinet.toml
└── README.md
# Install Clarinet (macOS)
brew install clarinet

# Clone repo
git clone https://github.com/lizzy850/YieldStack.git
cd yieldstack

# Check contract
clarinet check

# Run tests
clarinet test

# Launch REPL
clarinet console