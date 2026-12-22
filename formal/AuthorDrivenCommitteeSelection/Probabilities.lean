import AuthorDrivenCommitteeSelection.Basic
import Mathlib.Analysis.Complex.Exponential

/-!
# Selection probabilities, number of candidates, and seats

The NDP's probability formulas, as formulas. Probability itself is not modelled, and these
real-valued probabilities are not linked to the whole-number thresholds `select` uses.
-/

namespace AuthorDrivenCommitteeSelection

/-! ## Selection Probabilities -/

/-- M-23. The selection probability `pᵢ = 1 − exp(−λ · stake(i) / stakeₘᵢₙ)`. -/
noncomputable def M23_selectionProbability (lam stakeMin stake : ℝ) : ℝ :=
  1 - Real.exp (-lam * (stake / stakeMin))

/-- M-24. The minimum stake among eligible nodes. -/
def stakeMin (s : Snapshot) : Nat :=
  ((s.eligible.map s.stake).min?).getD 0

/-- M-24. Twice the midpoint of the admissible sizes: smallest plus largest. -/
def midpointTimesTwo (sizes : List Nat) : Nat :=
  sizes.min?.getD 0 + sizes.max?.getD 0

/-- M-24. `lam` is calibrated when the probabilities add up to `mid`. -/
def M24_Calibrated (lam stakeMin : ℝ) (stakes : List ℝ) (mid : ℝ) : Prop :=
  (stakes.map (M23_selectionProbability lam stakeMin)).sum = mid

/-- Assumption. There are more eligible nodes than the midpoint of the admissible sizes. -/
def EnoughNodes (s : Snapshot) (rp : RoleParams) : Prop :=
  midpointTimesTwo rp.sizes < 2 * s.eligible.length

/-- M-24. A calibrated `λ` exists. Assumes `EnoughNodes` and positive stakes. -/
def M24_CalibrationExists (s : Snapshot) (rp : RoleParams) : Prop :=
  EnoughNodes s rp → (∀ i ∈ s.eligible, 0 < s.stake i) → 0 < midpointTimesTwo rp.sizes →
    ∃ lam : ℝ, 0 < lam ∧
      M24_Calibrated lam (stakeMin s) (s.eligible.map fun i => (s.stake i : ℝ))
        ((midpointTimesTwo rp.sizes : ℝ) / 2)

/-- M-25. The splitting identity: the parts together are selected as often as the whole. -/
def M25_SplittingIdentity : Prop :=
  ∀ (lam stakeMin : ℝ) (parts : List ℝ),
    1 - (parts.map fun s => Real.exp (-lam * (s / stakeMin))).prod
      = M23_selectionProbability lam stakeMin parts.sum

/-- M-26. Splitting a stake in two strictly raises the sum of probabilities. -/
def M26_SplitGainsExpectedSeats : Prop :=
  ∀ (lam stakeMin a b : ℝ), 0 < lam → 0 < stakeMin → 0 < a → 0 < b →
    M23_selectionProbability lam stakeMin (a + b)
      < M23_selectionProbability lam stakeMin a + M23_selectionProbability lam stakeMin b

/-- M-27. More stake gives a strictly larger probability. -/
def M27_GrowsWithStake : Prop :=
  ∀ (lam stakeMin s s' : ℝ), 0 < lam → 0 < stakeMin → s < s' →
    M23_selectionProbability lam stakeMin s < M23_selectionProbability lam stakeMin s'

/-- M-28. The probability stays below 1. -/
def M28_BelowOne : Prop :=
  ∀ (lam stakeMin s : ℝ), M23_selectionProbability lam stakeMin s < 1

/-- M-30. The formula does not depend on the unit of stake. -/
def M30_UnitIndependent : Prop :=
  ∀ (lam stakeMin s c : ℝ), c ≠ 0 →
    M23_selectionProbability lam (c * stakeMin) (c * s) = M23_selectionProbability lam stakeMin s

/-! ## Physical or Virtual Seats -/

/-- M-73. The probabilities add up to at most `λ · stake / stakeₘᵢₙ`. -/
def M73_SeatBound : Prop :=
  ∀ (lam stakeMin : ℝ) (parts : List ℝ),
    (parts.map (M23_selectionProbability lam stakeMin)).sum ≤ lam * (parts.sum / stakeMin)

/-- M-74. With a cap of `k` seats, `t + 1` seats take `⌈(t + 1)/k⌉` nodes. -/
def M74_CapBound : Prop :=
  ∀ (t k : Nat) (seats : List Nat), 0 < k → (∀ s ∈ seats, s ≤ k) → t + 1 ≤ seats.sum →
    (t + 1 + (k - 1)) / k ≤ seats.length

/-! ## Number of Candidates -/

/-- M-57. The chance of needing more than `R` candidates, `(1 − q)^R`, as a formula. -/
def M57_tailProbability (q : ℚ) (R : ℕ) : ℚ :=
  (1 - q) ^ R

end AuthorDrivenCommitteeSelection
