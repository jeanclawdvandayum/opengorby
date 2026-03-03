# Index-Accounting: Mathematical Specification

## Table of Contents
1. [Problem: Decay Math Drift](#problem)
2. [Solution: Epoch+Index Scheme](#solution)
3. [Earmark Distribution](#earmark)
4. [Redemption Distribution](#redemption)
5. [Sync Algorithm](#sync)
6. [Survival Accumulator](#accumulator)
7. [Effective Amount Pattern](#effective-amount)
8. [Edge Cases](#edge-cases)
9. [Rounding Properties](#rounding)
10. [View Function: getUnrealizedCumulativeEarmarked](#view)

---

## 1. Problem: Decay Math Drift {#problem}

The old system used `PositionDecay.WeightIncrement()` (log2-based) and `SurvivalFromWeight()` (exp2-based) to distribute earmarks and redemptions. The fundamental issue:

```
redeem(R):
  totalDebt -= R                                    // EXACT
  for each position i:
    account_i.debt -= f(R, survivalRatio_i)          // APPROXIMATE (exp2/log2)
```

The exp2/log2 approximations have ~120-bit precision, but the **survival ratio division** (`SurvivalFromWeight(new - old)`) amplifies relative error when positions have different sync histories. Result: `sum(account.debt_i)` drifts from `totalDebt` by ~0.023% per earmark/redeem cycle.

## 2. Solution: Epoch+Index Scheme {#solution}

Replace log2 weights with a **multiplicative index** that both global and per-position math read identically.

### Packed State Variable

```
_earmarkWeight = (epoch << 129) | index
_redemptionWeight = (epoch << 129) | index
```

- `index`: 129-bit Q128 value, starts at `ONE_Q128 = 1 << 128`
- `epoch`: upper bits, starts at 0

### Pack/Unpack Helpers

```solidity
uint256 private constant _REDEMPTION_INDEX_BITS = 129;
uint256 private constant _REDEMPTION_INDEX_MASK = (1 << 129) - 1;

function _redEpoch(uint256 packed) → packed >> 129
function _redIndex(uint256 packed) → packed & MASK
function _packRed(uint256 epoch, uint256 index) → (epoch << 129) | index
```

Same for earmark: `_earEpoch`, `_earIndex`, `_packEar`.

### Initialization

```solidity
_redemptionWeight = ONE_Q128;   // epoch=0, index=1.0
_earmarkWeight = ONE_Q128;      // epoch=0, index=1.0
```

## 3. Earmark Distribution {#earmark}

When `amount` of debt is earmarked from `liveUnearmarked`:

```solidity
// Step 1: Compute desired survival ratio
ratioWanted = (amount == liveUnearmarked) ? 0 
    : divQ128(liveUnearmarked - amount, liveUnearmarked);

// Step 2: Read old packed state
(oldEpoch, oldIndex) = unpack(_earmarkWeight);
// Normalize: if packed==0 → (0, ONE_Q128); if index==0 → (epoch+1, ONE_Q128)

// Step 3: Compute new index
if (ratioWanted == 0) {
    newEpoch = oldEpoch + 1;  // full earmark
    newIndex = ONE_Q128;
} else {
    newIndex = mulQ128(oldIndex, ratioWanted);
    if (newIndex == 0) { newEpoch++; newIndex = ONE_Q128; }  // underflow guard
}

// Step 4: Store
_earmarkWeight = pack(newEpoch, newIndex);

// Step 5: Derive APPLIED ratio (what positions will actually see)
ratioApplied = (newEpoch > oldEpoch) ? 0 : divQ128(newIndex, oldIndex);

// Step 6: Update globals using ratioApplied
earmarkedFraction = ONE_Q128 - ratioApplied;
_survivalAccumulator += mulQ128(oldIndex, earmarkedFraction);
newUnearmarked = mulQ128(liveUnearmarked, ratioApplied);
effectiveEarmarked = liveUnearmarked - newUnearmarked;
cumulativeEarmarked += effectiveEarmarked;
```

**Key**: `effectiveEarmarked` may differ from `amount` by rounding. Global state uses `effectiveEarmarked`, ensuring consistency with what positions compute.

## 4. Redemption Distribution {#redemption}

When `amount` is redeemed from `liveEarmarked`:

```solidity
ratioWanted = (amount == liveEarmarked) ? 0 
    : divQ128(liveEarmarked - amount, liveEarmarked);

// Same epoch+index update pattern as earmark...
_redemptionWeight = pack(newEpoch, newIndex);
ratioApplied = (newEpoch > oldEpoch) ? 0 : divQ128(newIndex, oldIndex);

// Apply survival to accumulator
_survivalAccumulator = mulQ128(_survivalAccumulator, ratioApplied);

// Derive effective amount
remainingEarmarked = mulQ128(liveEarmarked, ratioApplied);
effectiveRedeemed = liveEarmarked - remainingEarmarked;

cumulativeEarmarked = remainingEarmarked;
totalDebt -= effectiveRedeemed;
```

Again, `effectiveRedeemed` (not raw `amount`) drives all downstream accounting.

## 5. Sync Algorithm {#sync}

`_sync(tokenId)` updates a position to the current global state. The key computation:

### Step A: Redemption survival since last sync
```
survivalRatio = _redemptionSurvivalRatio(
    account.lastAccruedRedemptionWeight, _redemptionWeight
)
```

### Step B: Earmark survival since last sync
```
unearmarkSurvivalRatio = _earmarkSurvivalRatio(
    account.lastAccruedEarmarkWeight, _earmarkWeight
)
userExposure = account.debt - account.earmarked   // unearmarked portion
unearmarkedRemaining = mulQ128(userExposure, unearmarkSurvivalRatio)
earmarkRaw = userExposure - unearmarkedRemaining  // newly earmarked
```

### Step C: Redemption of earmarked debt
Uses the survival accumulator difference to determine what fraction of earmarked debt was redeemed:

```
earmarkSurvival = _earIndex(account.lastAccruedEarmarkWeight)  // old index
decayedRedeemed = mulQ128(account.lastSurvivalAccumulator, survivalRatio)
survivalDiff = _survivalAccumulator - decayedRedeemed
if (survivalDiff > earmarkSurvival) survivalDiff = earmarkSurvival  // clamp

unredeemedRatio = divQ128(survivalDiff, earmarkSurvival)
earmarkedUnredeemed = mulQ128(userExposure, unredeemedRatio)
if (earmarkedUnredeemed > earmarkRaw) earmarkedUnredeemed = earmarkRaw
```

### Step D: Compute total redeemed
```
exposureSurvival = mulQ128(account.earmarked, survivalRatio)  // old earmarks surviving
redeemedFromEarmarked = earmarkRaw - earmarkedUnredeemed
redeemedTotal = (account.earmarked - exposureSurvival) + redeemedFromEarmarked
```

### Step E: Collateral debit
```
globalDebtDelta = _totalRedeemedDebt - account.lastTotalRedeemedDebt
globalSharesDelta = _totalRedeemedSharesOut - account.lastTotalRedeemedSharesOut
sharesToDebit = mulDivUp(redeemedTotal, globalSharesDelta, globalDebtDelta)
account.collateralBalance -= sharesToDebit
```

### Step F: Update account
```
account.earmarked = exposureSurvival + earmarkedUnredeemed
account.debt -= redeemedTotal
account.lastAccruedEarmarkWeight = _earmarkWeight
account.lastAccruedRedemptionWeight = _redemptionWeight
account.lastSurvivalAccumulator = _survivalAccumulator
```

## 6. Survival Accumulator {#accumulator}

`_survivalAccumulator` is a running sum that tracks how much earmarking has occurred, decayed by redemptions. It enables positions to compute their redeemed debt without iterating over historical events.

**On earmark**: `_survivalAccumulator += mulQ128(oldIndex, earmarkedFraction)`
**On redeem**: `_survivalAccumulator = mulQ128(_survivalAccumulator, ratioApplied)`

Positions unwind this by comparing their snapshot against the current value, scaled by their earmark index.

## 7. Effective Amount Pattern {#effective-amount}

The critical invariant-preserving pattern:

```
// DON'T: use raw amount for globals, index-derived amount for positions
totalDebt -= amount;                    // ❌ creates drift

// DO: derive effective amount from applied ratio, use everywhere  
ratioApplied = divQ128(newIndex, oldIndex);
remaining = mulQ128(total, ratioApplied);
effective = total - remaining;
totalDebt -= effective;                 // ✅ same rounding as positions see
```

## 8. Edge Cases {#edge-cases}

### Full wipe (100% earmark or 100% redemption)
- `ratioWanted = 0` → epoch increments, index resets to `ONE_Q128`
- `ratioApplied = 0` → all debt in that category is wiped

### Index underflow to zero
- If `mulQ128(oldIndex, ratio)` rounds to 0 → epoch increments, index resets
- Prevents stuck-at-zero index from blocking future operations

### Uninitialized packed state (value = 0)
- Treated as `(epoch=0, index=ONE_Q128)` — identity state

### survivalDiff clamping
- `if (survivalDiff > earmarkSurvival) survivalDiff = earmarkSurvival`
- Prevents unredeemedRatio from exceeding 1.0, which would mean more debt survives than was earmarked

## 9. Rounding Properties {#rounding}

### mulQ128 — rounds UP
After `(a * b) >> 128`, if any low bits were lost, adds 1.

### divQ128 — rounds DOWN (floor division)
Standard `(n << 128) / d`.

### Implications for accounting
- `ratioApplied = divQ128(newIndex, oldIndex)` — floors the survival ratio
- `remaining = mulQ128(total, ratioApplied)` — rounds up the surviving amount
- `effective = total - remaining` — therefore `effective` is a lower bound
- Global state uses this same `effective` value → consistent with positions

### mulDivUp for collateralization
Collateral required is `ceil(debt * minimumCollateralization / 1e18)`. Rounding up protects the protocol — users cannot borrow an extra wei by rounding tricks.

## 10. View Function: getUnrealizedCumulativeEarmarked {#view}

Pure view function that simulates what `_earmark()` would produce if called now. Mirrors the exact same packed-index logic but reads from storage without modifying it. Used by the invariant test `invariantConsistentDebtAndEarmark()` to compare `sum(earmarked_i)` against the global expected earmarked.
