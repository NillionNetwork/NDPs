```
NDP: xxxx
Title: Author-Driven Committee Selection
Author: <Miguel de Vega> <miguel@nillion.com>
Status: Draft
Category: Standard
Created: 2026-12-16
Requires: 2
License: CC0-1.0
```

# NDP-xxxx: Author-Driven Committee Selection

## Abstract

This NDP specifies how the Author of a Covenant selects a committee locally, so that it can send data directly to the committee members, and how each member verifies that it was selected correctly. The Author must not be able to choose the members. To ensure this, each committee is derived deterministically from a single VRF output, computed by the Author over public randomness (the prevrandao of a future block) that the Author could not influence.

This NDP is a building block. It defines how the Author selects the committee (`select`) and sends each member its data together with a selection proof (`send`), and how each member checks that proof before passing the data on (`receive`, `verify_selection`). It does not define what the Author sends to the committee or how that data is checked: those belong to the calling protocol. The covenant protocol uses it to select both of its committees, the Watchers and the Holders.

## Motivation

The naive way to use VRFs for committee selection is self-selection: each node evaluates its own VRF and is a committee member if the output falls below a public threshold. This approach has three drawbacks:

1. **The committee size is random.** It is a random variable rather than a fixed value. This makes the committee hard to use for MPC, which typically requires a specific number of nodes, for example `n = 2t + 1`.
2. **No stake floor.** There is no way to enforce a minimum total stake held by the members of the selected committee.
3. **The Author does not know the committee.** An additional round of communication is needed for the Author to learn which nodes were selected, before it can send them anything.

This NDP addresses all three by having the Author perform the selection. Because the Author draws whole candidate committees and accepts only the first one that meets the requirements, the committee size is always one of the admissible values in `SIZES`, for example `{5, 7, 9, 11}` for the Watchers, and fits the `n = 2t + 1` structure the MPC protocol needs. The same acceptance rule enforces the minimum stake `S`. And since the Author computes the committee itself, it learns the membership directly and can contact the members straight away, with no extra round.

Letting the Author select the committee is only acceptable if the Author cannot rig it. This NDP defines a selection procedure in which every input is either committed on-chain before the randomness exists or derived deterministically from it, so that any member can verify that the committee is the one the protocol mandates.

## Terminology

Notation follows the parent covenant protocol.

### Generic Notation

A Covenant is served by two committees, and this protocol selects both:

- the **Watchers** `W`, a small committee that holds the condition and watches for it, and
- the **Holders** `H`, a larger committee that holds the payload and releases it once the condition is met.

The selection procedure is the same for both; only its parameters differ. To keep the notation generic, this NDP writes `C` for the committee being selected and drops the role subscript from the parameters: `n` instead of `nW` or `nH`, `stake(C)` instead of the stake of `W` or `H`, and so on. Note that `t` here is the corruption bound; the parent protocol's reconstruction thresholds `tW` and `tH` correspond to `t + 1`. Read `C = W`, `n = nW` when selecting the Watchers, and `C = H`, `n = nH` when selecting the Holders. Where a value applies to one role only, the text says so.

### Symbols

| Symbol       | Meaning                                                                                                                             |
| ------------ | ----------------------------------------------------------------------------------------------------------------------------------- |
| `pkA`, `skA` | The Author's VRF public and secret keys. `pkA` also identifies the Author.                                                          |
| `id`         | The covenant id, assigned by the protocol at `create`.                                                                              |
| `h`          | The calling protocol's commitment to the data the Author will send. Opaque to this NDP.                                             |
| `role`       | The committee being selected: `W` (Watchers) or `H` (Holders).                                                                      |
| `C`          | The committee being selected, `W` or `H`, as an ordered list `C = (i₁, …, iₙ)` of node ids: `iⱼ` is the member in position `j`.     |
| `n`          | Committee size: `nW` or `nH`.                                                                                                       |
| `t`          | Corruption bound. Degree-`t` sharing requires `t + 1` valid shares for reconstruction; the parent protocol calls this `tW` or `tH`. |
| `SIZES`      | Admissible committee sizes for the role, set by the network. See Committee Requirements.                                            |
| `S`          | Minimum total stake of the committee, for the role.                                                                                 |
| `stake(i)`   | Stake of node `i` at block `bCreate`. For a set `U`, $\mathrm{stake}(U) = \sum_{i \in U} \mathrm{stake}(i)$.                        |
| `bCreate`    | The block that contains `create` (when the committee is created).                                                                   |
| `r`          | The public randomness: the prevrandao of block `bCreate + 2`.                                                                       |
| `y`, `ρ`     | The Author's VRF output and its proof, for this role.                                                                               |
| `dⱼ`         | The data the Author sends to member `iⱼ`, defined by the calling protocol. Opaque to this NDP.                                      |

