import AuthorDrivenCommitteeSelection.Properties
import AuthorDrivenCommitteeSelection.Probabilities
import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.Topology.Order.IntermediateValue

/-!
# Proofs

A `theorem` named after a statement, in lower camel case, proves that statement exactly as it is
written. The other theorems are helper lemmas. `README.md` explains each argument in words.
-/

namespace AuthorDrivenCommitteeSelection

variable {PK SK Rand CovId Input Y Proof : Type}

/-! ## Helper lemmas: candidates and the first match -/

/-- What `qualifies` tests, as a statement. -/
theorem qualifies_iff (s : Snapshot) (rp : RoleParams) (C : Committee) :
    qualifies s rp C = true ↔ C.length ∈ rp.sizes ∧ rp.minStake ≤ M11_stakeOf s C := by
  simp [qualifies]

/-- `firstRow` returns `row` exactly when `row` is the first qualifying row below `Rₘₐₓ`. -/
theorem firstRow_eq_some_iff {alg : Algorithm PK SK Rand CovId Input Y Proof} {s : Snapshot}
    {rp : RoleParams} {y : Y} {row : Nat} :
    firstRow alg s rp y = some row ↔
      qualifies s rp (M45_candidate alg s rp y row) = true ∧ row < alg.rMax ∧
        ∀ k, k < row → qualifies s rp (M45_candidate alg s rp y k) = false := by
  unfold firstRow
  rw [List.find?_range_eq_some]
  simp [List.mem_range]

