---
name: alchemix-v3-expert
description: Expert knowledge of Alchemix V3 self-repaying loan protocol — AlchemistV3 architecture, index-accounting for earmark/redemption distribution, MYT yield vaults, Transmuter, Position NFTs, and invariant properties. Use when auditing Alchemix V3 contracts, reviewing accounting changes, building integrations, writing invariant/fuzz tests, or reasoning about self-repaying loan mechanics. Covers the earmark→redeem lifecycle, packed epoch+index math, survival accumulators, collateralization checks, liquidation, and the Transmuter staking graph.
---

# Alchemix V3 Expert

## Protocol Overview

Alchemix V3 is a self-repaying loan protocol. Users deposit yield-bearing tokens (MYT shares) as collateral, borrow synthetic debt tokens (alAssets), and their debt is automatically repaid as yield accrues. The system distributes yield-driven debt reduction across all borrowers proportionally without requiring individual position updates on every event.

### Core Contracts

| Contract | Role |
|----------|------|
| `AlchemistV3` | Main CDP engine — deposits, borrows, earmarks, redemptions, liquidations |
| `AlchemistV3Position` (ERC-721) | NFT representing each user position (tokenId = account key) |
| `Transmuter` | Receives alAssets from users wanting to redeem for underlying; uses a StakingGraph to schedule redemptions over blocks |
| `AlchemicTokenV3` | The alAsset ERC-20 (e.g., alUSD, alETH) |
| MYT Vault (ERC-4626) | Yield-bearing vault token — `convertToAssets()` / `convertToShares()` for price |
| `AlchemistCurator` | Admin wrapper for parameter management |
| `FeeVault` | Holds underlying tokens for liquidator fee payouts when collateral is insufficient |

## Debt Lifecycle

```
deposit(MYT) → mint(alAsset) → [yield accrues] → earmark() → [Transmuter claims] → redeem() → debt reduced
```

### 1. Deposit & Borrow
- User deposits MYT shares, receives Position NFT
- Can borrow up to `collateral_value / minimumCollateralization` in alAsset debt
- `totalDebt` and `account.debt` increase; `totalSyntheticsIssued` tracks ERC-20 supply separately

### 2. Earmarking (`_earmark()`)
- Called before any state-changing operation
- Queries the Transmuter's StakingGraph for how much debt should be earmarked this block window
- Applies pending cover shares (yield that arrived at the Transmuter)
- Distributes earmark proportionally across all unearmarked debt via the **earmark index**
- Updates `cumulativeEarmarked` by the effective amount

### 3. Redemption (`redeem()`)
- Called by the Transmuter when users claim their redemption positions
- Distributes debt reduction proportionally across all earmarked debt via the **redemption index**
- Reduces `totalDebt` and `cumulativeEarmarked` by the effective amount
- Transfers MYT shares to Transmuter + protocol fee

### 4. Sync (`_sync(tokenId)`)
- Lazy per-position update — called before any position-mutating operation
- Reads global indices, computes position's share of earmarks and redemptions since last sync
- Updates `account.debt`, `account.earmarked`, `account.collateralBalance`

## Index-Accounting System

The core innovation. See `references/index-accounting.md` for full mathematical specification.

### Key Insight
Both earmark and redemption distribution use a **packed epoch+index** scheme instead of the older log2/exp2 decay math. The index is a multiplicative accumulator: each operation multiplies by a survival ratio. Positions compute their share by dividing current index by their snapshot index.

### Why It Works
Global state and per-position state use the **same rounding** from the index math. The `effectiveAmount` used to update `totalDebt` / `cumulativeEarmarked` is derived from the applied ratio, not the raw requested amount. This eliminates the drift between `sum(account.debt)` and `totalDebt`.

### Packed Format
```
_earmarkWeight  = (epoch << 129) | index     // 129-bit index, remaining bits for epoch
_redemptionWeight = (epoch << 129) | index
```

- **Index**: Q128.128 value, starts at `ONE_Q128` (1 << 128), multiplied by each survival ratio
- **Epoch**: Increments when index would reach 0 (full wipe), resets index to `ONE_Q128`
- Epoch advance means all positions from prior epoch have 0 survival

### Survival Ratio Computation
```solidity
function _redemptionSurvivalRatio(oldPacked, newPacked) → Q128.128
// If epochs differ: return 0 (full wipe)
// Otherwise: return newIndex / oldIndex
```

Same pattern for `_earmarkSurvivalRatio`.