## Specification

### Committee Requirements

A committee is valid when it meets both conditions:

1. **Size.** The number of members is `n = 2t + 1`, with `n` in the admissible sizes `SIZES` for the role. The selected committee runs with corruption bound `t = (n − 1)/2`.
2. **Minimum stake.** The total stake of its members, `stake(C)`, is at least `S`.

For example, the admissible sizes could be:

| Role | `t` | `SIZES` |
| ---- | --- | ------- |
| Watchers | 2 to 5 | `{5, 7, 9, 11}` |
| Holders | 6 to 19 | `{13, 15, …, 39}` |

These ranges are only examples. The network determines the admissible sizes for each role, and they will change as the network grows.

**Feasibility check.** At Covenant creation, the protocol checks that a valid committee exists at the snapshot: for some `n` in `SIZES`, there are at least `n` eligible nodes and the `n` highest stakes add up to at least `S`. If not, the Covenant is rejected.

### Public Commitments

Before the selection randomness exists, the following are fixed on-chain.

Author-generated:

- The Author's VRF public key `pkA`, which also identifies the Author.
- The calling protocol's commitment `h` to the data the Author will send to the committees. This NDP does not interpret it; it only requires that it exists before `r` is known.

Protocol-generated:

- The covenant id `id`, which is unique to the Covenant.
- The requirements for each role: the admissible sizes `SIZES` and the minimum stake `S`.
- The node registry snapshot at block `bCreate`, which fixes for this Covenant the set of eligible nodes, each identified by its unique, stable node id in the NodeRegistry, and their stakes `stake(i)`, read from the stake table.
- The selection algorithm and its version, including the VRF suite, the hash function, canonical encodings, probability calibration (see $\lambda$ below), the conversion of hash outputs into selection values, and the maximum number of candidates `Rₘₐₓ`.
- The rule identifying the randomness block relative to `bCreate`, its chain and the required finality condition.

The public randomness `r` is the prevrandao of that block, and it is also an input to the selection.

Because all of these are committed before `r` is known, the Author cannot adapt any of them to the randomness.

### Selection Probabilities

As in the stake-weighted committee general protocol, node `i` has selection probability

$$p_i = 1 - \exp\left(-\lambda \cdot \frac{\mathrm{stake}(i)}{\mathrm{stake}_{\text{min}}}\right)$$

where `stakeₘᵢₙ` is the minimum stake among eligible nodes, and `λ` is computed from the stakes so that the expected candidate size is the midpoint of the admissible sizes. For the Watchers in the example above, that midpoint is 8:

$$E\left[\,|C_{row}|\,\right] = \sum_i p_i = 8$$

The main reason for this form is that splitting stake does not help. If an operator spreads stake $s$ over identities with stakes $s_1, \dots, s_k$, the probability that at least one of them is selected is

$$1 - \prod_j \exp\left(-\lambda \frac{s_j}{\mathrm{stake}_{\text{min}}}\right) = 1 - \exp\left(-\lambda \frac{s}{\mathrm{stake}_{\text{min}}}\right),$$