/-- M-53: checks (a) and (b) of `verify_selection` can never fail. Assumes nothing. -/
theorem m53_checksABNeverFail (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M53_ChecksABNeverFail alg := by
  intro s rp y rowStar h
  obtain ⟨hq, -, hbefore⟩ := firstRow_eq_some_iff.mp h
  refine ⟨?_, hq⟩
  simp only [M53_checkA, List.all_eq_true, List.mem_range]
  intro k hk
  simp [hbefore k hk]

/-- Exactly when `verify_selection` accepts: the proof verifies and `self` is in `row*`. -/
theorem verifySelection_eq_some_iff {alg : Algorithm PK SK Rand CovId Input Y Proof}
    {cov : Covenant PK Rand} {role : Role} {id : CovId} {pkA : PK} {y : Y} {ρ : Proof}
    {self : NodeId} {C : Committee} :
    M54_verifySelection alg cov role id pkA y ρ self = some C ↔
      alg.vrf.verify pkA (alg.encodeInput role cov.r pkA id) y ρ = true ∧
        ∃ row, firstRow alg cov.snapshot (cov.params role) y = some row ∧
          self ∈ M45_candidate alg cov.snapshot (cov.params role) y row ∧
          M45_candidate alg cov.snapshot (cov.params role) y row = C := by
  unfold M54_verifySelection
  by_cases hv : alg.vrf.verify pkA (alg.encodeInput role cov.r pkA id) y ρ = true
  · cases hf : firstRow alg cov.snapshot (cov.params role) y with
    | none => simp [hv]
    | some row =>
      obtain ⟨ha, hb⟩ := m53_checksABNeverFail alg _ _ _ _ hf
      simp [hv, ha, hb, M53_checkC]
  · simp [hv]

/-- A successful `select` returned the VRF's `y` and `ρ` and the first qualifying candidate. -/
theorem select_eq_some {alg : Algorithm PK SK Rand CovId Input Y Proof} {cov : Covenant PK Rand}
    {role : Role} {id : CovId} {skA : SK} {C : Committee} {y : Y} {ρ : Proof}
    (h : M47_select alg cov role id skA = some (C, y, ρ)) :
    y = (alg.vrf.eval skA (alg.encodeInput role cov.r cov.pkA id)).1 ∧
      ρ = (alg.vrf.eval skA (alg.encodeInput role cov.r cov.pkA id)).2 ∧
        ∃ row, firstRow alg cov.snapshot (cov.params role) y = some row ∧
          M45_candidate alg cov.snapshot (cov.params role) y row = C := by
  simp only [M47_select, M46_committeeFrom, Option.map_map, Option.map_eq_some_iff,
    Function.comp_apply, Prod.mk.injEq] at h
  obtain ⟨row, hf, hC, hy, hρ⟩ := h
  subst hy
  exact ⟨rfl, hρ.symm, row, hf, hC⟩

/-! ## What `select` returns -/

/-- M-03. Assumes `SizesOdd`. -/
theorem m03_sizeAdmissibleAndOdd (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M03_SizeAdmissibleAndOdd alg := by
  intro cov role id skA C y ρ hodd h
  obtain ⟨-, -, row, hf, rfl⟩ := select_eq_some h
  have hq := (qualifies_iff _ _ _).mp (firstRow_eq_some_iff.mp hf).1
  exact ⟨hodd _ hq.1, hq.1⟩

/-- M-04. Assumes nothing. -/
theorem m04_minStakeEnforced (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M04_MinStakeEnforced alg := by
  intro cov role id skA C y ρ h
  obtain ⟨-, -, row, hf, rfl⟩ := select_eq_some h
  exact ((qualifies_iff _ _ _).mp (firstRow_eq_some_iff.mp hf).1).2

/-- M-46, M-72. Assumes nothing beyond the well-formed snapshot in the statement. -/
theorem m72_distinctAscending (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M72_DistinctAscending alg := by
  intro s rp y C hwf h
  simp only [M46_committeeFrom, Option.map_eq_some_iff] at h
  obtain ⟨row, -, rfl⟩ := h
  exact List.Pairwise.filter _ hwf

/-! ## What a verifier learns -/

/-- M-61, M-65. Assumes nothing. -/
theorem m65_committeeFromPublicAndY (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M65_CommitteeFromPublicAndY alg := by
  intro cov role id pkA y ρ self C h
  obtain ⟨-, row, hf, -, hC⟩ := verifySelection_eq_some_iff.mp h
  simp [M46_committeeFrom, hf, hC]

/-- M-63. Assumes nothing. -/
theorem m63_noSkipping (alg : Algorithm PK SK Rand CovId Input Y Proof) : M63_NoSkipping alg := by
  intro cov role id pkA y ρ self C h
  obtain ⟨-, row, hf, -, rfl⟩ := verifySelection_eq_some_iff.mp h
  obtain ⟨hq, hlt, hbefore⟩ := firstRow_eq_some_iff.mp hf
  exact ⟨row, hlt, rfl, hq, hbefore⟩

/-- M-62. Assumes VRF uniqueness (`M42_VRFUnique`). -/
theorem m62_oneDrawPerCommittee (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M62_OneDrawPerCommittee alg := by
  intro huniq cov role id pkA y y' ρ ρ' self self' C C' h h'
  obtain ⟨hv, row, hf, -, hC⟩ := verifySelection_eq_some_iff.mp h
  obtain ⟨hv', row', hf', -, hC'⟩ := verifySelection_eq_some_iff.mp h'
  have hy : y = y' := huniq _ _ _ _ _ _ hv hv'
  subst hy
  rw [hf] at hf'
  cases hf'
  exact ⟨rfl, hC.symm.trans hC'⟩

/-- M-06. Assumes VRF uniqueness and VRF correctness. -/
theorem m06_memberVerifiesMandated (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M06_MemberVerifiesMandated alg := by
  intro huniq hcorr cov role id skA y ρ self C hpk h
  obtain ⟨hv, row, hf, -, hC⟩ := verifySelection_eq_some_iff.mp h
  have hv0 := hcorr skA (alg.encodeInput role cov.r cov.pkA id)
  rw [← hpk] at hv0
  have hy := huniq _ _ _ _ _ _ hv hv0
  subst hy
  exact ⟨(alg.vrf.eval skA (alg.encodeInput role cov.r cov.pkA id)).2,
    by simp [M47_select, M46_committeeFrom, hf, hC]⟩

/-! ## Messages -/

section Messages

variable [DecidableEq PK] {D : Type}

/-- What a successful `receive` checked and returned. -/
theorem receive_eq_some {alg : Algorithm PK SK Rand CovId Input Y Proof}
    {chain : Chain PK Rand CovId} {self : NodeId} {sender : PK} {m : Message CovId Y Proof D}
    {out : Committee × Nat × D} (h : M50_receive alg chain self sender m = some out) :
    ∃ cov, chain.covenant m.id = some cov ∧ sender = cov.pkA ∧
      M54_verifySelection alg cov m.role m.id cov.pkA m.y m.proof self = some out.1 ∧
        out.2.1 = out.1.idxOf self + 1 ∧ out.2.2 = m.d := by
  unfold M50_receive at h
  cases hc : chain.covenant m.id with
  | none => simp [hc] at h
  | some cov =>
    by_cases hs : sender = cov.pkA
    · simp only [hc, hs, ite_true, Option.map_eq_some_iff] at h
      obtain ⟨C, hv, rfl⟩ := h
      exact ⟨cov, rfl, hs, hv, rfl, rfl⟩
    · simp [hc, hs] at h

/-- M-49. Assumes nothing. -/
theorem m49_sameProofForAll : M49_SameProofForAll CovId Y Proof D := by
  intro id role y ρ C d tm htm
  simp only [M48_send, List.mem_map] at htm
  obtain ⟨k, -, rfl⟩ := htm
  exact ⟨rfl, rfl, rfl, rfl⟩

/-- M-37. Assumes nothing. -/
theorem m37_positionIsOwn (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M37_PositionIsOwn D alg := by
  intro chain self sender m C j d h
  obtain ⟨cov, -, -, hv, hj, hd⟩ := receive_eq_some h
  obtain ⟨-, row, -, hmem, hC⟩ := verifySelection_eq_some_iff.mp hv
  simp only at hv hj hd hC
  subst hj hd
  rw [hC] at hmem
  exact ⟨by simp [M10_memberAt, List.getElem?_idxOf hmem], rfl⟩

/-- M-64. Assumes nothing. -/
theorem m64_selectionIgnoresData (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M64_SelectionIgnoresData D alg := by
  intro chain self sender m d'
  unfold M50_receive
  cases chain.covenant m.id with
  | none => rfl
  | some cov => by_cases hs : sender = cov.pkA <;> simp [hs, Function.comp_def]

/-- Only the Author's messages are accepted. Assumes the transport's authenticity. -/
theorem acceptedWasSentByAuthor (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    AcceptedWasSentByAuthor D alg := by
  intro T hauth chain self sender m out hdel h
  obtain ⟨cov, hc, hs, -⟩ := receive_eq_some h
  exact ⟨cov, hc, hs ▸ hauth _ _ _ hdel⟩

/-- Honest runs are accepted. Assumes VRF correctness. -/
theorem honestRunAccepted (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    HonestRunAccepted D alg := by
  intro hcorr chain cov id role skA C y ρ d hchain hpk hwf hsel tm htm
  obtain ⟨hy, hρ, row, hf, hC⟩ := select_eq_some hsel
  simp only [M48_send, List.mem_map] at htm
  obtain ⟨k, -, rfl⟩ := htm
  have hnd : C.Nodup := by
    rw [← hC]
    exact (List.Pairwise.filter _ hwf).imp fun h => Nat.ne_of_lt h
  have hver : M54_verifySelection alg cov role id cov.pkA y ρ C[k.val] = some C := by
    rw [verifySelection_eq_some_iff]
    refine ⟨?_, row, hf, ?_, hC⟩
    · have hv0 := hcorr skA (alg.encodeInput role cov.r cov.pkA id)
      rw [← hpk, ← hy, ← hρ] at hv0
      exact hv0
    · rw [hC]
      exact List.getElem_mem _
  refine ⟨k.val + 1, by simp [M10_memberAt], ?_⟩
  simp [M50_receive, hchain, hver, hnd.idxOf_getElem]

/-- M-01. Assumes VRF uniqueness. -/
theorem m01_authorCannotChoose (alg : Algorithm PK SK Rand CovId Input Y Proof) :
    M01_AuthorCannotChoose D alg := by
  intro huniq adv chain cov id role hchain _ tm _ tm' _ hid hid' hrole hrole' out out' h h'
  obtain ⟨c, hc, -, hv, -⟩ := receive_eq_some h
  obtain ⟨c', hc', -, hv', -⟩ := receive_eq_some h'
  rw [hid, hchain] at hc
  rw [hid', hchain] at hc'
  cases hc
  cases hc'
  rw [hid, hrole] at hv
  rw [hid', hrole'] at hv'
  exact (m62_oneDrawPerCommittee alg huniq _ _ _ _ _ _ _ _ _ _ _ _ hv hv').2

end Messages

/-! ## The feasibility check -/

/-- In a descending list, dropping the head cannot raise the sum of the first `k`. -/
theorem take_sum_le_cons_take : ∀ (L : List Nat) (a k : Nat), (a :: L).Pairwise (· ≥ ·) →
    (L.take k).sum ≤ ((a :: L).take k).sum
  | _, _, 0, _ => by simp
  | [], _, k + 1, _ => by simp
  | b :: L, a, k + 1, h => by
    have hab : a ≥ b := (List.pairwise_cons.mp h).1 b (by simp)
    have ih := take_sum_le_cons_take L b k (List.pairwise_cons.mp h).2
    simp only [List.take_succ_cons, List.sum_cons]
    omega

/-- In a descending list, no sublist out-sums the first elements of the same number. -/
theorem sublist_sum_le_take_sum {M L : List Nat} (h : M.Sublist L) :
    L.Pairwise (· ≥ ·) → M.sum ≤ (L.take M.length).sum := by
  induction h with
  | slnil => intro _; simp
  | cons a _ ih =>
    intro hs
    exact le_trans (ih (List.pairwise_cons.mp hs).2) (take_sum_le_cons_take _ a _ hs)
  | cons_cons a _ ih =>
    intro hs
    have := ih (List.pairwise_cons.mp hs).2
    simp only [List.length_cons, List.take_succ_cons, List.sum_cons]
    omega

/-- What the feasibility check tests, as a statement. -/
theorem feasible_iff (s : Snapshot) (rp : RoleParams) :
    M17_feasible s rp = true ↔
      ∃ n ∈ rp.sizes, n ≤ s.eligible.length ∧ rp.minStake ≤ topStakes s n := by
  simp [M17_feasible]

/-- The check passes exactly when some selection of eligible nodes passes `select`'s test. -/
theorem feasible_iff_exists_qualifying (s : Snapshot) (rp : RoleParams) :
    M17_feasible s rp = true ↔
      ∃ C : Committee, C.Sublist s.eligible ∧ qualifies s rp C = true := by
  rw [feasible_iff]
  have hperm := List.perm_insertionSort (· ≥ ·) (s.eligible.map s.stake)
  constructor
  · rintro ⟨n, hn, hlen, hS⟩
    obtain ⟨M', hM'perm, hM'sub⟩ := List.exists_perm_sublist (List.take_sublist n _) hperm
    obtain ⟨C, hCsub, rfl⟩ := List.sublist_map_iff.mp hM'sub
    have hlenC : C.length = n := by
      have h1 := hM'perm.length_eq
      have h2 := hperm.length_eq
      simp only [List.length_map, List.length_take] at h1 h2
      omega
    refine ⟨C, hCsub, (qualifies_iff _ _ _).mpr ⟨hlenC ▸ hn, ?_⟩⟩
    have hsum := hM'perm.sum_eq
    unfold topStakes at hS
    unfold M11_stakeOf
    omega
  · rintro ⟨C, hsub, hq⟩
    obtain ⟨hmem, hS⟩ := (qualifies_iff _ _ _).mp hq
    obtain ⟨M', hM'perm, hM'sub⟩ := List.exists_perm_sublist (hsub.map s.stake) hperm.symm
    have hle := sublist_sum_le_take_sum hM'sub (List.pairwise_insertionSort (· ≥ ·) _)
    have hsum := hM'perm.sum_eq
    have hlen := hM'perm.length_eq
    simp only [List.length_map] at hlen
    rw [hlen] at hle
    refine ⟨C.length, hmem, hsub.length_le, ?_⟩
    unfold topStakes
    unfold M11_stakeOf at hS
    omega

/-- M-59. Assumes nothing. -/
theorem m59_feasibleGivesQualifyingSubset (s : Snapshot) (rp : RoleParams) :
    M59_FeasibleGivesQualifyingSubset s rp :=
  (feasible_iff_exists_qualifying s rp).mp

/-- M-17. Assumes `SizesOdd`. -/
theorem m17_feasibilityIsExistence (s : Snapshot) (rp : RoleParams) :
    M17_FeasibilityIsExistence s rp := by
  intro hodd
  rw [feasible_iff_exists_qualifying]
  constructor
  · rintro ⟨C, hsub, hq⟩
    obtain ⟨hmem, hS⟩ := (qualifies_iff _ _ _).mp hq
    exact ⟨C, hsub, ⟨hodd _ hmem, hmem⟩, hS⟩
  · rintro ⟨C, hsub, ⟨-, hmem⟩, hS⟩
    exact ⟨C, hsub, (qualifies_iff _ _ _).mpr ⟨hmem, hS⟩⟩

/-! ## Selection probabilities and seats -/

/-- A product of exponentials is the exponential of the sum. -/
theorem prod_exp_eq_exp_sum (lam stakeMin : ℝ) (parts : List ℝ) :
    (parts.map fun s => Real.exp (-lam * (s / stakeMin))).prod
      = Real.exp (-lam * (parts.sum / stakeMin)) := by
  induction parts with
  | nil => simp
  | cons a l ih =>
    simp only [List.map_cons, List.prod_cons, List.sum_cons, ih, ← Real.exp_add]
    congr 1
    ring

/-- M-25. Assumes nothing. -/
theorem m25_splittingIdentity : M25_SplittingIdentity := by
  intro lam stakeMin parts
  rw [prod_exp_eq_exp_sum, M23_selectionProbability]

/-- M-73. Assumes nothing. -/
theorem m73_seatBound : M73_SeatBound := by
  intro lam stakeMin parts
  induction parts with
  | nil => simp
  | cons a l ih =>
    simp only [List.map_cons, List.sum_cons]
    have hp : M23_selectionProbability lam stakeMin a ≤ lam * (a / stakeMin) := by
      have h := Real.add_one_le_exp (-lam * (a / stakeMin))
      unfold M23_selectionProbability
      linarith
    have hsplit : lam * ((a + l.sum) / stakeMin)
        = lam * (a / stakeMin) + lam * (l.sum / stakeMin) := by
      ring
    rw [hsplit]
    linarith

/-- M-74. Assumes nothing. -/
theorem m74_capBound : M74_CapBound := by
  intro t k seats hk hle hsum
  have h1 : seats.sum ≤ seats.length * k := by
    have := List.sum_le_length_nsmul seats k hle
    simpa using this
  have h2 : (t + 1 + (k - 1)) / k < seats.length + 1 := by
    rw [Nat.div_lt_iff_lt_mul hk, Nat.add_mul, Nat.one_mul]
    omega
  omega

/-- M-26. Assumes nothing beyond the positivity conditions in the statement. -/
theorem m26_splitGainsExpectedSeats : M26_SplitGainsExpectedSeats := by
  intro lam stakeMin a b hlam hmin ha hb
  unfold M23_selectionProbability
  have hsplit : -lam * ((a + b) / stakeMin) = -lam * (a / stakeMin) + -lam * (b / stakeMin) := by
    ring
  rw [hsplit, Real.exp_add]
  have hx1 : Real.exp (-lam * (a / stakeMin)) < 1 := by
    have := mul_pos hlam (div_pos ha hmin)
    have h := Real.exp_lt_exp.mpr (show -lam * (a / stakeMin) < 0 by linarith)
    rwa [Real.exp_zero] at h
  have hy1 : Real.exp (-lam * (b / stakeMin)) < 1 := by
    have := mul_pos hlam (div_pos hb hmin)
    have h := Real.exp_lt_exp.mpr (show -lam * (b / stakeMin) < 0 by linarith)
    rwa [Real.exp_zero] at h
  nlinarith [mul_pos (sub_pos.mpr hx1) (sub_pos.mpr hy1)]

/-- M-27. Assumes nothing beyond the positivity conditions in the statement. -/
theorem m27_growsWithStake : M27_GrowsWithStake := by
  intro lam stakeMin s s' hlam hmin hs
  unfold M23_selectionProbability
  have hdiv : s / stakeMin < s' / stakeMin := div_lt_div_of_pos_right hs hmin
  have h : -lam * (s' / stakeMin) < -lam * (s / stakeMin) := by nlinarith
  have := Real.exp_lt_exp.mpr h
  linarith

/-- M-28. Assumes nothing. -/
theorem m28_belowOne : M28_BelowOne := by
  intro lam stakeMin s
  have := Real.exp_pos (-lam * (s / stakeMin))
  unfold M23_selectionProbability
  linarith

/-- M-30. Assumes nothing. -/
theorem m30_unitIndependent : M30_UnitIndependent := by
  intro lam stakeMin s c hc
  unfold M23_selectionProbability
  rw [mul_div_mul_left _ _ hc]

/-- The probabilities add up to less than their number. This is why `EnoughNodes` is needed. -/
theorem sum_selectionProbability_lt_length (lam stakeMin : ℝ) :
    ∀ stakes : List ℝ, stakes ≠ [] →
      (stakes.map (M23_selectionProbability lam stakeMin)).sum < stakes.length
  | [], h => absurd rfl h
  | [a], _ => by
    have := m28_belowOne lam stakeMin a
    simpa using this
  | a :: b :: l, _ => by
    have ih := sum_selectionProbability_lt_length lam stakeMin (b :: l) (by simp)
    have := m28_belowOne lam stakeMin a
    simp only [List.map_cons, List.sum_cons, List.length_cons, Nat.cast_add, Nat.cast_one] at ih ⊢
    linarith

/-! ## Calibration -/

/-- The sum of the probabilities is continuous in `λ`. -/
theorem continuous_sum_selectionProbability (m : ℝ) (L : List ℝ) :
    Continuous fun lam : ℝ => (L.map (M23_selectionProbability lam m)).sum := by
  induction L with
  | nil => simpa using continuous_const
  | cons a l ih =>
    have ha : Continuous fun lam : ℝ => M23_selectionProbability lam m a := by
      unfold M23_selectionProbability
      fun_prop
    simp only [List.map_cons, List.sum_cons]
    exact ha.fun_add ih

/-- At `λ = 0` every probability is 0. -/
theorem sum_selectionProbability_zero (m : ℝ) (L : List ℝ) :
    (L.map (M23_selectionProbability 0 m)).sum = 0 := by
  induction L with
  | nil => simp
  | cons a l ih => simp [M23_selectionProbability, ih]

/-- If every stake is at least `m`, the probabilities add up to at least `n · (1 − e^(−λ))`. -/
theorem length_mul_le_sum_selectionProbability (lam m : ℝ) (hlam : 0 ≤ lam) (hm : 0 < m) :
    ∀ L : List ℝ, (∀ a ∈ L, m ≤ a) →
      (L.length : ℝ) * (1 - Real.exp (-lam)) ≤ (L.map (M23_selectionProbability lam m)).sum
  | [], _ => by simp
  | a :: l, h => by
    have ih := length_mul_le_sum_selectionProbability lam m hlam hm l
      (fun x hx => h x (List.mem_cons_of_mem _ hx))
    have ha : m ≤ a := h a List.mem_cons_self
    have h1 : 1 ≤ a / m := by
      rw [le_div_iff₀ hm]
      linarith
    have h2 : Real.exp (-lam * (a / m)) ≤ Real.exp (-lam) := by
      apply Real.exp_le_exp.mpr
      nlinarith
    have h3 : 1 - Real.exp (-lam) ≤ M23_selectionProbability lam m a := by
      unfold M23_selectionProbability
      linarith
    simp only [List.map_cons, List.sum_cons, List.length_cons, Nat.cast_add, Nat.cast_one]
    linarith

/-- For stakes all at least `m`, some `λ` makes the probabilities add up to `mid` in `(0, n)`. -/
theorem exists_calibrated (m : ℝ) (hm : 0 < m) (L : List ℝ) (hL : ∀ a ∈ L, m ≤ a) (mid : ℝ)
    (h0 : 0 < mid) (hN : mid < L.length) :
    ∃ lam : ℝ, 0 < lam ∧ (L.map (M23_selectionProbability lam m)).sum = mid := by
  have hlen : (0 : ℝ) < L.length := lt_trans h0 hN
  have hr : mid / L.length < 1 := by
    rw [div_lt_one hlen]
    exact hN
  have hr0 : 0 < mid / L.length := div_pos h0 hlen
  have hε : 0 < (1 - mid / L.length) / 2 := by linarith
  have hε1 : (1 - mid / L.length) / 2 < 1 := by linarith
  have hlam1 : 0 < -Real.log ((1 - mid / L.length) / 2) := by
    have := Real.log_neg hε hε1
    linarith
  have hbound := length_mul_le_sum_selectionProbability _ m (le_of_lt hlam1) hm L hL
  rw [neg_neg, Real.exp_log hε] at hbound
  have hcancel : (L.length : ℝ) * (mid / L.length) = mid := by field_simp
  have habove : mid < (L.map (M23_selectionProbability
      (-Real.log ((1 - mid / L.length) / 2)) m)).sum := by
    refine lt_of_lt_of_le ?_ hbound
    nlinarith
  have hivt := intermediate_value_Ioo (le_of_lt hlam1)
    (continuous_sum_selectionProbability m L).continuousOn
  obtain ⟨lam, ⟨hlam0, -⟩, hlam⟩ :=
    hivt ⟨lt_of_eq_of_lt (sum_selectionProbability_zero m L) h0, habove⟩
  exact ⟨lam, hlam0, hlam⟩

/-- With positive stakes, `stakeMin` is positive and no eligible stake is below it. -/
theorem stakeMin_pos_and_le (s : Snapshot) (hne : s.eligible ≠ [])
    (hpos : ∀ i ∈ s.eligible, 0 < s.stake i) :
    0 < stakeMin s ∧ ∀ i ∈ s.eligible, stakeMin s ≤ s.stake i := by
  unfold stakeMin
  cases h : (s.eligible.map s.stake).min? with
  | none =>
    rw [List.min?_eq_none_iff, List.map_eq_nil_iff] at h
    exact absurd h hne
  | some a =>
    obtain ⟨hmem, hle⟩ := List.min?_eq_some_iff.mp h
    obtain ⟨i, hi, rfl⟩ := List.mem_map.mp hmem
    exact ⟨hpos i hi, fun j hj => hle _ (List.mem_map_of_mem hj)⟩

/-- M-24. Assumes `EnoughNodes` and positive stakes, as the statement says. -/
theorem m24_calibrationExists (s : Snapshot) (rp : RoleParams) : M24_CalibrationExists s rp := by
  intro hen hpos hmid
  unfold EnoughNodes at hen
  have hne : s.eligible ≠ [] := by
    intro h
    simp [h] at hen
  obtain ⟨hm_pos, hm_le⟩ := stakeMin_pos_and_le s hne hpos
  have hmid0 : (0 : ℝ) < (midpointTimesTwo rp.sizes : ℝ) / 2 := by
    have : (0 : ℝ) < (midpointTimesTwo rp.sizes : ℝ) := by exact_mod_cast hmid
    linarith
  have hmidN : (midpointTimesTwo rp.sizes : ℝ) / 2
      < ((s.eligible.map fun i => (s.stake i : ℝ)).length : ℝ) := by
    have : (midpointTimesTwo rp.sizes : ℝ) < 2 * (s.eligible.length : ℝ) := by exact_mod_cast hen
    rw [List.length_map]
    linarith
  exact exists_calibrated (stakeMin s) (by exact_mod_cast hm_pos) _ (by
    intro a ha
    obtain ⟨i, hi, rfl⟩ := List.mem_map.mp ha
    exact_mod_cast hm_le i hi) _ hmid0 hmidN

end AuthorDrivenCommitteeSelection
