import AuthorDrivenCommitteeSelection.Proofs

/-!
# Checked examples

Concrete cases, each checked by Lean: a toy run of the protocol and the arithmetic of the NDP's
tables. An example shows one case, not the general statement.
-/

namespace AuthorDrivenCommitteeSelection

/-! ## A toy run

Every value is a natural number. The toy VRF output is `r + pk + id`, plus 1 for the Holders: it
is unique by construction and has no security. -/

/-- The toy VRF's output for a public key and input. -/
def toyOutput (pk : Nat) (I : Role × Nat × Nat × Nat) : Nat :=
  I.2.1 + pk + I.2.2.2 + (if I.1 = Role.W then 0 else 1)

/-- The toy algorithm: `u = (y + 7·row + 3·i) mod 10` in tenths, and at most 4 candidates. -/
def toyAlg : Algorithm Nat Nat Nat Nat (Role × Nat × Nat × Nat) Nat Unit where
  vrf :=
    { pkOf := fun sk => sk + 100
      eval := fun sk I => (toyOutput (sk + 100) I, ())
      verify := fun pk I y _ => decide (y = toyOutput pk I) }
  encodeInput := fun role r pk id => (role, r, pk, id)
  u := fun y row i => (y + 7 * row + 3 * i) % 10
  scale := 10
  rMax := 4

/-- Six eligible nodes, node `i` with stake `10·i`. -/
def toySnapshot : Snapshot where
  eligible := [1, 2, 3, 4, 5, 6]
  stake := fun i => 10 * i

/-- Sizes 3 or 5, minimum stake 60, and every threshold at one half. -/
def toyParams : RoleParams where
  sizes := [3, 5]
  minStake := 60
  p := fun _ => 5

/-- A Covenant whose Author has secret key 1, so public key 101, with randomness 4. -/
def toyCovenant : Covenant Nat Nat where
  pkA := 101
  r := 4
  snapshot := toySnapshot
  params := fun _ => toyParams

/-- A chain on which covenant id 8 is `toyCovenant` and no other id exists. -/
def toyChain : Chain Nat Nat Nat where
  covenant := fun id => if id = 8 then some toyCovenant else none

