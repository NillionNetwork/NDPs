import AuthorDrivenCommitteeSelection.Interfaces

/-!
# Rules and steps

The NDP's four functions: `select` and `send` for the Author, `verify_selection` and `receive`
for a node. `none` stands for the NDP's `FAIL` and `⊥`.
-/

namespace AuthorDrivenCommitteeSelection

variable {PK SK Rand CovId Input Y Proof D : Type}

/-! ## Candidates and the first match -/

/-- M-45. Candidate `row`: the eligible nodes whose selection value is below their threshold. -/
def M45_candidate (alg : Algorithm PK SK Rand CovId Input Y Proof) (s : Snapshot)
    (rp : RoleParams) (y : Y) (row : Nat) : Committee :=
  s.eligible.filter fun i => decide (alg.u y row i < rp.p i)

/-- M-46. The test `select` applies: admissible size and enough stake. -/
def qualifies (s : Snapshot) (rp : RoleParams) (C : Committee) : Bool :=
  rp.sizes.contains C.length && decide (rp.minStake ≤ M11_stakeOf s C)

/-- M-46, M-47. The lowest row below `Rₘₐₓ` whose candidate qualifies, if any. -/
def firstRow (alg : Algorithm PK SK Rand CovId Input Y Proof) (s : Snapshot) (rp : RoleParams)
    (y : Y) : Option Nat :=
  (List.range alg.rMax).find? fun row => qualifies s rp (M45_candidate alg s rp y row)

/-- M-46. The committee that the public values and `y` determine. -/
def M46_committeeFrom (alg : Algorithm PK SK Rand CovId Input Y Proof) (s : Snapshot)
    (rp : RoleParams) (y : Y) : Option Committee :=
  (firstRow alg s rp y).map (M45_candidate alg s rp y)

/-! ## The Author: `select` and `send` -/

/-- M-41, M-46, M-47. `select`: evaluate the VRF once, then take the committee `y` determines. -/
def M47_select (alg : Algorithm PK SK Rand CovId Input Y Proof) (cov : Covenant PK Rand)
    (role : Role) (id : CovId) (skA : SK) : Option (Committee × Y × Proof) :=
  let out := alg.vrf.eval skA (alg.encodeInput role cov.r cov.pkA id)
  (M46_committeeFrom alg cov.snapshot (cov.params role) out.1).map fun C => (C, out.1, out.2)

/-- M-44, M-48. The message `mⱼ = (id, role, y, ρ, dⱼ)`. -/
structure Message (CovId Y Proof D : Type) where
  id : CovId
  role : Role
  y : Y
  proof : Proof
  d : D

/-- M-48. `send`: one addressed message per position, with that position's data. -/
def M48_send (id : CovId) (role : Role) (y : Y) (ρ : Proof) (C : Committee) (d : Nat → D) :
    List (NodeId × Message CovId Y Proof D) :=
  (List.finRange C.length).map fun k => (C[k], ⟨id, role, y, ρ, d (k.val + 1)⟩)

/-! ## A node: `verify_selection` and `receive` -/

/-- M-53, check (a). Every candidate before `row*` fails. -/
def M53_checkA (alg : Algorithm PK SK Rand CovId Input Y Proof) (s : Snapshot) (rp : RoleParams)
    (y : Y) (rowStar : Nat) : Bool :=
  (List.range rowStar).all fun row => !qualifies s rp (M45_candidate alg s rp y row)

/-- M-53, check (b). Candidate `row*` qualifies. -/
def M53_checkB (alg : Algorithm PK SK Rand CovId Input Y Proof) (s : Snapshot) (rp : RoleParams)
    (y : Y) (rowStar : Nat) : Bool :=
  qualifies s rp (M45_candidate alg s rp y rowStar)

/-- M-53, check (c). The checking node is in candidate `row*`. -/
def M53_checkC (alg : Algorithm PK SK Rand CovId Input Y Proof) (s : Snapshot) (rp : RoleParams)
    (y : Y) (rowStar : Nat) (self : NodeId) : Bool :=
  (M45_candidate alg s rp y rowStar).contains self

/-- M-51 to M-54. `verify_selection`: check the proof, find `row*`, run the three checks. -/
def M54_verifySelection (alg : Algorithm PK SK Rand CovId Input Y Proof) (cov : Covenant PK Rand)
    (role : Role) (id : CovId) (pkA : PK) (y : Y) (ρ : Proof) (self : NodeId) :
    Option Committee :=
  if alg.vrf.verify pkA (alg.encodeInput role cov.r pkA id) y ρ = true then
    match firstRow alg cov.snapshot (cov.params role) y with
    | none => none
    | some rowStar =>
      if (M53_checkA alg cov.snapshot (cov.params role) y rowStar
          && M53_checkB alg cov.snapshot (cov.params role) y rowStar
          && M53_checkC alg cov.snapshot (cov.params role) y rowStar self) = true then
        some (M45_candidate alg cov.snapshot (cov.params role) y rowStar)
      else none
  else none

/-- M-50. `receive`: accept only the Author's message with a verified selection. -/
def M50_receive [DecidableEq PK] (alg : Algorithm PK SK Rand CovId Input Y Proof)
    (chain : Chain PK Rand CovId) (self : NodeId) (sender : PK) (m : Message CovId Y Proof D) :
    Option (Committee × Nat × D) :=
  match chain.covenant m.id with
  | none => none
  | some cov =>
    if sender = cov.pkA then
      (M54_verifySelection alg cov m.role m.id cov.pkA m.y m.proof self).map
        fun C => (C, C.idxOf self + 1, m.d)
    else none

end AuthorDrivenCommitteeSelection