## Account Struct

```solidity
struct Account {
    uint256 collateralBalance;           // MYT shares deposited
    uint256 debt;                        // Current debt in debt tokens
    uint256 earmarked;                   // Portion of debt earmarked for redemption
    uint256 lastAccruedEarmarkWeight;    // Packed epoch+index snapshot
    uint256 lastAccruedRedemptionWeight; // Packed epoch+index snapshot
    uint256 lastSurvivalAccumulator;     // Snapshot of global _survivalAccumulator
    uint256 lastTotalRedeemedDebt;       // For collateral debit calculation
    uint256 lastTotalRedeemedSharesOut;  // For collateral debit calculation
    uint256 lastMintBlock;               // Flash loan prevention
    uint256 lastRepayBlock;              // Flash loan prevention
    // ... mintAllowances, allowancesVersion
}
```

## Key Global State

| Variable | Purpose |
|----------|---------|
| `totalDebt` | Sum of all position debts |
| `cumulativeEarmarked` | Sum of all earmarked debt |
| `_earmarkWeight` | Packed epoch+index for earmark distribution |
| `_redemptionWeight` | Packed epoch+index for redemption distribution |
| `_survivalAccumulator` | Tracks cumulative earmark fractions for sync unwinding |
| `_mytSharesDeposited` | Total MYT shares in the system |
| `_pendingCoverShares` | Yield shares awaiting application as cover |
| `_totalRedeemedDebt` / `_totalRedeemedSharesOut` | For computing collateral debit per position |
| `totalSyntheticsIssued` | Tracks alAsset ERC-20 supply (NOT debt — debt can decrease via redemption without burning alAssets) |

## Critical Invariants

1. **Debt consistency**: `sum(account.debt_i) ≈ totalDebt` (within rounding tolerance)
2. **Earmark consistency**: `sum(account.earmarked_i) ≈ cumulativeEarmarked`
3. **Earmark ≤ Debt**: `cumulativeEarmarked ≤ totalDebt` always
4. **Per-position**: `account.earmarked ≤ account.debt`
5. **Collateral**: `sum(account.collateralBalance_i) ≤ _mytSharesDeposited`
6. **Transmuter stake**: `transmuter.totalLocked() ≤ totalSyntheticsIssued`

## Collateralization

- `minimumCollateralization` — Required ratio for borrowing (e.g., 2e18 = 200%)
- `collateralizationLowerBound` — Below this triggers liquidation eligibility
- `globalMinimumCollateralization` — System-wide cap on minimumCollateralization
- Checks use `mulDivUp` (round against the user): `required = ceil(debt * minCollat / 1e18)`

## Liquidation

Two-phase process:
1. **Force repay earmarked debt** — If this restores health, liquidator gets a repayment fee
2. **Full liquidation** — If still unhealthy, seize collateral proportional to needed debt reduction

Liquidator fees can come from surplus collateral (yield tokens) or the FeeVault (underlying tokens).

## Repayment Paths

| Method | Pays Off | Token Used |
|--------|----------|------------|
| `repay()` | All debt (earmarked first) | MYT shares |
| `burn()` | Unearmarked debt only | alAsset (burned) |
| `selfLiquidate()` | Uses own collateral | Internal |
| `redeem()` | Earmarked debt (system-wide) | Transmuter-triggered |

## Conversion Functions

```
convertYieldTokensToDebt(shares) = normalizeToDebt(vault.convertToAssets(shares))
convertDebtTokensToYield(debt) = vault.convertToShares(normalizeToUnderlying(debt))
```

`underlyingConversionFactor` bridges decimal differences between debt token and underlying.

## Common Audit Concerns

For audit-specific patterns and known issues, see `references/audit-notes.md`.

## FixedPointMath

Q128.128 operations used throughout:
- `mulQ128(a, b)` — `(a * b) >> 128` with rounding up on remainder
- `divQ128(n, d)` — `(n << 128) / d` with overflow-safe slow path
- `mulDivUp(x, y, d)` — `ceil(x * y / d)` with 512-bit intermediate

## PositionDecay (Legacy)

The `PositionDecay` library (`Log2NegFrac` / `Exp2NegFrac`) is the **old** approach using log2 weights. The `index-accounting` branch replaces this with the epoch+index scheme. The library still exists in the codebase but the `WeightIncrement` and `ScaleByWeightDelta` functions are no longer called from `AlchemistV3.sol` in the index-accounting branch.
