```
NDP: 2
Title: Network Rules,Security and Properties
Author: Bruno Martins <bruno.martins@nillion.com>
Status: Draft
Type: Informational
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

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY" and "OPTIONAL". 


- **Covenant**: A secret payload sealed to a committee together with a release condition, plus its on-chain state (trigger, escrow, commitment, posted shares).
- **Author**: The party that creates a covenant: defines the condition and the payload, posts the commitment, hides the condition, and secret shares the payload to the elected **Holders**.
- **Payload**: The secret data or action that a covenant protects until release.
- **Committee**: The **Watchers** and **Holders** elected for one covenant.
- **Commitment**: `keccak256(payload ‖ nonce)`, published at post time. The contract checks the revealed payload against it.
- **Trigger**: The on-chain record that holds the layers, the release condition, the commitment and the escrow. It is posted to the `TriggerMarket` contract.
- **condition**: The predicate that, once true, obliges committee nodes to post their shares (currently price conditions on supported assets).
- **Watchers**: Quorum of nodes that privately track the covenant assigned condition
- **Holders**: Quorum of nodes that are responsible to keep their own shares secure and come together when the condition triggers and reconstruct the payload assigned by the **Author**
- **Release Leader**: The **Holder** elected among the **Holders** of a covenant to collect the shares, reconstruct the payload and trigger it.
- **Share**: One piece of the payload, created by the **Author** with threshold secret sharing and encrypted to one **Holder**. A **Holder** MAY receive several shares.
- **Reconstruction threshold (`k`)**: The minimum number of shares needed to reconstruct the payload. Any `k-1` shares reveal nothing about it.

## Specification

### Network Assumption

- Distributed gossip network with per-covenant randomly elected quorums for Watchers and Holders.
- Members of a quorum connect directly to each other, peer to peer.

### Covenant Lifecycle

- Deploy covenant & post commitment
- Watchers & Holders quorums elected
- Author hides condition & secret shares payload, encrypted to the elected Holders 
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
- A fixed sized MPC quorum for the **Watchers**
- A variable, much larger, quorum for the **Holders**

- **R1** All nodes participate in one global gossip network.
- **R2** Covenant announcements, election claims are shared across the network. Any node can verify them.
- **R3** For each covenant, **Watchers** and **Holders** are **randomly** and **privately** elected from the **entire pool** of nodes, weighted by stake, when the covenant is **deployed**.
- **R4** The **Watchers** quorum has a **fixed** size, because **Watchers** run an MPC protocol over the condition.
- **R5** The **Holders** quorum has a **variable** size per covenant, and is always larger than the **Watchers** quorum.
- **R6** Each quorum exists only for the **life of its covenant**, from election until reveal, cancellation or expiry.
- **R7** A node MAY be a member of quorums for **many covenants** at the same time.
- **R8** Messages private to a quorum (MPC rounds, share exchange) MUST be **encrypted** and **authenticated** between members. They MUST be sent over **direct P2P connections** between members, not over gossip.
- **R9** The **Watchers** evaluate the condition **jointly through MPC**. No single **Watcher** learns the condition.
- **R10** When the **Watchers** agree that the condition is met, they **reveal the condition** to the **Holders**.
- **R11** A **Holder** MUST verify the revealed condition, and MUST release its shares only if the condition was met.
- **R12** The **Author** encrypts the shares to the elected **Holders**. Each **Holder** receives a number of shares **in proportion to its stake**.
- **R13** No single **Holder**, and no single operator across its nodes, MAY receive more than a **cap** of the shares of a covenant. The cap MUST be below `k`. The cap value is TBD.
- **R14** The **Holders** monitor the **liveness** of the **Watchers** of their covenant.
- **R15** After a valid condition reveal, the **Holders** elect a **Release Leader** among themselves. The **Release Leader** collects the shares, reconstructs the payload and triggers it.
- **R16** The reconstructed payload MUST match the **commitment** posted by the **Author** at deploy. A payload that does not match MUST NOT be triggered.

### Security Assumptions

- **A0** At least **X%** of the total registered stake is honest. The value of X is TBD (see Parameters).
- **A1** At least **X%** of the **stake** among the **Holders** of each covenant is honest.A1 holds with high probability given A0 and the size of the **Holders** quorum (see Parameters).
- **A2** The reconstruction threshold `k` MUST be **above Y%** and **at most X%** of the **shares** issued for the covenant. By A1 and R12, dishonest **Holders** alone cannot reconstruct the payload, and honest **Holders** alone can.
- **A3** Enough **Watchers** of each covenant are honest to meet the MPC threshold and compute the condition. The threshold is TBD.

### Security Properties

- **P1 Payload confidentiality**: no coalition learns the payload before release.
- **P2 Condition privacy**: no party outside the committee learns the condition.
- **P3 Release safety**: no release while the condition is false, unless a threshold of Watchers and Holders is corrupt.
- **P4 Release liveness**: if the condition holds and enough honest members are online, the payload is revealed within a bounded time.
- **P5 Integrity**: the revealed payload matches the on-chain commitment.
- **P6 Election unpredictability**: no party can predict an election result before the claim.
- **P7 Stake fairness**: splitting stake across identities does not increase expected seats.
- **P8 Verifiability**: anyone can check claims, attestations and the reveal from public data.
- **P9 Accountability**: each slashable fault has a verifiable proof. Slashing is defined in a separate NDP.

Not protected: metadata, a colluding threshold of nodes, the payload after reveal.

### Parameters

- **X%**: The required honest stake of the Holders and Network. 
- **Y%**: Failure Tolerance Threshold. Where above this the security assumptions are broken
- **k**: the minimum number of shares needed to reconstruct the payload. 

### Elections

- The election mechanism will is defined in NDP-XXX

## Rationale

The design splits responsibility between two groups: the **Watchers** check the condition, and the **Holders** keep and trigger the payload.

The **Watchers** are a small group that evaluates the condition through MPC. This keeps the condition private from everyone, including the **Watchers** themselves: no **Watcher** knows what it is tracking.

The **Holders** are a larger group that keeps the **Watchers** honest. Before releasing their shares, they verify that the condition was met and that the **Watchers** reported it correctly.

Both groups are chosen by private, unpredictable elections. No one in the network can know in advance who will sit on a future **Watchers** or **Holders** quorum. The chance of being elected is weighted by stake.


## Backwards Compatibility

The current blacklight network will migrate over to the new design without interuption and users can only expect an update on their nodes.

## Reference Implementation

n/a

## Security Considerations

n/a

## Changelog

n/a

