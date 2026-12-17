```
NDP: xxxx
Title: Network Layer 
Authors: Frederick Jansen<frederick.jansen@nillion.com>
Status: Draft
Category: Standard
Created: 2026-12-15
Requires: 1, 2
License: CC0-1.0
```

# NDP-xxxx: Network Layer

## Abstract

This NDP defines the network properties, rules and topology of the Nillion Blacklight network. Blacklight is a distributed peer-to-peer network. Nodes communicate over a global gossip network, and form quorums through private, random, stake-weighted elections. The members of each quorum, such as the **Watchers** and **Holders** of a covenant (see NDP-2), then open direct P2P connections to each other.

## Motivation

The network must be resilient and run without any central entity. At the same time, it must be able to form quorums in a way that is fair and that no party can manipulate. Quorums serve several purposes, covenants being the first.

This NDP defines how nodes join the network, find and keep peers, propagate messages, and connect inside a quorum. How nodes are elected into quorums is defined in NDP-xxxx (Elections, TBD). How a covenant is released and settled is defined in NDP-xxxx (Covenant Release, TBD).

## Terminology

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY" and "OPTIONAL" in this document are to be interpreted as described in RFC 2119 and RFC 8174.

- **Node**: A participant registered with stake on Ethereum (see NDP-2).
- **Peer**: A node that another node holds an open connection to.
- **Gossip**: A protocol where each node forwards the messages it receives to its peers, so that a message reaches the whole network without a central relay.
- **Bootstrap node**: A node on the static list that ships with the node software. A new node connects to it first.
- **Quorum**: A group of nodes elected for one purpose, for example the **Watchers** or **Holders** of a covenant.
- **Operator key**: The key a node registers on Ethereum. It identifies the node inside a quorum and signs its messages.
- **Transport key**: A throwaway key that a node uses for gossip connections. It is not linked to the operator key.
- **Seat**: A node's place in a quorum, proven by its election claim as defined in NDP-xxxx (Elections, TBD).

## Specification

### Topology

The Nillion network is a gossip-based P2P network. From time to time it forms quorums for a specific purpose: running an MPC computation, tracking a condition, or reconstructing a payload (for example a transaction) that the **Author** wants triggered automatically.

- All nodes take part in one global gossip network.
- Quorums are formed on top of the gossip network, and last only as long as their purpose.

```mermaid
---
config:
  c4:
    width: 110
    height: 60
    c4ShapeMargin: 15
    diagramMarginX: 20
---
C4Context
    title Blacklight network: one covenant

    Person(author, "Author", "Creates a covenant")
    System_Ext(eth, "Ethereum", "Registry, stake, commits")
    System_Ext(target, "Target system", "Receives the payload")

    Boundary(gossip, "Global gossip network: all registered nodes", "") {
        System(relay, "Gossip peers", "Forward messages")

        Boundary(hq, "Holders quorum: 20 or more nodes, P2P", "") {
            System(h1, "Holder 1")
            System(h2, "Holder 2")
            System(h3, "Holder 3", "Leader")
            System(h4, "Holder 4")
            System(h5, "Holder 5")
        }

        Boundary(wq, "Watchers quorum: 3, 5, 9 or 11 nodes, P2P, MPC", "") {
            System(w1, "Watcher 1")
            System(w2, "Watcher 2")
            System(w3, "Watcher 3", "Leader")
        }
    }

    Boundary(ext, "External", "") {
        System_Ext(feeds, "Data sources", "Price feeds")
    }

    Rel(author, eth, "Commits")
    Rel(author, relay, "Announces covenant")
    Rel(relay, eth, "Reads stake")
    BiRel(h1, h2, "")
    BiRel(h2, h3, "")
    BiRel(h3, h4, "")
    BiRel(h4, h5, "")
    BiRel(w1, w2, "")
    BiRel(w2, w3, "")
    Rel(w3, h3, "Reveals condition")
    Rel(w1, feeds, "Reads data")
    Rel(h3, eth, "Checks commitment")
    Rel(h3, target, "Triggers payload")

    UpdateRelStyle(author, eth, $textColor="#1d4ed8", $lineColor="#1d4ed8", $offsetX="-10", $offsetY="-75")
    UpdateRelStyle(author, relay, $textColor="#1d4ed8", $lineColor="#1d4ed8", $offsetX="-70")
    UpdateRelStyle(relay, eth, $textColor="#6b7280", $lineColor="#6b7280")
    UpdateRelStyle(w3, h3, $textColor="#c2410c", $lineColor="#c2410c")
    UpdateRelStyle(w1, feeds, $textColor="#c2410c", $lineColor="#c2410c")
    UpdateRelStyle(h3, eth, $textColor="#15803d", $lineColor="#15803d", $offsetX="-70")
    UpdateRelStyle(h3, target, $textColor="#15803d", $lineColor="#15803d", $offsetX="55")

    UpdateElementStyle(h3, $bgColor="#6d28d9", $borderColor="#4c1d95")
    UpdateElementStyle(w3, $bgColor="#6d28d9", $borderColor="#4c1d95")

    UpdateLayoutConfig($c4ShapeInRow="5", $c4BoundaryInRow="1")
```

