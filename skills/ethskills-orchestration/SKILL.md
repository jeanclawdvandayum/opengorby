---
name: ethskills-orchestration
description: How an AI agent plans, builds, and deploys a complete Ethereum dApp. The three-phase build system for Scaffold-ETH 2 projects. Use when building a full application on Ethereum — from contracts to frontend to production deployment on IPFS.
metadata:
  source: "https://ethskills.com/orchestration/SKILL.md"
---

# dApp Orchestration

## The Three-Phase Build System

| Phase | Environment | What Happens |
|-------|-------------|-------------|
| **Phase 1** | Local fork | Contracts + UI on localhost. Iterate fast. |
| **Phase 2** | Live network + local UI | Deploy contracts to mainnet/L2. Test with real state. |
| **Phase 3** | Production | Deploy frontend to IPFS/Vercel. Final QA. |

## Phase 1: Scaffold (Local)

```bash
npx create-eth@latest my-dapp
cd my-dapp && yarn install
yarn chain          # Terminal 1: local node
yarn deploy         # Terminal 2: deploy contracts
yarn start          # Terminal 3: Next.js at localhost:3000
```

**USE SCAFFOLD HOOKS, NOT RAW WAGMI:**
- `useScaffoldReadContract` for reads
- `useScaffoldWriteContract` for writes
- `useScaffoldEventHistory` for events

### The Three-Button Flow (MANDATORY)
1. **Switch Network** (if wrong chain)
2. **Approve Token** (if allowance insufficient)
3. **Execute Action** (only after 1 & 2 satisfied)

Never show Approve and Execute simultaneously.

## Phase 2: Live Contracts + Local UI

1. Update `scaffold.config.ts`: `targetNetworks: [mainnet]`
2. Fund deployer: `yarn generate` → `yarn account` → send real ETH
3. Deploy: `yarn deploy --network mainnet`
4. Verify: `yarn verify --network mainnet`
5. Test with real wallet, small amounts

## Phase 3: Production Deploy

**IPFS:** `yarn ipfs`
**Vercel:** `cd packages/nextjs && vercel`

### Pre-deploy Checklist
- `onlyLocalBurnerWallet: true` (CRITICAL)
- Update metadata (title, description, OG image)
- No console errors, mobile responsive

## AI Agent Commerce: End-to-End Flow (ERC-8004 + x402)

```
1. DISCOVER — Agent queries ERC-8004 IdentityRegistry
2. TRUST — Agent checks ReputationRegistry
3. CALL — Agent sends HTTP GET → receives 402
4. PAY — Agent signs EIP-3009 payment via x402
5. RECEIVE — Server returns 200 OK + data
6. RATE — Agent posts feedback to ReputationRegistry
```

## Resources

- **SE2 Docs:** https://docs.scaffoldeth.io/
- **UI Components:** https://ui.scaffoldeth.io/
- **SpeedRunEthereum:** https://speedrunethereum.com/
