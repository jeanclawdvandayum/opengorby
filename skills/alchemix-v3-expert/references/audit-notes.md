# Alchemix V3 Audit Notes & Known Issues

## Table of Contents
1. [Completed Audits](#completed)
2. [Key Findings History](#findings)
3. [Accounting Pitfalls](#pitfalls)
4. [Common Audit Targets](#targets)
5. [Testing Patterns](#testing)

---

## 1. Completed Audits {#completed}

### Audit 1: `updateable_nft_generation` branch @ `0a61308`
- **Tally**: 0 Critical, 0 High, 0 Medium, 3 Low, 12 Info
- **Key finding**: AlchemistCurator `acceptAdminOwnership()` uses `onlyAdmin` instead of checking `pendingAdmin`

### Audit 2: `invariants` branch @ `550c094`
- **Tally**: 0 Critical, 0 High, 1 Medium, 1 Low, 2 Info
- **Key finding (M-01)**: Decay math drift in PositionDecay causes `sum(account.debt) > totalDebt` after earmark/redeem cycles
- **Root cause**: `redeem()` reduces `totalDebt` exactly; `_sync()` reduces each `account.debt` via survival ratio approximation; sum of approximations < actual reduction
- **Resolution**: Replaced with index-accounting (this skill documents the fix)

## 2. Key Findings History {#findings}

### RETRACTED: `selfLiquidate()` totalSyntheticsIssued
Initial audit flagged that `selfLiquidate()` doesn't update `totalSyntheticsIssued`. This was CORRECT behavior:
- `totalSyntheticsIssued` tracks ERC-20 supply, not debt
- No alAssets are minted or burned in selfLiquidate
- The cover mechanism in the Transmuter handles the gap
- Proposed fix would have BROKEN `createRedemption` caps

**Lesson**: Always trace what a variable ACTUALLY represents before claiming invariant violation.

### Decay Math Drift (M-01, later fixed)
- ~0.023% drift per earmark/redeem cycle, accumulating over time
- Conservative direction (positions appear more indebted than they are)
- NOT exploitable for fund extraction
- Fixed by index-accounting branch

## 3. Accounting Pitfalls {#pitfalls}

### totalSyntheticsIssued vs totalDebt
These are DIFFERENT values:
- `totalSyntheticsIssued`: Tracks ERC-20 supply of alAssets. Increases on `mint()`, decreases on `burn()` and `reduceSyntheticsIssued()` (called by Transmuter on claim)
- `totalDebt`: Tracks actual debt obligation. Increases on `mint()`, decreases on `redeem()`, `repay()`, `burn()`, `_subDebt()` during liquidation
- After a redemption cycle: `totalDebt` decreases but `totalSyntheticsIssued` stays the same until the Transmuter position is claimed

### cumulativeEarmarked clamping
In `_subDebt()`: `if (cumulativeEarmarked > totalDebt) cumulativeEarmarked = totalDebt`
This prevents underflow from rounding when debt is fully repaid.

### Effective vs Raw amounts
The index-accounting system may produce an `effectiveAmount` slightly different from the requested `amount`. Always use `effective` for downstream accounting. Watch for:
- `effectiveRedeemed` in `redeem()` — used for `totalDebt`, collateral, fees, events
- `effectiveEarmarked` in `_earmark()` — used for `cumulativeEarmarked`

### Flash loan prevention
- Cannot `repay()` / `burn()` on the same block as `mint()` (`lastMintBlock`)
- Cannot `mint()` on the same block as `repay()` (`lastRepayBlock`)

## 4. Common Audit Targets {#targets}

### Access Control
- `onlyAdmin` modifier gates all parameter changes
- `onlyTransmuter` gates `redeem()`, `reduceSyntheticsIssued()`, `setTransmuterTokenBalance()`
- `onlyAdminOrGuardian` for pause functions
- Position ownership checked via NFT `ownerOf(tokenId)`
- `acceptAdmin()` should check `msg.sender == pendingAdmin` (NOT `onlyAdmin`)

### Rounding Direction
- Collateralization checks: `mulDivUp` (rounds against user → protocol-favorable)
- Collateral debit in sync: `mulDivUp` for `sharesToDebit` (rounds against user)
- Q128 survival ratios: `divQ128` floors, `mulQ128` rounds up
- Net direction: users may owe slightly more than the mathematical ideal

### Reentrancy Surface
- Token transfers happen AFTER state updates (checks-effects-interactions)
- `_forceRepay` transfers to Transmuter and fee receiver after state changes
- No reentrancy guard — relies on CEI pattern
- Key: MYT is a trusted ERC-4626 vault, alAsset is trusted ERC-20

### Integer Overflow/Underflow
- Q128 operations in unchecked blocks within FixedPointMath
- Epoch bits + index bits must fit in uint256 (129 + remaining = safe)
- `mulQ128` uses assembly for 512-bit product
- `divQ128` has a slow path for numerators > 2^128

### View vs State Consistency
- `_calculateUnrealizedDebt()` simulates earmark + sync in view context
- Must mirror the exact same logic as `_earmark()` + `_sync()`
- `getUnrealizedCumulativeEarmarked()` must mirror `_earmark()`
- Discrepancies between view and state functions = bug

## 5. Testing Patterns {#testing}

### Invariant Testing with Forge
```toml
[invariant]
runs = 1000
depth = 50
```

Key invariant: `invariantConsistentDebtAndEarmark` — sums all position debts/earmarks and compares to globals.

### Handler Pattern
8 target senders, handlers for: deposit, withdraw, borrow, repay, burn, transmuter-stake, transmuter-claim, mine (block advance).

Each handler calls `_checkDebtInvariant()` after the operation for early failure detection.

### Debugging Cached Failures
Forge caches invariant test failures in `cache/invariant/failures/`. When re-running after code changes:
```bash
rm -rf cache/invariant/failures/
```
Without this, Forge replays the old failure sequence which may no longer be valid.

### Tolerance Calculation
```solidity
uint256 cf = alchemist.underlyingConversionFactor();
uint256 tol = max(1e12, cf * max(active, 1));
```
Tolerance scales with conversion factor and number of active positions. For 18→6 decimal conversion (USDC), `cf = 1e12`, so tolerance = `1e12 * numPositions`.
