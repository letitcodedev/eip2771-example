# EIP-2771 Meta Transactions Demo

> Gasless transactions for ERC20 & ERC721 tokens

## What is EIP-2771? 🤔

EIP-2771 enables **gasless transactions** - users can interact with smart contracts without paying gas fees. A trusted **relayer** pays the gas on their behalf.

### The Problem 😩
```
Normal Transaction:
┌────────┐                      ┌──────────┐
│  User  │ ──── pays gas ────▶  │ Contract │
└────────┘                      └──────────┘
    💸 User needs ETH for gas!
```

### The Solution 🎉
```
Meta Transaction (EIP-2771):
┌────────┐  1. sign   ┌─────────┐  2. relay  ┌───────────┐  3. call  ┌──────────┐
│  User  │ ────────▶  │ Relayer │ ─────────▶ │ Forwarder │ ────────▶ │ Contract │
└────────┘  (free!)   └─────────┘  (pays $)  └───────────┘           └──────────┘
    ✅ User signs for free         💸 Relayer pays gas
```

## How Does It Work? 🔧

```
                    ┌──────────────────────────────────────────┐
                    │           Forwarder Contract             │
                    │  1. Verify user's signature              │
                    │  2. Append user address to calldata      │
                    │  3. Call target contract                 │
                    └──────────────────────────────────────────┘
                                      │
                                      ▼
                    ┌──────────────────────────────────────────┐
                    │           Target Contract                │
                    │  _msgSender() extracts real user from    │
                    │  the last 20 bytes of calldata           │
                    │                                          │
                    │  calldata = [original_data | user_addr]  │
                    │                              └─ 20 bytes │
                    └──────────────────────────────────────────┘
```

## Quick Start 🚀

```bash
# Install dependencies
pnpm install

# Compile contracts
pnpm compile

# Run tests
pnpm test
```

## Project Structure 📁

```
contracts/
├── Forwarder.sol      # Trusted forwarder (verifies & relays)
├── ERC2771Context.sol # Base contract (_msgSender magic)
├── GaslessToken.sol   # ERC20 with meta-tx support
└── GaslessNFT.sol     # ERC721 with meta-tx support
```

## Key Concepts 📚

### 1. Trusted Forwarder
The forwarder verifies the user's signature and forwards the call:
```solidity
// Append original sender to calldata
(success, result) = target.call(abi.encodePacked(data, originalSender));
```

### 2. ERC2771Context
Target contracts extract the real sender:
```solidity
function _msgSender() internal view returns (address sender) {
    if (msg.sender == trustedForwarder) {
        // Extract from last 20 bytes of calldata
        assembly {
            sender := shr(96, calldataload(sub(calldatasize(), 20)))
        }
    } else {
        sender = msg.sender;
    }
}
```

### 3. Usage in Tokens
Replace `msg.sender` with `_msgSender()`:
```solidity
function transfer(address to, uint256 amount) public returns (bool) {
    address owner = _msgSender();  // 👈 Works for both direct & meta-tx
    _transfer(owner, to, amount);
    return true;
}
```

## Test Output Example ✅

```
  EIP-2771 Meta Transactions
    ERC20 Gasless Transfer
      ✓ User can transfer tokens without paying gas
      ✓ Rejects invalid signatures
    ERC721 Gasless Mint & Transfer
      ✓ User can mint NFT without paying gas
      ✓ User can transfer NFT without paying gas
    Replay Protection
      ✓ Cannot replay the same transaction
```

## Why EIP-2771? 💡

| Benefit | Description |
|---------|-------------|
| 🆓 Gasless UX | Users don't need ETH to use your dApp |
| 🔐 Secure | Cryptographic signatures prevent forgery |
| 🔄 Replay-safe | Nonces prevent transaction replay |
| 🔌 Standard | Widely adopted (OpenZeppelin, GSN) |

## Real World Use Cases 🌍

- **Onboarding**: New users can try your dApp without buying ETH
- **Gaming**: Players focus on gaming, not gas fees
- **NFT minting**: Gasless mints for better UX
- **DAO voting**: Vote without ETH in wallet

---

Made with ❤️ to demystify EIP-2771
