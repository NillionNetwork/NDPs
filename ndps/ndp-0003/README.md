```
NDP: 3
Title: Gossip Message Encoding
Author: Bruno Martins <bruno.martins@nillion.com>
Status: Draft
Category: Standard
Created: 2026-12-21
Requires: 1, 2
License: CC0-1.0
```

# NDP-3: Gossip Message Encoding

## Abstract

This NDP defines the rules that every message gossiped on the Nillion Blacklight network follows: how it is encoded, versioned, signed and validated. Each message type is defined in its own NDP, which builds on these rules.

## Motivation

Nodes, the SDK and other tools must produce and read gossiped messages in exactly the same way. This NDP is the reference for those implementations, and the baseline against which future message types are specified.

The encoding and validation rules also act as a contract between nodes. A node accepts and forwards only messages that follow this NDP and the NDP of their message type. It rejects any other message, and **MAY** disconnect from a peer that sends one.

## Terminology

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY" and "OPTIONAL" in this document are to be interpreted as described in RFC 2119 and RFC 8174.

- **Message type**: A kind of gossiped message, defined in its own NDP, for example the share bundle.

## Specification

### Encoding

All gossiped messages **MUST** be encoded with [SSZ (SimpleSerialize)](https://ethereum.org/developers/docs/data-structures-and-encoding/ssz/), as used by the Ethereum consensus layer.

- **Values only.** The encoding carries no field names, tags or type information. Sender and receiver use the schemas defined in the NDP of each message type.
- **One topic per message type.** Each message type is published on its own gossip topic, so the topic tells a node which schema to decode with. Messages carry no type field.
- **Version.** Every message starts with a `version` field (`uint8`). It **MUST** change with every change to the layout of the message. A node **MUST** ignore a message with a version it does not support.
- **Determinism.** Every value has exactly one valid encoding. Message IDs and signatures (see Signatures) depend on this.
- **Compression.** Messages **MUST NOT** be compressed. Encrypted payloads are random and do not compress.

The encoding rules are defined in the [SSZ specification](https://github.com/ethereum/consensus-specs/blob/v1.6.1/ssz/simple-serialize.md) (consensus-specs v1.6.1).

### Signatures

Every gossiped message **MUST** be authenticated, so that a node can check it before forwarding it, without trusting the peer that sent it. The NDP of each message type chooses one of two forms, and defines what a relaying node checks:

- **Public signature.** The message carries a signature by a public key that the NDP of the message type names, for example the **Author** of a covenant. Every node checks it.
- **Public value.** When the sender must stay hidden, the message carries no public signature. It carries a public value that relays check instead, for example a token issued by the **Author** of the covenant. The recipients authenticate the sender by other means, for example the handshake of a direct P2P connection (see NDP-5). A node **MUST NOT** forward a message that fails this check.

The following rules apply to public signatures.

- **Scheme.** Signatures are [EIP-712](https://eips.ethereum.org/EIPS/eip-712) signatures with secp256k1: 65 bytes (`r`, `s`, `v`).
- **Domain.** The EIP-712 domain **MUST** include the chain ID and the address of the `TriggerMarket` contract (see NDP-2), so that a signature is valid on one deployment only.
- **Signed data.** A signature covers every field of the message except the signature itself. Large fields are covered through their SSZ `hash_tree_root`.
- **Order of checks.** A node **MUST** run the validation checks first, then verify the public signature and the signer, or the public value, and only then forward or process the message.

### Validation

A node **MUST** reject a message if:

- the total length does not match the schema;
- the first offset is not equal to the size of the fixed part, so that no bytes are unused or overlap;
- offsets do not increase, or point outside the message;
- a list has more items than its maximum `N`.

These checks are cheap, and **MUST** run before any signature check or decryption.

## Rationale

### Encoding

Most of the bytes in a message are ciphertext, so the encoding adds little to its size. The choice is driven by determinism, safe parsing of untrusted input, fixed sizes for padding, cross-language support and schema evolution.

SSZ is chosen because:

- every value has one encoding, so message IDs and signatures are stable;
- `Vector` types express the padding rules directly;
- `hash_tree_root` provides Merkle roots without a custom scheme;
- it matches Ethereum, where registration, stake and settlement live, and has implementations in Rust, TypeScript and Go.

## Backwards Compatibility

This is the first version of the gossip message encoding. There is nothing to be compatible with.

## Security Considerations

- **Schema changes.** SSZ is not self-describing. Adding a field changes the layout, so older decoders reject newer messages. The `version` field **MUST** change with every layout change (see Encoding). [EIP-7495 (StableContainer)](https://eips.ethereum.org/EIPS/eip-7495) proposes optional fields with stable positions. It is not final.

## Copyright

Copyright and related rights waived via [CC0](https://creativecommons.org/publicdomain/zero/1.0/).

## Changelog

```
YYYY-MM-DD <commit> <summary>
```