the same as for a single node holding $s$. Splitting can still win several seats in the same committee: see [Physical or Virtual Seats](#physical-or-virtual-seats). The form also has three other useful properties:

- $p_i$ grows with stake, close to proportionally while $\lambda \cdot \mathrm{stake}(i)/\mathrm{stake}_{\text{min}}$ is small, and it stays below 1 without needing a cap.
- Each node's draw is independent of the others, so anyone with `y` can evaluate it locally.
- Dividing by `stakeₘᵢₙ` makes the formula independent of the unit stake is measured in.

### Interface

This NDP defines four functions, two for each side.

Two indices are used from here on. The letter `i` denotes a node id in the registry, as in `stake(i)`. The letter `j` denotes a position in the committee, from 1 to `n`. The committee is the ordered list `C = (i₁, …, iₙ)`, so `iⱼ` is the node id of the member in position `j`.

The Author's data for the member in position `j` is `dⱼ`. It is an input from the calling protocol and is opaque to this NDP: it can be shares, seeds, or anything else the calling protocol needs to send to a committee member.

```
Author:
  select(role, id, skA) → (C, y, ρ), or FAIL                 local
  send(id, role, y, ρ, C, (d₁, …, dₙ))                       1 message to each iⱼ

Node:
  receive(sender, m) → (C, j, dⱼ), or ⊥                      on each incoming message
  verify_selection(role, id, pkA, y, ρ, self) → C, or ⊥      local, called by receive
```

All four read the remaining inputs from the chain: `r`, the node registry snapshot, the stakes, and `SIZES` and `S` for the role. `self` is the node id of the node running `receive`.

The full flow, for each committee the Author needs:

1. **The Author selects.** It runs `select` locally. On `FAIL`, no committee is selected: the requirements do not fit the stake distribution at this snapshot, and the calling protocol decides what happens next.
2. **The calling protocol builds the data.** Now that the Author knows `C`, it computes one `dⱼ` for each member `iⱼ`, for example a secret sharing with `n = |C|` shares, where `dⱼ` is the share at index `j`.
3. **The Author sends.** It runs `send`, which hands the transport one message for each member, carrying the selection proof and the data.
4. **Each member receives.** It runs `receive`. If the selection is invalid, the message is rejected. Otherwise `receive` hands `C`, the member's position `j` and `dⱼ` to the calling protocol, which runs its own checks on the data. The node accepts only if both pass.

The calling protocol must:

- **Commit before the randomness.** Post its commitment `h` before `r` is known, so that the Author cannot change the data after seeing the committee.
- **Use the order of `C`.** Where it needs member indices, for example share indices, use each member's position `j` in `C`, so that every member can check its own index against the `C` and `j` that `receive` returns.

This NDP in turn relies on a lower transport protocol, which carries the messages from the Author to the members. The transport is not specified here. This NDP uses it through the following interface:

```
Transport:
  transmit(to, m)               sender: send message m to node `to`
  deliver() → (sender, m)       receiver: message m has arrived from `sender`
```

and requires two properties from it:

- **Confidentiality.** Only node `to` learns `m`.
- **Authenticity.** The receiver gets `m` unchanged, and `sender` is the identity of the party that sent it.

How the transport achieves them, including keys and encryption, direct connections or relay nodes, and retries, is for the transport protocol to define.

### Selection: `select`

The Author runs:

1. **Evaluate one VRF.** Once the randomness block is final, compute a single VRF output `y` with proof `ρ` on the input

   ```
   I = role ∥ r ∥ pkA ∥ id
   (y, ρ) = VRF(skA, I)
   ```

   The VRF output is unique for a given key and input, so the Author has no choice over `y`. Including `role` in the input gives each committee its own independent draw. This NDP sends `y` together with `ρ`. Some VRFs, such as ECVRF (RFC 9381), let `y` be recomputed from `ρ`, but not every VRF does, and naming `y` explicitly keeps the specification independent of the VRF suite. An implementation using such a VRF may omit `y` from the message and recompute it.

2. **Generate candidates deterministically.** For each candidate `row = 0, 1, 2, …` and each eligible node `i`, derive

   ```
   u(i, row) = HashToUnitInterval("committee" ∥ y ∥ row ∥ i)
   ```

   The hash function, the encoding and the conversion to `[0, 1)` are specified by the protocol. Node `i` belongs to candidate $C_{row}$ exactly when `u(i, row) < pᵢ`.

3. **Select the first match.** Compute the size $|C_{row}|$ and the stake $\mathrm{stake}(C_{row})$ of each candidate in order, and select the lowest-index candidate `row*` with $|C_{row*}| \in \mathrm{SIZES}$ and $\mathrm{stake}(C_{row*}) \geq S$. The committee is $C = C_{row^*}$, ordered by ascending node id, with `n = |C|`.

4. **Return** `(C, y, ρ)`. The Author generates candidates until one qualifies. `Rₘₐₓ` is only a safety bound: if none of the first `Rₘₐₓ` candidates qualifies, return `FAIL`.

<!-- TODO: confirm the order of C. Ascending node id is simple; ordering by u(i, row*) would make the order random as well. -->

### Sending: `send`

For each position `j = 1, …, n`, the Author builds the message

```
mⱼ = (id, role, y, ρ, dⱼ)
```

and calls `transmit(iⱼ, mⱼ)`. The VRF output `y` and proof `ρ` are the same for every member; only `dⱼ` differs.

<!-- TODO: reference the transport protocol once it is specified, and confirm that it gives confidentiality and authenticity. -->

### Receiving: `receive`

On a message `m = (id, role, y, ρ, d)` that the transport delivers from `sender`, the node:

1. Reads `pkA` for the Covenant `id` from the chain. If `sender` is not the Author `pkA`, rejects the message.
2. Runs `verify_selection(role, id, pkA, y, ρ, self)`. If it returns `⊥`, rejects the message.
3. Finds its position `j` in `C`, the one with `iⱼ = self`.
4. Returns `(C, j, dⱼ)` to the calling protocol, with `dⱼ = d`.

### Verification: `verify_selection`

The node:

1. Rebuilds `I = role ∥ r ∥ pkA ∥ id` from the on-chain values, and checks that `ρ` is a valid proof that `y` is the VRF output of `pkA` on `I`.
2. Regenerates the candidates from `y` in order, using the committed eligible node ids and their stakes, up to the first one that meets both requirements, `row*`. If none of the first `Rₘₐₓ` does, returns `⊥`.
3. Confirms that:
   - (a) every candidate before `row*` fails the size or the stake requirement,
   - (b) candidate `row*` meets both, and
   - (c) `self` is in $C_{row^*}$.
1. Returns $C = C_{row^*}$, ordered as in `select`, if all checks pass, and `⊥` otherwise.

### Number of Candidates

Candidates are independent given the stakes. Let `q` be the probability that a candidate meets both requirements:

$$q = P\left(|C_{row}| \in \mathrm{SIZES} \land \mathrm{stake}(C_{row}) \geq S\right)$$

The Author needs `1/q` candidates on average, and the probability that more than `R` candidates are needed is `(1 − q)^R`. `Rₘₐₓ` is set large enough that this probability is negligible when `q` is healthy, so that `FAIL` in practice means that `S` and `SIZES` do not fit the stake distribution. The feasibility check only guarantees `q > 0`; `Rₘₐₓ` also covers the case where `q` is positive but very small.

For the Watchers, with 50 nodes and a synthetic heavy-tailed stake distribution, `q ≈ 48%`, so on average about 2.1 candidates are generated:

| Probability of needing more than `R` candidates | `R` |
| ----------------------------------------------- | --- |
| 10⁻³  | 11 |
| 10⁻⁶  | 21 |
| 10⁻⁹  | 32 |
| 10⁻¹² | 42 |
| 10⁻¹⁵ | 53 |

<!-- TODO: choose Rₘₐₓ (for example 128, which gives a failure probability below 10⁻³⁶ at q ≈ 48%). Also decide where the feasibility check runs (on-chain, or maintained by the registry), and how S is chosen so that q stays high as stakes change. -->

## Rationale

### Why the Author Cannot Rig the Committee

Every quantity that determines the committee is either committed on-chain before `r` exists or derived deterministically from `y`. The VRF input binds the draw to the role, to the block, to the Author and to the Covenant: each committee of a Covenant has exactly one draw, a draw cannot be reused across roles, Covenants or Authors, and every attempt is attributable on-chain to the Author's registered key.

Failed candidates are not discarded. Every verifier regenerates them from `y`, so the Author cannot skip a valid candidate in favour of a later one. A single VRF proof therefore covers the selected candidate and all the failed ones before it.

### Separation from the Calling Protocol

Selecting a committee and checking what the Author sends to it are separate concerns. Both have an Author side and a node side, so this NDP defines `select` and `send` on the Author side and `receive` and `verify_selection` on the node side, and the calling protocol defines its own pair, such as dealing shares and checking them against on-chain commitments. A node runs both checks before it accepts.

This keeps the selection independent of the data: it can be specified, implemented and reviewed once, and reused by any protocol that needs an Author-selected committee. The only coupling is the two requirements in Interface: commit before the randomness, and use the order of `C`.

**Alternative considered: a validity predicate.** This NDP could take a predicate from the calling protocol and run it inside `receive`. It was not adopted: it would make this NDP own the accept/reject flow, which belongs to the calling protocol.

### One Procedure for Both Committees

The Watchers and the Holders face the same problem: the Author must learn the committee to send it data, and must not be able to choose it. Using one procedure, with role-specific parameters and the role bound into the VRF input, keeps a single algorithm to specify, implement and verify.

### Privacy

The Author knows the committee, as it must contact its members. Each member holds `y` and can therefore compute the full membership. Non-members and outside observers learn nothing until `y` is published. This relies on the confidentiality of the transport, since `y` travels in every message.

**Alternative considered: hiding membership from members.** A more private version of the protocol is possible, in which each member does not learn who the other members are. It was not adopted: the members need to communicate with each other right away, for example to run the MPC comparison protocol among the Watchers, so withholding this information from them brings little benefit.

## Backwards Compatibility

<!-- TODO: not covered in the source document. Describe how this relates to the parent protocol's select, in which the Author and every node compute (W, H) = select(id, r, stake): does it replace it, run alongside it, or apply only to some Covenants? What changes for node operators, SDKs and contracts? -->

## Reference Implementation or High Level Design

High level flow, run once for each role (`W`, then `H`). The dashed steps belong to the calling protocol.

```mermaid
sequenceDiagram
    participant A as Author
    participant C as Chain
    participant N as Committee member iⱼ
    A-->>C: Commit h (calling protocol)
    Note over C: pkA, id, SIZES and S per role, node snapshot,<br/>stakes, algorithm version, block rule fixed
    Note over C: Randomness block becomes final (prevrandao r)
    A->>A: (C, y, ρ) = select(role, id, skA)
    A-->>A: Build d₁, …, dₙ from C (calling protocol)
    A->>N: send: transmit(iⱼ, mⱼ), with mⱼ = (id, role, y, ρ, dⱼ)
    N->>C: Read committed values
    N->>N: receive: check sender, then verify_selection
    alt Selection valid
        N-->>N: Calling protocol's checks on (C, j, dⱼ)
    else Selection invalid
        N->>N: Reject
    end
```

<!-- TODO: Standard NDPs MUST provide a reference implementation or a full high level design before Final. Link the simulation used for the q ≈ 48% figure, if there is one. -->

## Security Considerations

The selection proof establishes that the announced committee is the first qualifying candidate derived from the committed configuration and the Author's VRF output. End-to-end security against active adversaries additionally depends on the following protections.

### Multiple Registrations and Selective Abandonment

An Author may register multiple Covenants, inspect their committees and proceed only with favourable draws. It may also abandon a single unfavourable draw. The calling protocol should bind each registration to its data, through its commitment `h`, before `r` is known, define which registration is authoritative for a given application operation, and specify activation deadlines and consequences for abandonment.

Covenants are not free, but depending on their cost this trial-and-error attack could still be economically viable.

### Checks on the Delivered Data

A valid selection proof says nothing about the data the Author sends. In particular, it does not establish that secret shares are mutually consistent, belong to a common polynomial of the required degree, or encode the committed data. These properties must be enforced by the calling protocol, for example through verifiable secret sharing and appropriate consistency proofs.

These checks are outside the scope of this NDP, but they are a requirement for its secure integration. Committing individually to arbitrary shares is not enough to establish their mutual consistency.

### Accountability and Active Security During MPC

For the Watchers and Holders, the choice `n = 2t + 1` relies on the surrounding system providing the commitments and verification mechanisms needed to detect and identify malicious behaviour. On-chain commitments to shares bind participants to specific values. Authenticated messages, and suitable proofs or protocol checks, must additionally establish whether their subsequent actions are valid.

The surrounding MPC protocols must specify how detected misconduct is handled, and whether it guarantees completion or permits an accountable abort. Here, `t` denotes the tolerated corruption bound; degree-`t` Shamir sharing requires `t + 1` valid shares for reconstruction.

### Committee Capture and Targeted Corruption

The security assumption is that at most `t` members of each committee are corrupted. The minimum stake does not by itself guarantee this: the probability of exceeding `t` corrupt members must be assessed under the actual stake distribution, eligibility rules and candidate-acceptance conditions.

The Author and every member learn the full committee. The threat model must therefore address corruption targeted at members after selection, or explicitly assume that the corrupted population is fixed beforehand. A malicious Author or member can also disclose membership to outsiders.

### Physical or Virtual Seats

There are two ways to assign the `n` seats of a committee, and neither is free of problems.

- **Physical seats.** Each selected node holds exactly one seat, so the committee has `n` distinct nodes. This spreads the committee over as many machines as possible. The drawback is an incentive to split stake: an operator who spreads its stake over several identities is selected no more often, but can win several seats in the same committee, and so gets closer to the `t` corrupted seats it needs.
- **Virtual seats.** Seats are drawn per unit of stake, so a node can hold several seats and its expected number of seats is proportional to its stake. Splitting stake then brings no gain. The drawback is concentration: a few heavy nodes can hold most of the seats, so that compromising one or two machines is enough to break a committee that nominally has `n` parties.

This NDP uses physical seats. For committees this small, spreading the seats over distinct nodes matters more than exact proportionality to stake, and the calling protocol can treat every member as one party. The gain from splitting is also bounded: however much an operator splits, its expected number of seats cannot exceed the value proportional to its stake, `λ · stake / stakeₘᵢₙ`. The probability of exceeding `t` corrupted members must therefore be assessed assuming that the adversary splits its stake in the best possible way.

A mixed solution is left for further study: virtual seats with a small cap on the number of seats per node. With a cap of `k` seats, breaking a committee takes at least `⌈(t + 1)/k⌉` nodes, and only operators heavy enough to reach the cap gain anything from splitting. A cap of 1 gives the physical seats used here.

### Post-Quantum Considerations

- **Choice of VRF.** ECVRF relies on elliptic-curve discrete logarithms, which Shor's algorithm breaks: a quantum adversary could recover `skA` and forge selection proofs. A post-quantum VRF (lattice- or hash-based) is required. These are not yet standardised and their proofs are kilobytes rather than 80 bytes. The risk is not retroactive: a proof only has to hold while members verify it, so the VRF must be replaced before large quantum computers exist, not years ahead.

- **Choice of verifiable secret sharing.** VSS usually relies on homomorphic commitments such as Pedersen or Feldman, which are also discrete-log based. A quantum adversary breaks Pedersen's binding, letting a dishonest Author open inconsistent shares; Feldman is only computationally hiding, so published commitments could leak the secret later. Post-quantum options are lattice-based homomorphic commitments, or information-theoretic VSS, which `n = 2t + 1` and the chain as broadcast channel make possible. This choice belongs to the calling protocol, but decides whether the system as a whole is post-quantum.

- **Choice of elliptic curve.** Until a post-quantum VRF is available, the choice is edwards25519 or Ed448. Ed448 raises classical security from about 128 to 224 bits but adds no real quantum resistance, since Shor breaks both, and RFC 9381 defines no Ed448 suite. A better answer to "building on broken crypto" is crypto agility: the VRF suite is part of the versioned selection algorithm committed on-chain, so a post-quantum suite can replace it later.

<!-- TODO: decide the curve and suite. Recommendation above: ECVRF-EDWARDS25519-SHA512 now, with a planned migration to a post-quantum VRF. -->

## Changelog

```
2026-12-17 0ab2769 Initial draft
2026-12-17 30ac185 Define the transport interface
```