#### Bootstrapping

- The node software **MUST** ship with a static list of bootstrap nodes.
- On start, a node **MUST** connect to one or more bootstrap nodes and discover further peers from them.
- A node **MUST** keep `c` open connections. The value of `c` is TBD.
- A node **MUST** rank its peers by quality. The quality criteria are TBD (for example latency, uptime and valid messages relayed).
- If a node loses all its peers, it **MUST** fall back to the bootstrap list.
- The bootstrap list is updated with new releases of the node software.

#### Peer Discovery

- Every `t` seconds, a node MUST ask its peers for their own peer lists. The value of `t` is TBD.
- The node compares the new peers with its current peers. If a new peer ranks better, the node replaces its lowest-ranked peer with it.
- A node SHOULD keep part of its connections to randomly chosen peers, regardless of rank, so that an attacker cannot take over all of its connections by offering good-looking peers (eclipse attack).
- IP addresses and other network addresses **MUST NOT** be published on Ethereum. Nodes learn addresses only from bootstrap nodes, peer lists and encrypted address messages (see Address Discovery).

#### Connections

- Nodes connect over WebSocket over TCP. A node **MAY** use secure WebSocket through a TLS-terminating proxy.
- Every connection **MUST** start with a libp2p Noise handshake. Noise encrypts the session end to end, including through a WebSocket proxy.
- **Gossip connections** **MUST** use a throwaway **transport key** that is not linked to the node's operator key. A gossip peer therefore cannot tell which registered, staked node it is connected to.
- **Quorum connections** **MUST** authenticate with **operator keys**. Both peers prove possession of their operator key. The receiving node looks up the caller's key in the Ethereum registry, and the caller checks that the answering key belongs to the node ID it dialed.
- A pair of nodes keeps one session. If both peers dial at the same time, they keep the connection opened by the lower node ID. Pings detect a dead session.
- Each message uses its own request-response stream. The protocol ID **MUST** include the wire version, the chain ID and the registry address, so that peers on different deployments cannot exchange messages.
- NAT traversal is not required. See Appendix A.

#### Message Propagation

- Every node MUST forward the messages it receives to its peers, whether or not the message is addressed to it. A node does not need to read a message to forward it.
- A message MAY carry public information or an encrypted payload. How payloads are encrypted, addressed to a recipient and decrypted is defined in NDP-xxxx (Encryption, TBD).
- A node MUST NOT forward a message it has already forwarded. It keeps a record of the messages it has seen.
- Gossip peers are not authenticated (see Connections), so every message **MUST** be valid on its own before a node forwards it:
  - an election claim **MUST** be valid as defined in NDP-xxxx (Elections, TBD);
  - a signed message **MUST** carry a valid signature;
  - a covenant announcement **MUST** be forwarded only if its commitment exists on Ethereum.
- A node **MUST** drop malformed messages, and **MUST** ignore unknown message types.
- A node **MUST** enforce a maximum message size. The value is TBD.

#### Message Retention

- Every node **MUST** keep the messages of a covenant for a retention window `W`, and send them to peers that request them. The value of `W` is TBD.
- Quorum members **MUST** keep the messages of their own covenant until reveal or expiry.
- A node that restarts **SHOULD** request the messages it missed from its peers.

### Quorum Networking

