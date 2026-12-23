import Mathlib.Data.List.Sort

/-!
# Shared words

Roles, node ids, committees, the registry snapshot, a role's requirements and the feasibility
check. `README.md` explains each item and the labels `M-xx`.
-/

namespace AuthorDrivenCommitteeSelection

/-- M-07. The two roles: Watchers and Holders. -/
inductive Role where
  | W
  | H
  deriving DecidableEq, Repr

/-- A node id, as a natural number. -/
abbrev NodeId := Nat

/-- M-10. A committee: an ordered list of node ids. -/
abbrev Committee := List NodeId

/-- M-10. The member at position `j`, counted from 1. -/
def M10_memberAt (C : Committee) : Nat → Option NodeId
  | 0 => none
  | j + 1 => C[j]?

/-- M-20. The registry snapshot: the eligible node ids and each node's stake. -/
structure Snapshot where
  eligible : List NodeId
  stake : NodeId → Nat

/-- M-20. The snapshot lists the eligible ids in strictly ascending order. -/
def M20_SnapshotWellFormed (s : Snapshot) : Prop :=
  s.eligible.Pairwise (· < ·)

/-- M-11. The stake of a list of nodes: the sum of their stakes. -/
def M11_stakeOf (s : Snapshot) (U : List NodeId) : Nat :=
  (U.map s.stake).sum

/-- M-16, M-18. One role's requirements: admissible sizes, minimum stake, thresholds `pᵢ`. -/
structure RoleParams where
  sizes : List Nat
  minStake : Nat
  p : NodeId → Nat

/-- Assumption. Every admissible size is odd: a committee has `2t + 1` members. -/
def SizesOdd (rp : RoleParams) : Prop :=
  ∀ n ∈ rp.sizes, ∃ t, n = 2 * t + 1

/-- M-14. The corruption bound `t = (n − 1) / 2`. -/
def M14_corruptionBound (n : Nat) : Nat :=
  (n - 1) / 2

/-- M-08. The reconstruction threshold `t + 1`. -/
def M08_reconstructionThreshold (n : Nat) : Nat :=
  M14_corruptionBound n + 1

/-- M-13. Size condition: the size is odd and admissible. -/
def M13_SizeOk (rp : RoleParams) (C : Committee) : Prop :=
  (∃ t, C.length = 2 * t + 1) ∧ C.length ∈ rp.sizes

/-- M-13. Stake condition: the committee's stake reaches the minimum. -/
def M13_StakeOk (s : Snapshot) (rp : RoleParams) (C : Committee) : Prop :=
  rp.minStake ≤ M11_stakeOf s C

/-- M-13. A valid committee meets both conditions. -/
def M13_Valid (s : Snapshot) (rp : RoleParams) (C : Committee) : Prop :=
  M13_SizeOk rp C ∧ M13_StakeOk s rp C

/-- The sum of the `n` highest stakes in the snapshot. -/
def topStakes (s : Snapshot) (n : Nat) : Nat :=
  (((s.eligible.map s.stake).insertionSort (· ≥ ·)).take n).sum

/-- M-17. The feasibility check run at Covenant creation. -/
def M17_feasible (s : Snapshot) (rp : RoleParams) : Bool :=
  rp.sizes.any fun n => decide (n ≤ s.eligible.length) && decide (rp.minStake ≤ topStakes s n)

end AuthorDrivenCommitteeSelection
