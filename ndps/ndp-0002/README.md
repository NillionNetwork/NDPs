```
NDP: 2
Title: Network Rules, Security and Properties
Author: Bruno Martins <bruno.martins@nillion.com>
Status: Draft
Category: Informational
Created: 2026-12-08
License: CC0-1.0
Requires: 1
```

# NDP-2: Network Rules, Security and Properties

## Abstract

This NDP defines the security assumptions, requirements and properties of Blacklight powers Nillion Covenants. A covenant seals a secret payload to a committee of Blacklight nodes together with an on-chain release condition. The payload must stay confidential until the condition is met, and then become recoverable by anyone without relying on a trusted party.

The document states the threat model (which parties are trusted and to what degree), the properties the network guarantees (confidentiality before release, integrity of the revealed payload, liveness of release, condition privacy where requested). It is informational: it does not change the protocol, but gives future NDPs a shared baseline against which protocol changes can be evaluated.

## Motivation

Blacklight relies on threshold secret sharing, e2e encryption, on-chain commitments, MPC aggreements and a permissionless reconstruction step. Each of these mechanisms removes a specific trust assumption, but only under specific conditions, for example that fewer than `k` committee members collude, or that enough nodes stay online and observe the condition correctly.

Today these conditions are spread across documentation, SDK behaviour and contract code. 

Without such a statement, it is hard for authors to judge whether a covenant fits their risk tolerance, for node operators to understand what misbehaviour the protocol can and cannot detect, and for protocol designers to tell whether a proposed change (new condition types, voting among nodes, new key-management schemes, private relays) weakens an existing guarantee. This NDP provides that reference.

## Terminology

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY" and "OPTIONAL" in this document are to be interpreted as described in RFC 2119 and RFC 8174.

- **Covenant**: A secret payload sealed to a committee together with a release condition, plus its on-chain state (trigger, escrow, commitment).
- **Author**: The party that creates a covenant: defines the condition and the payload, posts the commitment, hides the condition, and secret shares the payload to the selected **Holders**.
- **Payload**: The secret data or action that a covenant protects until release.
- **Committee**: The **Watchers** or the **Holders** of one covenant, selected by the **Author** (see NDP-4).
- **Commitment**: `keccak256(payload ‖ nonce)`, published at post time. The contract checks the revealed payload against it.
- **Trigger**: The on-chain record that holds the release condition, the commitment and the escrow. It is posted to the `TriggerMarket` contract.
- **TriggerMarket**: The contract on Ethereum that holds covenants: their triggers, commitments, escrow and **Author** keys.
- **NodeRegistry**: The contract on Ethereum that holds the registered nodes: their stake and their keys (see Node Keys).
- **condition**: The predicate that, once true, obliges the **Holders** to release their shares (see R11 and R15). Currently price conditions on supported assets.
- **Watchers**: Committee of nodes that privately track the covenant assigned condition
- **Holders**: Committee of nodes that are responsible to keep their own shares secure and come together when the condition triggers and reconstruct the payload assigned by the **Author**
- **Release Leader**: The **Holder** elected among the **Holders** of a covenant to collect the shares, reconstruct the payload and trigger it.
- **Share**: One piece of the payload, created by the **Author** with threshold secret sharing and encrypted to one **Holder**. Each **Holder** receives exactly one share.
- **Reconstruction threshold (`k`)**: The minimum number of shares needed to reconstruct the payload. Any `k-1` shares reveal nothing about it. With one share per **Holder**, `k` is also the minimum number of **Holders**. In the notation of NDP-4, `k = t + 1`.

## Specification

### Network Assumption

- Distributed gossip network with per-covenant randomly selected committees for Watchers and Holders.
- Members of a committee connect directly to each other, peer to peer.

### Covenant Lifecycle

- Deploy covenant & post commitment
- Author selects the Watchers & Holders committees (see NDP-4)
- Author hides condition & secret shares payload, encrypted to the selected Holders (see NDP-6)
- Watchers evaluate condition through MPC, Holders check Watchers liveness 
- Condition met 
- The Watchers elect a leader (privately)
- Watcher leader reveal condition to Holders 
- Holders verify condition 
- Holders elect Release Leader 
- Release Leader collects shares 
- Reconstruct payload & check commitment 
- Trigger payload

### Network Rules

Assuming all participanting nodes must register stake on Ethereum. And for each covenant deployed by the **Author** there will be:
- A small MPC committee for the **Watchers**, with a size from a set of admissible sizes (see NDP-4)
- A variable, much larger, committee for the **Holders**