- Once a quorum is established, its members connect directly to each other, peer to peer. Each member connects to every other member (full mesh).
- To connect, members find each other's addresses through encrypted address messages over gossip (see Address Discovery).
- Messages inside a quorum MUST be encrypted and authenticated (see NDP-2, R8).
- A quorum member MUST keep its connections to the global gossip network, and keep forwarding messages for the rest of the network.
- When the quorum ends (see NDP-2, R6), its members close the quorum connections.

#### Address Discovery

- After the election, each quorum member **MUST** gossip an **address message**. It contains the member's network address, encrypted separately to each other member's public key, taken from their election claims. Only quorum members can read it.
- The address message **MUST** be signed with the member's operator key. A node **MUST NOT** forward an address message that is not signed by a node with a valid election claim for that covenant.
- Address messages follow the Message Retention rules. A member whose address changes **MUST** gossip a new address message.
- To connect to another member, a node decrypts its copy of that member's address and dials the member directly (see Connections).
- A distributed hash table (DHT) is a possible future alternative. See Appendix B.

#### Delivery and Recovery

These rules apply to every direct message between quorum members.

- The recipient of a direct message **MUST** return a signed acknowledgement that states whether it stored, held or refused the message.
- A message can arrive before the recipient sees the covenant or learns the quorum keys. The recipient **MAY** hold it for up to one hour and validate it once those details arrive. The hold queue holds at most 32 entries per peer and 2,048 in total.
- An unanswered message **MUST** be retried after 2, 4, 8, 16 and 32 seconds.
- Rules for resending after a peer restarts, for duplicate messages and for conflicting messages are defined by the protocol that uses the quorum, for example NDP-xxxx (Covenant Release, TBD).

### Message Formats

TBD: formats for the address message and the acknowledgement. Election claims are defined in NDP-xxxx (Elections, TBD). Covenant messages, such as the share message, are defined in NDP-xxxx (Covenant Release, TBD).

### Out of Scope

The following are defined in other NDPs:

- **NDP-xxxx (Elections, TBD)**: VRF sortition, fixed-size and variable-size elections, the election claim, and how a claim proves a seat.
- **NDP-xxxx (Encryption, TBD)**: how message payloads are encrypted, addressed to a recipient and decrypted.
- **NDP-xxxx (Covenant Release, TBD)**: the dwell period, the share message and its signatures, handling of duplicate and conflicting shares, reconstruction, the Release Leader and submission order, settlement on Ethereum and Hyperliquid, and on-chain state.

## Rationale

- **Gossip instead of direct delivery only.** Election claims must reach every node without anyone knowing the quorum in advance. Gossip does this. Direct connections are used only inside a quorum, once its members are known.
- **No network addresses on Ethereum.** Publishing addresses next to stake would give anyone a permanent, complete map of the network. Without it, nodes do not need static IPs either.
- **Throwaway keys on gossip connections.** A gossip peer learns an address, but not which staked node is behind it.
- **Gossip for address discovery.** Encrypted shares already travel over gossip, so address messages add little load. Gossip is hard to censor and needs no new subsystem. A DHT would reduce load only if shares also moved off gossip (see Appendix B).

## Backwards Compatibility

- The wire version of this NDP is part of the protocol ID (see Connections). TBD: the initial wire version.
- Unlike version 2 of the Covenants private relay design, this NDP does not publish network addresses in the Ethereum registry.
- Covenant protocol versions, and whether nodes of earlier versions can take part, are defined in NDP-xxxx (Covenant Release, TBD).

## Reference Implementation or High Level Design

## Security Considerations

- **Network mapping.** No addresses are published on Ethereum, and each node sees only part of the network. An active crawler can still map most reachable nodes by following peer lists. Throwaway transport keys on gossip connections prevent the crawler from linking an address to a staked node. Inside a quorum, members learn each other's addresses and operator keys. Address messages are encrypted to the quorum, so only quorum members learn each other's addresses.
- **Announcement spam.** The **Author** is not staked, and gossip peers are not authenticated. A covenant announcement is forwarded only if its commitment exists on Ethereum, so fake announcements cost gas.

## Copyright

Copyright and related rights waived via [CC0](https://creativecommons.org/publicdomain/zero/1.0/).

## Appendix A: NAT Traversal

Note, to be specified. Two quorum members behind NAT cannot connect directly. libp2p offers hole punching (DCUtR) and relayed connections (circuit relay). A gossip peer can relay the session without reading it, because Noise encrypts it end to end.

## Changelog

```
YYYY-MM-DD <commit> <summary>
```
