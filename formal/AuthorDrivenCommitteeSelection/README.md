# Author-Driven Committee Selection: Lean walkthrough

A commentary on the Lean files, one section per file, in the order the files build on each other. Read it with the Lean open.

The formalisation follows [ndp-draft-xxxx.md](../../ndp-draft-xxxx.md) at commit `e5cd03f` (pull request 6). Section names and line numbers below refer to that file.

**Status.** The formalisation has 37 definitions, 6 assumptions and 24 claims. All 24 claims are proved, each under the assumptions it names, with 16 helper lemmas. Lean also checks 29 worked examples. The parts of the NDP that have no Lean are listed under [What is not in the Lean](#what-is-not-in-the-lean). A proof shows that a Lean statement follows from the Lean definitions. Whether the definitions say what the NDP means is for a human reader to judge.

| File | Holds | Follows these parts of the NDP |
|---|---|---|
| [Basic.lean](Basic.lean) | Roles, committees, the snapshot, a valid committee, the creation check | Symbols, Committee Requirements |
| [Interfaces.lean](Interfaces.lean) | The VRF, the committed algorithm, the chain, the transport, and what is assumed of them | Public Commitments, Interface, Selection step 1 |
| [Protocol.lean](Protocol.lean) | `select`, `send`, `verify_selection`, `receive` | Selection, Sending, Receiving, Verification |
| [Properties.lean](Properties.lean) | The claims about the protocol, as statements | Abstract, Motivation, Rationale, Security Considerations |
| [Probabilities.lean](Probabilities.lean) | The probability formula and the claims about it | Selection Probabilities, Number of Candidates, Physical or Virtual Seats |
| [Proofs.lean](Proofs.lean) | The proofs | |
| [Checks.lean](Checks.lean) | A worked example and the NDP's tables | The examples in Committee Requirements and Number of Candidates |

Three conventions:

- **Labels.** This NDP in particular has no labels (unlike others), so each sentence that defines behaviour or makes a claim has a provisional label such as `M-01`, numbered in document order. A Lean name starts with its label, for example `M47_select`. The letter `M` stands for nothing: `R`, `A` and `P` (rule, assumption, property) are left for the NDP's author to hand out (Q01). A name with no label is something the NDP does not state.
- **Claim and proof have the same name.** `M01_AuthorCannotChoose` in `Properties.lean` is the claim. `m01_authorCannotChoose` in `Proofs.lean` is its proof.
- **`none` is failure.** Where the NDP returns `FAIL` or `⊥`, the Lean returns `none` (Q12).
- **`Qxx` is an open point.** They are listed under [Open points](#open-points).

## Basic.lean

The words the other files use. Nothing here has behaviour.

- `Role`: the two roles, `W` for Watchers and `H` for Holders. The procedure is the same for both and only the parameters differ (line 43).
- `NodeId`: a node id is a natural number. "Ascending node id" needs an order, and that is all the Lean uses (Q18).
- `Committee`: an ordered list of node ids (line 53).
- `M10_memberAt`: the member at position `j`. Positions count from 1, as in the NDP, so position 0 gives `none`.
- `Snapshot`: what the registry fixes at `bCreate` (line 97). It has the eligible node ids and each node's stake.
- `M20_SnapshotWellFormed`: the eligible ids are listed in strictly ascending order. This is how a list says "set of nodes, each with a unique id". It is a condition on the input, and `M72_DistinctAscending` and `HonestRunAccepted` need it.
- `M11_stakeOf`: the stake of a group of nodes is the sum of their stakes.
- `RoleParams`: one role's requirements (lines 56 and 96). `sizes` is `SIZES`, `minStake` is `S`, and `p` gives each node's selection threshold `pᵢ`.
  - The threshold is a whole number. A node is drawn when its selection value is below it, and both are counted in units of `1/scale` (see `Algorithm`). The NDP gives `pᵢ` as a real number and leaves the conversion to the committed algorithm (open point Q09).
- `SizesOdd`: every size in `SIZES` is `2t + 1`. This is an assumption. The NDP defines a valid committee as having `2t + 1` members, and all its example sizes are odd, but it does not say so of `SIZES` itself (Q07). The two claims about sizes, `M03_SizeAdmissibleAndOdd` and `M17_FeasibilityIsExistence`, assume it.
- `M14_corruptionBound` and `M08_reconstructionThreshold`: `t = (n − 1) / 2` and `t + 1`. Only the example tables in `Checks.lean` and `M70_AtMostTCorrupted` use them.
- `M13_SizeOk`, `M13_StakeOk`, `M13_Valid`: the NDP's valid committee (lines 70 and 71). The size is `2t + 1` and in `SIZES`, and the stake is at least `S`.
- `topStakes`: the sum of the `n` highest stakes, found by sorting the stakes from highest down and adding the first `n`.
- `M17_feasible`: the creation check (line 82). It passes when, for some `n` in `SIZES`, there are at least `n` eligible nodes and the `n` highest stakes reach `S`.
  - The check does not ask for `n` to be odd. It agrees with `M13_Valid` because of `SizesOdd`.

## Interfaces.lean

The four things the NDP relies on and does not define. Each is a record of operations, with nothing said about how they work. What is assumed about them comes as separate named statements. The documents the NDP cites for these and that are not available are treated the same way (Q02).

The types `PK`, `SK`, `Rand`, `CovId`, `Input`, `Y`, `Proof` and `D` are left open. No result depends on what a key, an output or a piece of data is.

### The VRF

- `VRF`: three operations. `pkOf` gives the public key for a secret key, `eval` gives an output and a proof, `verify` checks a proof. The NDP names `pkA` and `skA` and does not say how they are related, so `pkOf` is a reading choice.
- `M42_VRFUnique`: for one key and one input, only one output can verify (line 183). This is an assumption.
  - It is absolute. A real VRF makes a second output infeasible to find, not impossible.
  - It covers every public key, including one a dishonest Author made up.
- `VRFCorrect`: an honestly made output and proof verify. This is an assumption the NDP does not state (Q19). Without it an honest Author's messages could be rejected.

### The committed selection algorithm

- `Algorithm`: the parts that are the same for every Covenant (lines 176 to 195).
  - `vrf` is the VRF.
  - `encodeInput` builds the input `I = role ∥ r ∥ pkA ∥ id`.
  - `u y row i` is node `i`'s selection value for candidate `row`. It is any function of `y`, the row and the node. The hash and the byte formats are not modelled.
  - `scale` is the denominator of selection values and thresholds.
  - `rMax` is `Rₘₐₓ`.
- `UnitInterval`: every selection value is below `scale`, so it lies in `[0, 1)`.
- `EncodingInjective`: two different (role, `r`, key, id) never give the same VRF input.
  - Both are written down because the NDP says them. No proof uses either: the results compare two checks of the same input, so they never need two inputs to differ.

### The chain

- `Covenant`: what is on the chain for one Covenant (lines 84 to 103). It has the Author's key `pkA`, the randomness `r`, the snapshot, and each role's requirements.
  - `r` is simply a value that is there. Which block it comes from, and whether anyone could predict or influence it, is not modelled (Q11).
  - The calling protocol's commitment `h` is left out, because the NDP does not interpret it (line 91, Q13).
- `Chain`: looks up a Covenant by id. There is one chain and every party reads the same one, so forks and reorganisations are not modelled.

### The transport

- `Transport`: described by two facts, what was `sent` and what was `delivered` (lines 160 to 163).
- `M40_Authenticity`: whatever is delivered was sent by that sender, to that node, unchanged (line 168). This is an assumption.
  - Confidentiality (line 167) is not written down. It is about what a party learns, which this model does not cover.

## Protocol.lean

The protocol itself. Every definition is a function Lean can run, and `Checks.lean` runs them.

### Candidates and the first match

- `M45_candidate`: candidate number `row`. It keeps the eligible nodes whose selection value for that row is below their threshold (line 191). It filters the snapshot's list, so the candidate comes out in ascending id order.
- `qualifies`: the test `select` applies to a candidate (line 193). The size is in `SIZES` and the stake is at least `S`. Like the NDP's wording, it does not test for an odd size.
- `firstRow`: the lowest row whose candidate qualifies, searching rows `0` to `Rₘₐₓ − 1`. The NDP counts rows from 0 and does not say whether the bound is inclusive (Q18).
- `M46_committeeFrom`: that row's candidate. This is the committee that the on-chain values and `y` determine. It takes no other input, and both the Author and every node compute it.

### The Author: `select` and `send`

- `M47_select` (lines 172 to 195): evaluates the VRF once on `role ∥ r ∥ pkA ∥ id`, then returns `M46_committeeFrom` for that output, with `y` and the proof.
  - It evaluates with `skA` on an input that names `cov.pkA`. That the two belong together is not checked here. The claims that need it say so (`cov.pkA = alg.vrf.pkOf skA`).
- `Message`: `(id, role, y, proof, d)`. A message does not carry a committee, a row number or a position. Each node works those out for itself, and most of the results follow from this.
- `M48_send` (lines 199 to 207): one message per position, addressed to the member at that position. `d` gives the calling protocol's data for each position, counted from 1.

### A node: `verify_selection` and `receive`

- `M53_checkA`, `M53_checkB`, `M53_checkC`: the three checks of verification step 3 (lines 224 to 226). (a) every candidate before `row*` fails, (b) candidate `row*` qualifies, (c) the checking node is in candidate `row*`.
- `M54_verifySelection` (lines 220 to 230): checks the VRF proof on the rebuilt input, finds `row*` with `firstRow`, runs the three checks, and returns candidate `row*`.
  - The node finds `row*` itself, so checks (a) and (b) can never fail (`M53_ChecksABNeverFail`). They are kept because the NDP lists them (Q21).
- `M50_receive` (lines 211 to 218): rejects unless the Covenant exists, the sender is its Author, and the selection verifies. Otherwise it returns the committee, the node's position in it, and the message's data.
  - A message whose id names no Covenant is rejected. The NDP does not cover that case (Q16).
  - The sender is compared with the Covenant's `pkA` directly. The NDP does not say how a sender is identified (Q10).

## Properties.lean

The claims about the protocol. Nothing in this file is proved: each claim is a named statement, and its proof is in `Proofs.lean`. This is the file most worth a reviewer's time, because a proof is only as good as the statement it proves.

### Adversaries

- `MaliciousAuthor`: a dishonest Author. `pkA` is its key, a plain value, so it is fixed without seeing `r`. `messages` is a function of `r`: everything the Author sends, as (destination node, message) pairs, chosen in any way once `r` is known.
  - This is how the Lean writes "committed before `r` is known" (line 103). It covers any `y`, any proof, any data, sent to any nodes, any number of times.
  - It does not cover an Author who registers several Covenants and keeps the best draw (line 314).
- `M70_AtMostTCorrupted`: at most `t` members are corrupted (line 332). It is an assumption for the calling protocol, and nothing here uses it.

### What `select` returns

- `M03_SizeAdmissibleAndOdd`: a selected committee has an odd, admissible size. Proved, assuming `SizesOdd`.
- `M04_MinStakeEnforced`: a selected committee has stake at least `S`. Proved, with no assumption.
- `M72_DistinctAscending`: the members are in ascending id order, so no node appears twice. Proved, for a well-formed snapshot.

### The feasibility check

Here `C.Sublist s.eligible` says `C` is some of the eligible nodes, in the snapshot's order.

- `M17_FeasibilityIsExistence`: the check passes exactly when a valid committee exists. Proved, assuming `SizesOdd`.
- `M59_FeasibleGivesQualifyingSubset`: if the check passes, some group of eligible nodes passes `select`'s test. Proved, with no assumption. It does not say `select` finds such a group within `Rₘₐₓ` candidates. That is a matter of probability.

### What a verifier learns

Each of these is about `verify_selection` returning a committee `C`.

- `M53_ChecksABNeverFail`: once `row*` is found, checks (a) and (b) pass. Proved, with no assumption.
- `M65_CommitteeFromPublicAndY`: `C` is `M46_committeeFrom` of the on-chain values and `y`. Proved, with no assumption. Nothing else in the message or about the sender enters.
- `M63_NoSkipping`: `C` is a candidate that qualifies, below `Rₘₐₓ`, and every earlier candidate fails. Proved, with no assumption.
- `M62_OneDrawPerCommittee`: two accepted selections for the same Covenant, role and key have the same `y` and the same committee, whichever nodes checked them. Proved, assuming uniqueness.
- `M06_MemberVerifiesMandated`: if the Covenant's key belongs to `skA`, an accepted `C` is the committee `select` returns for `skA`. Proved, assuming uniqueness and correctness.
  - "The committee the protocol mandates" (line 30) is read as "what `select` computes".

### Messages

- `M49_SameProofForAll`: every message `send` builds has the same id, role, `y` and proof. Proved, with no assumption.
- `M37_PositionIsOwn`: the position `receive` returns is the receiving node's own place in the committee, and the data is the message's data. Proved, with no assumption.
- `M64_SelectionIgnoresData`: replace a message's data with anything else and `receive` accepts or rejects as before, with the same committee. Proved, with no assumption.
- `HonestRunAccepted`: if an honest Author runs `select` and `send`, every addressee accepts its message and gets the same committee, its own position and that position's data. Proved, assuming correctness and a well-formed snapshot.
  - The NDP does not state this. A protocol in which honest messages were rejected would be broken.
- `AcceptedWasSentByAuthor`: if a message was delivered and accepted, the Covenant's Author sent it to that node. Proved, assuming authenticity. The NDP does not state this either.
- `M01_AuthorCannotChoose`: the main claim. Proved, assuming uniqueness. In plain words:

  ```
  ASSUME  the VRF is unique.
  TAKE    any dishonest Author, any chain, any Covenant, any id, any role.
  IF      the chain holds that Covenant under that id
  AND     the Covenant was registered with the dishonest Author's key
  THEN    for any two (node, message) pairs the Author sends after seeing r:
          IF    both messages name this id and this role
          AND   the first node accepts its message and gets (C, j, d)
          AND   the second node accepts its message and gets (C′, j′, d′)
          THEN  C = C′.
  ```

  In the Lean, `tm` and `tm'` are the two pairs. `tm.1` is the destination node and `tm.2` is the message. `out.1` is the committee.
  - It means that once `r` is known the Author has no choice left. Whatever it sends, at most one committee is ever accepted for that Covenant and role.
  - It does not say the one committee is random or fair. That needs `r` to be unpredictable when the key is fixed, which is not modelled.
  - It does not say any message is accepted. The Author can send to only some members, or send nothing.
  - It covers the committee only, not the position or the data.

Each role is treated alone. Nothing relates the Watchers' committee to the Holders' (Q14).

## Probabilities.lean

The NDP's formulas over the real numbers. **This file is not connected to the protocol.** `select` uses the thresholds in `RoleParams.p`, which are simply given, and nothing says they were computed from the formula here. So the protocol results hold for any thresholds, and the results below are about the formula alone. "Expected seats" below is a sum of the `pᵢ`: that such a sum is an expectation is a fact of probability, which is not modelled. The splitting claims are read for one candidate, with `λ` and `stakeₘᵢₙ` fixed (Q15).

### Selection Probabilities

- `M23_selectionProbability`: `pᵢ = 1 − exp(−λ · stake(i) / stakeₘᵢₙ)` (lines 107 to 111).
- `stakeMin`: the lowest stake among the eligible nodes.
- `midpointTimesTwo`: the smallest admissible size plus the largest. It is twice the midpoint, to stay in whole numbers. The midpoint is read as (smallest + largest) / 2 (Q08).
- `M24_Calibrated`: `λ` is calibrated when the probabilities add up to the midpoint of `SIZES`.
- `EnoughNodes`: there are more eligible nodes than the midpoint of `SIZES`. This is an assumption. Every `pᵢ` is below 1, so the probabilities of `n` nodes add up to less than `n`, and no `λ` reaches the midpoint without it. The creation check does not ensure it (Q08).
- `M24_CalibrationExists`: a calibrated `λ` exists. It assumes `EnoughNodes` and positive stakes. Proved.
- `M25_SplittingIdentity`: `1 − ∏ exp(−λ sⱼ / stakeₘᵢₙ) = 1 − exp(−λ s / stakeₘᵢₙ)` when the parts `sⱼ` add up to `s` (lines 115 to 119). A stake split into parts is selected as often as the whole. Proved.
- `M26_SplitGainsExpectedSeats`: a stake split into two positive parts has a strictly larger sum of probabilities than the whole. Proved. The NDP says as much: splitting can still win several seats (line 119).
- `M27_GrowsWithStake`: more stake gives a larger `pᵢ` (line 121). Proved.
- `M28_BelowOne`: `pᵢ` is below 1 (line 121). Proved.
- `M30_UnitIndependent`: the formula does not depend on the unit of stake (line 123). Proved.

### Physical or Virtual Seats

- `M73_SeatBound`: however a stake is split, the probabilities add up to at most `λ · stake / stakeₘᵢₙ` (line 343). Proved. It limits what `M26` allows.
- `M74_CapBound`: with a cap of `k` seats per node, `t + 1` seats take at least `⌈(t + 1)/k⌉` nodes (line 345). Proved.

### Number of Candidates

- `M57_tailProbability`: `(1 − q)^R`, the chance of needing more than `R` candidates when each qualifies with chance `q`. It is a formula over the rationals, so `Checks.lean` can compute it exactly. That it is a probability is not modelled.

## Proofs.lean

Lean has checked every proof here, and the Lean has no `sorry`, no `axiom` and no `native_decide`. Every theorem depends on at most the three standard axioms `propext`, `Classical.choice` and `Quot.sound`. The notes below say how each argument goes.

### Helper lemmas: candidates and the first match

These turn "the function returned a value" into the facts that must then hold. Most later proofs unpack one or two of them and read the claim off.

- `qualifies_iff`: `qualifies` is true exactly when the size is in `SIZES` and the stake reaches `S`.
- `firstRow_eq_some_iff`: `firstRow` returns `row` exactly when `row` qualifies, is below `Rₘₐₓ`, and every earlier row fails.
- `m53_checksABNeverFail`: read straight off the previous lemma. It sits here because the next lemma uses it.
- `verifySelection_eq_some_iff`: `verify_selection` returns `C` exactly when the proof verifies, `firstRow` finds a row, the node is in that row's candidate, and that candidate is `C`.
- `select_eq_some`: if `select` succeeds, `y` and the proof are the VRF's own output and the committee is the first qualifying candidate.

### What `select` returns

- `m03_sizeAdmissibleAndOdd`: the first row qualifies, so the size is in `SIZES`, and `SizesOdd` makes it odd.
- `m04_minStakeEnforced`: the first row qualifies, and the stake half of `qualifies` is the claim.
- `m72_distinctAscending`: a candidate is a filter of the snapshot's list, and filtering an ascending list leaves it ascending.

### What a verifier learns

- `m65_committeeFromPublicAndY` and `m63_noSkipping`: both read off `verifySelection_eq_some_iff` and `firstRow_eq_some_iff`.
- `m62_oneDrawPerCommittee`: both nodes checked a proof against the same key and the same input. Uniqueness makes the two `y` equal. The committee is computed from `y` and on-chain values alone, so the committees are equal.
- `m06_memberVerifiesMandated`: correctness says the honest output verifies. Uniqueness then makes any accepted `y` equal to it. So the accepted committee is the one `select` computes.

### Messages

- `receive_eq_some`: if `receive` succeeds, the Covenant exists, the sender is its Author, `verify_selection` returned the committee, and the position and data are as computed.
- `m49_sameProofForAll`: each message is built from the same four values.
- `m37_positionIsOwn`: the node passed check (c), so it is in the committee, and looking up the index of a member gives that member back.
- `m64_selectionIgnoresData`: `receive` only copies the data into its result.
- `acceptedWasSentByAuthor`: `receive` accepted, so the sender is the Covenant's Author. Authenticity says a delivered message was sent by its named sender.
- `honestRunAccepted`: follows one message through all four functions. `select` returned the VRF's own output, so correctness makes the proof verify. The addressee is in the committee, so check (c) passes. The snapshot lists each id once, so the committee does too, and the index of the addressee is the position the message was built for.
- `m01_authorCannotChoose`: unpack the two successful `receive` calls. Both read the same Covenant, so both ran `verify_selection` with the same key, role and id. Apply `m62`.
  - The proof never uses that the messages came from the adversary, or that the Covenant is registered under its key. `receive` already rejects any sender who is not the Covenant's Author. So the result is stronger than its wording.

### The feasibility check

The longest argument in the file.

- `take_sum_le_cons_take`: in a list sorted from highest down, dropping the first entry cannot raise the sum of the first `k`.
- `sublist_sum_le_take_sum`: in such a list, no selection of `n` entries out-sums the first `n`.
- `feasible_iff`: what `M17_feasible` tests, as a statement.
- `feasible_iff_exists_qualifying`: the check passes exactly when some group of eligible nodes passes `select`'s test.
  - If the check passes for size `n`, the `n` nodes with the highest stakes are such a group.
  - If some group of `n` nodes qualifies, its stake is at most that of the top `n` (previous lemma), so the top `n` reach `S` too.
- `m59_feasibleGivesQualifyingSubset`: one direction of the previous lemma.
- `m17_feasibilityIsExistence`: with odd sizes, "passes `select`'s test" and "is a valid committee" are the same thing.

### Selection probabilities and seats

- `prod_exp_eq_exp_sum`: a product of exponentials is the exponential of the sum.
- `m25_splittingIdentity`: the previous lemma, rewritten.
- `m73_seatBound`: `1 − e⁻ˣ ≤ x` for each part, then add up.
- `m74_capBound`: the seats add up to at most `k` times the number of nodes, and the rest is whole-number division.
- `m26_splitGainsExpectedSeats`: write `x` and `y` for the two exponentials, both strictly between 0 and 1. Then `(1 − x)(1 − y) > 0`, which rearranges to `1 − xy < (1 − x) + (1 − y)`.
- `m27_growsWithStake`: the exponential is strictly increasing, so a larger stake gives a smaller `exp(−λ · stake / stakeₘᵢₙ)`.
- `m28_belowOne`: an exponential is positive.
- `m30_unitIndependent`: the unit cancels in `stake / stakeₘᵢₙ`.
- `sum_selectionProbability_lt_length`: probabilities that are each below 1 add up to less than their number. This is why `EnoughNodes` is needed.

### Calibration

The sum of the probabilities starts at 0, rises continuously with `λ`, and gets above the midpoint. So it passes through the midpoint.

- `continuous_sum_selectionProbability`: the sum is continuous in `λ`.
- `sum_selectionProbability_zero`: at `λ = 0` every probability is 0.
- `length_mul_le_sum_selectionProbability`: if every stake is at least `m`, each probability is at least `1 − e^(−λ)`, so `n` of them add up to at least `n · (1 − e^(−λ))`.
- `exists_calibrated`: for any target strictly between 0 and `n`, some `λ > 0` hits it. A large enough `λ` puts the sum above the target by the previous lemma, and the intermediate value theorem does the rest.
- `stakeMin_pos_and_le`: with positive stakes, `stakeₘᵢₙ` is positive and no eligible stake is below it.
- `m24_calibrationExists`: `EnoughNodes` puts the midpoint strictly between 0 and the number of nodes, so `exists_calibrated` applies.

## Checks.lean

Concrete cases, each computed by Lean. One case does not prove a general claim.

### A toy run

- `toyOutput`, `toyAlg`: a toy VRF and algorithm over natural numbers. The public key is the secret key plus 100. The output is `r + pk + id`, plus 1 for the Holders. The selection value is `(y + 7·row + 3·i) mod 10`, in tenths, and `Rₘₐₓ` is 4. It has no security. It is there so the functions can run.
- `toySnapshot`, `toyParams`, `toyCovenant`, `toyChain`: six nodes, node `i` with stake `10·i`. Sizes 3 or 5, minimum stake 60, every threshold one half. The Author's key is 101, `r` is 4, and the Covenant has id 8. So `y = 113`.
- `toy_vrf_unique`, `toy_vrf_correct`, `toy_snapshot_wellFormed`, `toy_sizes_odd`, `toy_enough_nodes`: the toy setup meets the assumptions and conditions. So they can all hold at once.
- `toy_feasible`: the creation check passes.
- `toy_first_candidates_fail`: candidates 0 and 1 are `[3, 6]` and `[1, 4]`. Size 2 is not admissible.
- `toy_first_row`, `toy_select`, `toy_committee_valid`: candidate 2 is `[1, 2, 5]`, size 3 and stake 80. `select` returns it, and it is valid.
- `toy_send`: three messages, to nodes 1, 2 and 5.
- `toy_member_accepts`: node 2 accepts and gets the committee, position 2 and its data.
- `toy_nonmember_rejects`, `toy_wrong_output_rejected`, `toy_outsider_rejected`: node 3 rejects the same message, a different `y` is rejected, and the right message from another sender is rejected.
- `toyTransport`, `toy_transport_authentic`: a transport that meets the authenticity assumption and does deliver a message.
- `toy_holders_draw`: the Holders' `y` is 114. The role is part of the VRF input.

### The NDP's tables

- `exampleWatcherSizes`, `exampleHolderSizes`, `example_watcher_bounds`, `example_holder_bounds`, `example_reconstruction_threshold`: the example sizes give `t` from 2 to 5 and from 6 to 19, as the table says (lines 73 to 80).
- `watchers_midpoint`: the midpoint of the Watchers' example sizes is 8, as the NDP says.
- `table_row_3`, `table_row_9`, `table_row_15`: these rows of the candidates table (lines 232 to 250) are right at exactly `q = 48%`.
- `table_row_6_needs_22`, `table_row_12_needs_43`: at exactly 48%, reaching `10⁻⁶` takes 22 candidates and `10⁻¹²` takes 43. The table says 21 and 42.
- `table_rows_hold_at_48_3`: 21 and 42 are right at `q = 48.3%`, which also rounds to 48%.
- `average_candidates`: `1 / 0.48` is about 2.08, the NDP's "about 2.1 candidates".
- `rmax_128`: with `Rₘₐₓ = 128` the failure chance is below `10⁻³⁶`.

## What is not in the Lean

These parts of the NDP have no Lean. Each needs something this model does not have.

| Needs | Items |
|---|---|
| Probability | That the Author could not influence `r` (M-02). That candidates are independent (M-55). The chance `q` that a candidate qualifies (M-56). That `Rₘₐₓ` is large enough (M-58). |
| Timing | Which block gives `r`, and its finality (M-21). That `h` is posted before `r` is known (M-36). |
| Privacy | The transport's confidentiality (M-39). That non-members learn nothing until `y` is published (M-66). |
| The calling protocol | How the data is built (M-34). Its own checks on the data (M-35, M-68). Accountability during MPC (M-69). |
| Incentives and cost | Registering several Covenants and keeping the best draw (M-67). |
| A model of corruption | Corruption targeted at members after selection, and disclosure of membership (M-71). |
| Cryptographic strength | Post-quantum considerations (M-75). |

Parts of some other items are left out for the same reasons: that draws are independent (M-29, M-43), that `(1 − q)^R` is a probability (M-57), the simulation behind `q ≈ 48%` (M-60), and "attributable on-chain" (M-62). Byte formats, the hash function, the creation of a Covenant and what happens after `FAIL` are not modelled either.

## Open points

Writing the NDP down this precisely raised 21 points. As of 2026-12-21, eleven are raised as review comments on pull request 6, with no reply yet. No answer so far has changed the Lean.

| | Point | Where it stands |
|---|---|---|
| Q01 | Which items are rules, which assumptions, which properties? | The labels here are provisional |
| Q02 | Where are the documents the NDP cites? | Raised on pull request 6, lines 34 and 107 |
| Q03 | Stake splitting: this NDP against NDP-2's P7 | Raised, line 340. NDP-2 is not part of this formalisation |
| Q04 | Is the Watchers' size fixed, and are the Holders always more numerous? | Raised, line 80 |
| Q05 | Are the Holders counted by head or by stake? | Raised, line 343 |
| Q06 | Who can verify a selection, and when is `y` published? | Raised, line 274 |
| Q07 | Must every size in `SIZES` be odd? | Kept as the assumption `SizesOdd` |
| Q08 | When does `λ` exist, and what is the midpoint? | Kept as the assumption `EnoughNodes` |
| Q09 | Who computes `pᵢ`, and to what precision? | Raised, line 191 |
| Q10 | How is `sender` compared with `pkA`? | The Lean's reading stands |
| Q11 | What is assumed about the randomness `r`, and against whom? | Raised, line 103 |
| Q12 | What happens on `FAIL`? | Raised, line 147 |
| Q13 | What does `h` commit to? | Raised, line 91 |
| Q14 | May one node sit in both committees of a Covenant? | Raised, line 183 |
| Q15 | Do the splitting claims hold for the selected committee? | The Lean's reading stands |
| Q16 | What does `receive` do in the cases the NDP does not cover? | Raised, line 211 |
| Q17 | When does membership become public? | Raised with Q06, line 274 |
| Q18 | Small conventions: row and position numbering, number types | The Lean's reading stands |
| Q19 | Is an honest VRF proof always accepted, and how are `pkA` and `skA` related? | Kept as the assumption `VRFCorrect` |
| Q20 | The exact `q` behind the table of candidates | Closed as minor |
| Q21 | Are checks (a) and (b) of `verify_selection` meant to be able to reject? | Open, for review of this formalisation |

To build, see the [README](../README.md) one folder up.