/-- The toy VRF satisfies the uniqueness assumption. -/
theorem toy_vrf_unique : M42_VRFUnique toyAlg.vrf := by
  intro pk I y ρ y' ρ' h h'
  simp only [toyAlg, decide_eq_true_eq] at h h'
  rw [h, h']

/-- The toy VRF satisfies the correctness assumption. -/
theorem toy_vrf_correct : VRFCorrect toyAlg.vrf := by
  intro sk I
  simp [toyAlg]

/-- The toy snapshot is well formed. -/
theorem toy_snapshot_wellFormed : M20_SnapshotWellFormed toySnapshot := by
  unfold M20_SnapshotWellFormed toySnapshot
  decide

/-- The toy sizes are odd. -/
theorem toy_sizes_odd : SizesOdd toyParams := by
  intro n hn
  simp only [toyParams, List.mem_cons, List.not_mem_nil, or_false] at hn
  exact ⟨(n - 1) / 2, by omega⟩

/-- The toy run has enough nodes: six, against a midpoint of 4. -/
theorem toy_enough_nodes : EnoughNodes toySnapshot toyParams := by
  unfold EnoughNodes
  decide

/-- The feasibility check passes in the toy run. -/
theorem toy_feasible : M17_feasible toySnapshot toyParams = true := by decide

/-- Candidates 0 and 1 are `[3, 6]` and `[1, 4]`: both have the wrong size. -/
theorem toy_first_candidates_fail :
    M45_candidate toyAlg toySnapshot toyParams 113 0 = [3, 6] ∧
      M45_candidate toyAlg toySnapshot toyParams 113 1 = [1, 4] ∧
      qualifies toySnapshot toyParams [3, 6] = false ∧
      qualifies toySnapshot toyParams [1, 4] = false := by decide

/-- The first qualifying candidate is number 2. -/
theorem toy_first_row : firstRow toyAlg toySnapshot toyParams 113 = some 2 := by decide

/-- `select` returns the committee `[1, 2, 5]` with `y = 113`. -/
theorem toy_select : M47_select toyAlg toyCovenant Role.W 8 1 = some ([1, 2, 5], 113, ()) := by
  decide

/-- The selected committee is valid: 3 members, stake 80, at least 60. -/
theorem toy_committee_valid : M13_Valid toySnapshot toyParams [1, 2, 5] :=
  ⟨⟨⟨1, rfl⟩, by decide⟩, by unfold M13_StakeOk; decide⟩

/-- `send` builds three messages, to nodes 1, 2 and 5, with the data for positions 1, 2, 3. -/
theorem toy_send :
    M48_send (8 : Nat) Role.W (113 : Nat) () [1, 2, 5] (fun j => 40 + j)
      = [(1, ⟨8, Role.W, 113, (), 41⟩), (2, ⟨8, Role.W, 113, (), 42⟩),
          (5, ⟨8, Role.W, 113, (), 43⟩)] := by
  rfl

/-- Member 2 accepts its message and learns the committee, its position 2, and its data. -/
theorem toy_member_accepts :
    M50_receive toyAlg toyChain 2 101 (⟨8, Role.W, 113, (), 42⟩ : Message Nat Nat Unit Nat)
      = some ([1, 2, 5], 2, 42) := by
  decide

/-- Node 3, which is not selected, rejects the same message. -/
theorem toy_nonmember_rejects :
    M50_receive toyAlg toyChain 3 101 (⟨8, Role.W, 113, (), 42⟩ : Message Nat Nat Unit Nat)
      = none := by
  decide

/-- A message carrying a different `y` is rejected: the VRF check fails. -/
theorem toy_wrong_output_rejected :
    M50_receive toyAlg toyChain 2 101 (⟨8, Role.W, 112, (), 42⟩ : Message Nat Nat Unit Nat)
      = none := by
  decide

/-- The right message from a sender who is not the Author is rejected. -/
theorem toy_outsider_rejected :
    M50_receive toyAlg toyChain 2 999 (⟨8, Role.W, 113, (), 42⟩ : Message Nat Nat Unit Nat)
      = none := by
  decide

/-- A toy transport whose only traffic is the Author's message to member 2. -/
def toyTransport : Transport Nat (Message Nat Nat Unit Nat) where
  sent := fun s dest m => s = 101 ∧ dest = 2 ∧ m = ⟨8, Role.W, 113, (), 42⟩
  delivered := fun dest s m => s = 101 ∧ dest = 2 ∧ m = ⟨8, Role.W, 113, (), 42⟩

/-- The toy transport satisfies the authenticity assumption, and it does deliver a message. -/
theorem toy_transport_authentic :
    M40_Authenticity toyTransport ∧ toyTransport.delivered 2 101 ⟨8, Role.W, 113, (), 42⟩ :=
  ⟨fun _ _ _ h => h, rfl, rfl, rfl⟩

/-- The Holders' draw differs from the Watchers': `y = 114`. -/
theorem toy_holders_draw :
    (M47_select toyAlg toyCovenant Role.H 8 1).map (·.2.1) = some 114 := by decide

/-! ## M-15: the example sizes -/

/-- "Watchers … `{5, 7, 9, 11}`". -/
def exampleWatcherSizes : List Nat := [5, 7, 9, 11]

/-- "Holders … `{13, 15, …, 39}`". -/
def exampleHolderSizes : List Nat := [13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39]

/-- "Watchers: `t` 2 to 5". -/
theorem example_watcher_bounds : exampleWatcherSizes.map M14_corruptionBound = [2, 3, 4, 5] := by
  decide

/-- "Holders: `t` 6 to 19". -/
theorem example_holder_bounds :
    exampleHolderSizes.map M14_corruptionBound = List.range' 6 14 := by decide

/-- For the Watchers' largest size, 11, reconstruction needs 6 shares. -/
theorem example_reconstruction_threshold : M08_reconstructionThreshold 11 = 6 := by decide

/-- The midpoint of the Watchers' sizes is 8 (twice it is 16), as the NDP says. -/
theorem watchers_midpoint : midpointTimesTwo exampleWatcherSizes = 16 := by decide

/-! ## M-60: the arithmetic of the candidates table, at `q` = 48% exactly -/

/-- Row 10⁻³: 11 candidates are enough and 10 are not. -/
theorem table_row_3 :
    M57_tailProbability (48 / 100) 11 < 1 / 10 ^ 3 ∧
      1 / 10 ^ 3 ≤ M57_tailProbability (48 / 100) 10 := by
  unfold M57_tailProbability
  norm_num

/-- Row 10⁻⁶: with 21 candidates the probability is still above 10⁻⁶. It takes 22. -/
theorem table_row_6_needs_22 :
    1 / 10 ^ 6 < M57_tailProbability (48 / 100) 21 ∧
      M57_tailProbability (48 / 100) 22 < 1 / 10 ^ 6 := by
  unfold M57_tailProbability
  norm_num

/-- Row 10⁻⁹: 32 candidates are enough and 31 are not. -/
theorem table_row_9 :
    M57_tailProbability (48 / 100) 32 < 1 / 10 ^ 9 ∧
      1 / 10 ^ 9 ≤ M57_tailProbability (48 / 100) 31 := by
  unfold M57_tailProbability
  norm_num

/-- Row 10⁻¹²: with 42 candidates the probability is still above 10⁻¹². It takes 43. -/
theorem table_row_12_needs_43 :
    1 / 10 ^ 12 < M57_tailProbability (48 / 100) 42 ∧
      M57_tailProbability (48 / 100) 43 < 1 / 10 ^ 12 := by
  unfold M57_tailProbability
  norm_num

/-- Row 10⁻¹⁵: 53 candidates are enough and 52 are not. -/
theorem table_row_15 :
    M57_tailProbability (48 / 100) 53 < 1 / 10 ^ 15 ∧
      1 / 10 ^ 15 ≤ M57_tailProbability (48 / 100) 52 := by
  unfold M57_tailProbability
  norm_num

/-- The table's 21 and 42 are right if `q` is 48.3%, which also rounds to 48%. -/
theorem table_rows_hold_at_48_3 :
    M57_tailProbability (483 / 1000) 21 < 1 / 10 ^ 6 ∧
      M57_tailProbability (483 / 1000) 42 < 1 / 10 ^ 12 := by
  unfold M57_tailProbability
  norm_num

/-- "about 2.1 candidates": `1 / 0.48` is `25/12`, about 2.083. -/
theorem average_candidates : (1 : ℚ) / (48 / 100) = 25 / 12 := by norm_num

/-- The TODO's "128, which gives a failure probability below 10⁻³⁶ at `q ≈ 48%`". -/
theorem rmax_128 : M57_tailProbability (48 / 100) 128 < 1 / 10 ^ 36 := by
  unfold M57_tailProbability
  norm_num

end AuthorDrivenCommitteeSelection
