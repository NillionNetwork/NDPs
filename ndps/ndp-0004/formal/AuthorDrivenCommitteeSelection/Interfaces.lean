import AuthorDrivenCommitteeSelection.Basic

/-!
# Outside pieces

What the NDP relies on and does not define: the VRF, the committed selection algorithm, the chain
and the transport. Each is an interface, with what is assumed about it as a named statement.

Type parameters: `PK`, `SK` the Author's keys, `Rand` the randomness, `CovId` the covenant id,
`Input`, `Y`, `Proof` a VRF input, output and proof, `D` the calling protocol's data.
-/

namespace AuthorDrivenCommitteeSelection

variable {PK SK Rand CovId Input Y Proof Msg : Type}

/-! ## The VRF -/

/-- M-41. A VRF as an interface: key relation, evaluation and verification. -/
structure VRF (PK SK Input Y Proof : Type) where
  pkOf : SK → PK
  eval : SK → Input → Y × Proof
  verify : PK → Input → Y → Proof → Bool

/-- M-42, assumption. For one key and input, only one output can verify. -/
def M42_VRFUnique (F : VRF PK SK Input Y Proof) : Prop :=
  ∀ pk I y ρ y' ρ', F.verify pk I y ρ = true → F.verify pk I y' ρ' = true → y = y'

/-- Assumption the NDP does not state. An honestly made output and proof verify. -/
def VRFCorrect (F : VRF PK SK Input Y Proof) : Prop :=
  ∀ sk I, F.verify (F.pkOf sk) I (F.eval sk I).1 (F.eval sk I).2 = true

/-! ## The committed selection algorithm -/

/-- M-18. The committed algorithm: VRF, encoding, selection values `u`, scale, `Rₘₐₓ`. -/
structure Algorithm (PK SK Rand CovId Input Y Proof : Type) where
  vrf : VRF PK SK Input Y Proof
  encodeInput : Role → Rand → PK → CovId → Input
  u : Y → Nat → NodeId → Nat
  scale : Nat
  rMax : Nat

/-- M-45, assumption. Every selection value is below `scale`, so it lies in `[0, 1)`. -/
def UnitInterval (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ y row i, alg.u y row i < alg.scale

/-- M-43, assumption. Different role, randomness, key or id never share a VRF input. -/
def EncodingInjective (alg : Algorithm PK SK Rand CovId Input Y Proof) : Prop :=
  ∀ role r pk id role' r' pk' id',
    alg.encodeInput role r pk id = alg.encodeInput role' r' pk' id' →
      role = role' ∧ r = r' ∧ pk = pk' ∧ id = id'

/-! ## The chain -/

/-- M-09, M-12, M-18. What is on the chain for one Covenant. -/
structure Covenant (PK Rand : Type) where
  pkA : PK
  r : Rand
  snapshot : Snapshot
  params : Role → RoleParams

/-- M-19. The chain: an id names at most one Covenant, the same for every reader. -/
structure Chain (PK Rand CovId : Type) where
  covenant : CovId → Option (Covenant PK Rand)

/-! ## The transport -/

/-- M-38. The transport, described by what was sent and what was delivered. -/
structure Transport (Ident Msg : Type) where
  sent : Ident → NodeId → Msg → Prop
  delivered : NodeId → Ident → Msg → Prop

/-- M-40, assumption. Whatever is delivered was sent by that sender, to that node, unchanged. -/
def M40_Authenticity {Ident : Type} (T : Transport Ident Msg) : Prop :=
  ∀ dest s m, T.delivered dest s m → T.sent s dest m

end AuthorDrivenCommitteeSelection