- **R1** All nodes participate in one global gossip network.
- **R2** Covenant announcements are shared across the network. Any node can verify them. Selection proofs are sent privately to the members of a committee (see NDP-4). Any node can verify a selection proof once it is disclosed.
- **R3** For each covenant, the **Author** selects the **Watchers** and **Holders** **randomly** from the **entire pool** of nodes, weighted by stake, using public randomness it cannot influence (see NDP-4). The selection is **private**: only the **Author** and the members of a committee learn who its members are.
- **R4** The **Watchers** committee is **small**, because **Watchers** run an MPC protocol over the condition. Its size `n = 2t + 1` is taken from a set of admissible sizes (see NDP-4).
- **R5** The **Holders** committee has a **variable** size per covenant, and is always larger than the **Watchers** committee (see NDP-4).
- **R6** Each committee exists only for the **life of its covenant**, from selection until reveal, cancellation or expiry.
- **R7** A node MAY be a member of committees for **many covenants** at the same time.
- **R8** Messages private to a committee and sent between its members (MPC rounds, shares sent to the **Release Leader**) MUST be **encrypted** and **authenticated**. They MUST be sent over **direct P2P connections** between members, not over gossip. Delivery of the shares from the **Author** to the **Holders** is not covered by this rule: it is defined in NDP-6.
- **R9** The **Watchers** evaluate the condition **jointly through MPC**. No single **Watcher** learns the condition.
- **R10** When the **Watchers** agree that the condition is met, they **reveal the condition** to the **Holders**.
- **R11** A **Holder** MUST verify the revealed condition, and MUST release its shares only if the condition was met.
- **R12** The **Author** encrypts the shares to the selected **Holders**. Each **Holder** receives **exactly one** share. Stake decides the chance of being selected, not the number of shares.
- **R13** No single operator, across its nodes, SHOULD hold more than a **cap** of the seats in one **Holders** committee. The cap MUST be below `k`. How the cap is enforced, and its value, are TBD (see NDP-4).
- **R14** The **Holders** monitor the **liveness** of the **Watchers** of their covenant.
- **R15** After a valid condition reveal, the **Holders** elect a **Release Leader** among themselves. The **Release Leader** collects the shares, reconstructs the payload and triggers it.
- **R16** The reconstructed payload MUST match the **commitment** posted by the **Author** at deploy. A payload that does not match MUST NOT be triggered.

### Security Assumptions

- **A0** At least **X%** of the total registered stake is honest. The value of X is TBD (see Parameters).
- **A1** At least **X%** of the **Holders** of each covenant are honest. A1 holds with high probability given A0, the size of the **Holders** committee, and an adversary that splits its stake in the best possible way (see Parameters).
- **A2** The reconstruction threshold `k` MUST be **above Y%** and **at most X%** of the **Holders** of the covenant. By A1 and R12, dishonest **Holders** alone cannot reconstruct the payload, and honest **Holders** alone can.
- **A3** At most `t` of the `n = 2t + 1` **Watchers** of each covenant are corrupt (see NDP-4), so that the MPC protocol can compute the condition.

### Security Properties

- **P1 Payload confidentiality**: no coalition learns the payload before release.
- **P2 Condition privacy**: no party outside the committee learns the condition.
- **P3 Release safety**: no release while the condition is false, unless a threshold of Watchers and Holders is corrupt.
- **P4 Release liveness**: if the condition holds and enough honest members are online, the payload is revealed within a bounded time.
- **P5 Integrity**: the revealed payload matches the on-chain commitment.
- **P6 Selection unpredictability**: no party can predict a committee before the randomness it is selected from is published, and the **Author** cannot choose it. A block proposer can bias the randomness slightly, by withholding its block (see NDP-4).
- **P7 Stake fairness**: splitting stake across identities gives a bounded gain in expected seats, and no gain in rewards, which are paid by stake.
- **P8 Verifiability**: anyone can check attestations and the reveal from public data, and a selection proof once it is disclosed.
- **P9 Accountability**: each slashable fault has a verifiable proof. Slashing is defined in a separate NDP.

Not protected: metadata, a colluding threshold of nodes, the payload after reveal.

### Parameters

- **X%**: The required honest share of the total registered stake (A0) and of the **Holders** of each covenant (A1).
- **Y%**: Failure Tolerance Threshold. Where above this the security assumptions are broken
- **k**: the minimum number of shares, and so of **Holders**, needed to reconstruct the payload.
- **MIN_STAKE**: the minimum stake to register a node identity. It bounds the gain from splitting stake (see P7). The value is TBD. It is not the same as `stakeₘᵢₙ` in NDP-4, which is the smallest stake among eligible nodes.

### Node Keys

| Key | Type | Where | Used for |
| --- | --- | --- | --- |
| Operator key | secp256k1 | NodeRegistry | Stake, committee connections, signing |
| X-Wing key | X-Wing (ML-KEM-768 and X25519) | NodeRegistry | Encryption to the node (see NDP-6) |
| Transport key | Throwaway | Not registered | Gossip connections (see NDP-5) |

The **Author** has its own keys: an Ethereum key that signs its messages, and a VRF key `pkA` for committee selection (see NDP-4). Both are recorded with the covenant in the `TriggerMarket`.

### Committee Selection

- The selection of the **Watchers** and **Holders** is defined in NDP-4.

## Rationale

The design splits responsibility between two groups: the **Watchers** check the condition, and the **Holders** keep and trigger the payload.

The **Watchers** are a small group that evaluates the condition through MPC. This keeps the condition private from everyone, including the **Watchers** themselves: no **Watcher** knows what it is tracking.

The **Holders** are a larger group that keeps the **Watchers** honest. Before releasing their shares, they verify that the condition was met and that the **Watchers** reported it correctly.

Both groups are selected by the **Author** from public randomness that it cannot influence (see NDP-4). No one in the network can know in advance who will sit on a future **Watchers** or **Holders** committee, and once selected, only the **Author** and the members know. The chance of being selected is weighted by stake.

Each **Holder** receives exactly one share. Counting **Holders** instead of stake keeps the threshold `k` simple to reason about: any `k` **Holders** can reconstruct, and the security of a committee depends only on how many of its members are corrupt. Stake still decides how often a node is selected, and so its rewards.


## Backwards Compatibility

The current blacklight network will migrate over to the new design without interuption and users can only expect an update on their nodes.

## Reference Implementation

n/a

## Security Considerations

n/a

## Changelog

```
2026-12-23 #12 One share per Holder, Author-driven selection (NDP-4), share delivery (NDP-6)
2026-12-23 #12 Committee terms, node keys, P6 randomness bias, MIN_STAKE, header fixes
```

