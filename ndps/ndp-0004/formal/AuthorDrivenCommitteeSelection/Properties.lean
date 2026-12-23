import AuthorDrivenCommitteeSelection.Protocol

/-!
# Adversaries, conditions and properties

Every item here is a named statement (`def … : Prop`). Nothing in this file is proved: the
proofs are in `Proofs.lean`, and `README.md` reads each statement in plain words.
-/

namespace AuthorDrivenCommitteeSelection

variable {PK SK Rand CovId Input Y Proof : Type}

/-! ## Adversaries -/

/-- M-22. A malicious Author: a key fixed before `r`, then any messages once `r` is known. -/
structure MaliciousAuthor (PK Rand CovId Y Proof D : Type) where
  pkA : PK
  messages : Rand → List (NodeId × Message CovId Y Proof D)

/-- M-70, assumption. At most `t` members of the committee are corrupted. -/
def M70_AtMostTCorrupted (C : Committee) (corrupt : NodeId → Bool) : Prop :=
  (C.filter corrupt).length ≤ M14_corruptionBound C.length

/-! ## What `select` returns -/

/-- M-03. `select` returns an odd, admissible size. Assumes `SizesOdd`. -/
def M03_SizeAdmissibleAndOdd (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (cov : Covenant PK Rand) (role : Role) (id : CovId) (skA : SK) (C : Committee) (y : Y)
    (ρ : Proof),
    SizesOdd (cov.params role) →
      M47_select alg cov role id skA = some (C, y, ρ) → M13_SizeOk (cov.params role) C

/-- M-04. Whatever committee `select` returns has stake at least `S`. -/
def M04_MinStakeEnforced (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (cov : Covenant PK Rand) (role : Role) (id : CovId) (skA : SK) (C : Committee) (y : Y)
    (ρ : Proof),
    M47_select alg cov role id skA = some (C, y, ρ) →
      M13_StakeOk cov.snapshot (cov.params role) C

/-- M-46, M-72. The committee is in strictly ascending id order, so no node appears twice. -/
def M72_DistinctAscending (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (s : Snapshot) (rp : RoleParams) (y : Y) (C : Committee),
    M20_SnapshotWellFormed s → M46_committeeFrom alg s rp y = some C → C.Pairwise (· < ·)

/-! ## The feasibility check -/

/-- M-17. The check passes exactly when a valid committee exists. Assumes `SizesOdd`. -/
def M17_FeasibilityIsExistence (s : Snapshot) (rp : RoleParams) : Prop :=
  SizesOdd rp →
    (M17_feasible s rp = true ↔ ∃ C : Committee, C.Sublist s.eligible ∧ M13_Valid s rp C)

/-- M-59. If the check passes, some selection of eligible nodes passes `select`'s test. -/
def M59_FeasibleGivesQualifyingSubset (s : Snapshot) (rp : RoleParams) : Prop :=
  M17_feasible s rp = true → ∃ C : Committee, C.Sublist s.eligible ∧ qualifies s rp C = true

/-! ## What a verifier learns -/

/-- M-53. Once `row*` is found, checks (a) and (b) of `verify_selection` always pass. -/
def M53_ChecksABNeverFail (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (s : Snapshot) (rp : RoleParams) (y : Y) (rowStar : Nat),
    firstRow alg s rp y = some rowStar →
      M53_checkA alg s rp y rowStar = true ∧ M53_checkB alg s rp y rowStar = true

/-- M-61, M-65. An accepted committee is the one computed from the on-chain values and `y`. -/
def M65_CommitteeFromPublicAndY (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (cov : Covenant PK Rand) (role : Role) (id : CovId) (pkA : PK) (y : Y) (ρ : Proof)
    (self : NodeId) (C : Committee),
    M54_verifySelection alg cov role id pkA y ρ self = some C →
      M46_committeeFrom alg cov.snapshot (cov.params role) y = some C

/-- M-63. An accepted committee qualifies, and no earlier candidate does. -/
def M63_NoSkipping (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (cov : Covenant PK Rand) (role : Role) (id : CovId) (pkA : PK) (y : Y) (ρ : Proof)
    (self : NodeId) (C : Committee),
    M54_verifySelection alg cov role id pkA y ρ self = some C →
      ∃ row, row < alg.rMax ∧ C = M45_candidate alg cov.snapshot (cov.params role) y row ∧
        qualifies cov.snapshot (cov.params role) C = true ∧
        ∀ k, k < row →
          qualifies cov.snapshot (cov.params role)
            (M45_candidate alg cov.snapshot (cov.params role) y k) = false

/-- M-62. Two accepted selections for one Covenant, role and key share `y` and the committee. -/
def M62_OneDrawPerCommittee (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  M42_VRFUnique alg.vrf →
    ∀ (cov : Covenant PK Rand) (role : Role) (id : CovId) (pkA : PK) (y y' : Y) (ρ ρ' : Proof)
      (self self' : NodeId) (C C' : Committee),
      M54_verifySelection alg cov role id pkA y ρ self = some C →
        M54_verifySelection alg cov role id pkA y' ρ' self' = some C' → y = y' ∧ C = C'

/-- M-06. Any accepted committee is the one `select` returns for the Author's key. -/
def M06_MemberVerifiesMandated (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  M42_VRFUnique alg.vrf → VRFCorrect alg.vrf →
    ∀ (cov : Covenant PK Rand) (role : Role) (id : CovId) (skA : SK) (y : Y) (ρ : Proof)
      (self : NodeId) (C : Committee),
      cov.pkA = alg.vrf.pkOf skA →
        M54_verifySelection alg cov role id cov.pkA y ρ self = some C →
          ∃ ρ', M47_select alg cov role id skA = some (C, y, ρ')

/-! ## Messages -/

variable [DecidableEq PK]

/-- M-49. Every message `send` builds carries the same id, role, `y` and proof. -/
def M49_SameProofForAll (CovId Y Proof D : Type) : Prop :=
  ∀ (id : CovId) (role : Role) (y : Y) (ρ : Proof) (C : Committee) (d : Nat → D),
    ∀ tm ∈ M48_send id role y ρ C d,
      tm.2.id = id ∧ tm.2.role = role ∧ tm.2.y = y ∧ tm.2.proof = ρ

/-- M-37. The position `receive` returns is the receiving node's own. -/
def M37_PositionIsOwn (D : Type) (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (chain : Chain PK Rand CovId) (self : NodeId) (sender : PK) (m : Message CovId Y Proof D)
    (C : Committee) (j : Nat) (d : D),
    M50_receive alg chain self sender m = some (C, j, d) →
      M10_memberAt C j = some self ∧ d = m.d

/-- M-64. Acceptance and the committee do not depend on the data a message carries. -/
def M64_SelectionIgnoresData (D : Type) (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (chain : Chain PK Rand CovId) (self : NodeId) (sender : PK) (m : Message CovId Y Proof D)
    (d' : D),
    (M50_receive alg chain self sender m).map (·.1)
      = (M50_receive alg chain self sender { m with d := d' }).map (·.1)

/-- Not stated in the NDP. An honest Author's messages are all accepted by their addressees. -/
def HonestRunAccepted (D : Type) (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  VRFCorrect alg.vrf →
    ∀ (chain : Chain PK Rand CovId) (cov : Covenant PK Rand) (id : CovId) (role : Role)
      (skA : SK) (C : Committee) (y : Y) (ρ : Proof) (d : Nat → D),
      chain.covenant id = some cov → cov.pkA = alg.vrf.pkOf skA →
        M20_SnapshotWellFormed cov.snapshot →
          M47_select alg cov role id skA = some (C, y, ρ) →
            ∀ tm ∈ M48_send id role y ρ C d,
              ∃ j, M10_memberAt C j = some tm.1 ∧
                M50_receive alg chain tm.1 cov.pkA tm.2 = some (C, j, d j)

/-- Not stated in the NDP. An accepted message was sent by the Covenant's Author. -/
def AcceptedWasSentByAuthor (D : Type) (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ (T : Transport PK (Message CovId Y Proof D)), M40_Authenticity T →
    ∀ (chain : Chain PK Rand CovId) (self : NodeId) (sender : PK) (m : Message CovId Y Proof D)
      (out : Committee × Nat × D),
      T.delivered self sender m → M50_receive alg chain self sender m = some out →
        ∃ cov, chain.covenant m.id = some cov ∧ T.sent cov.pkA self m

/-- M-01. All accepted messages for one Covenant and role give the same committee. -/
def M01_AuthorCannotChoose (D : Type) (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  M42_VRFUnique alg.vrf →
    ∀ (adv : MaliciousAuthor PK Rand CovId Y Proof D) (chain : Chain PK Rand CovId)
      (cov : Covenant PK Rand) (id : CovId) (role : Role),
      chain.covenant id = some cov → cov.pkA = adv.pkA →
        ∀ tm ∈ adv.messages cov.r, ∀ tm' ∈ adv.messages cov.r,
          tm.2.id = id → tm'.2.id = id → tm.2.role = role → tm'.2.role = role →
            ∀ out out' : Committee × Nat × D,
              M50_receive alg chain tm.1 adv.pkA tm.2 = some out →
                M50_receive alg chain tm'.1 adv.pkA tm'.2 = some out' → out.1 = out'.1

end AuthorDrivenCommitteeSelection
