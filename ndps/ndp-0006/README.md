```
NDP: 6
Title: Holder Share Bundle
Author: Bruno Martins <bruno.martins@nillion.com>
Status: Draft
Category: Standard
Created: 2026-12-21
Requires: 1, 2, 3, 4
License: CC0-1.0
```

# NDP-6: Holder Share Bundle

## Abstract

This NDP defines the share bundle: the gossiped message that carries the encrypted shares of one covenant to its **Holders**. Each **Holder** finds and decrypts its own share, and learns who the other **Holders** are, but not their shares. Nodes outside the committee learn neither.

Out of scope: how the **Holders** confirm on-chain that they received their shares, and the delivery of data to the **Watchers**. These are defined in other NDPs (TBD).

## Motivation

After the selection (see NDP-4), the **Author** must deliver each **Holder**'s share (see NDP-2, R12). The shares are gossiped to the whole network, so that no node needs a direct connection to the **Author**, and so that the **Holders** are hidden among all nodes. This needs a message format that hides who each part is for, how many **Holders** there are, and the size of the payload.

## Terminology

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY" and "OPTIONAL" in this document are to be interpreted as described in RFC 2119 and RFC 8174.

- **Share bundle**: The message that carries the encrypted shares of one covenant.
- **Sealed slot**: The part of a share bundle that holds the encrypted share of one **Holder**.
- **Selection proof**: The VRF proof `ρ` that the **Author** computed when it selected the **Holders** (see NDP-4).
- **Dummy slot**: A sealed slot that belongs to no **Holder**, used for padding.

## Specification

The share bundle follows the encoding, signature and validation rules of NDP-3 (Gossip Message Encoding).

### Share Bundle

After selecting the **Holders** (see NDP-4), the **Author** publishes one share bundle per covenant. It is gossiped to every node on its own topic. It is the only message that carries shares from the **Author** to the **Holders**: the **Author** does not connect to any **Holder** directly. Messages that the **Holders** later exchange among themselves go over direct P2P connections (see NDP-5), and are not share bundles.

```
Container ShareBundle {
    version:         uint8                         # schema version (see NDP-3)
    covenantId:      Bytes32                       # the covenant the shares belong to
    slots:           Vector[SealedSlot, N_SLOTS]   # one per Holder, the rest dummy slots
    authorSignature: ByteVector[65]                # see Signature
}
```

- It contains `N_SLOTS` sealed slots (see Example: Share Bundle for the layout).
- Each real **Holder** gets one sealed slot, encrypted to its X-Wing public key (see Key Management). The slot holds its one share and the selection proof (see Sealed Slots).
- Unused slots are filled with dummy slots (see Padding).
- `N_SLOTS` **MUST** be at least the largest admissible size of the **Holders** committee (see NDP-4, Committee Requirements).
- The values of `N_SLOTS` and `SHARE_SIZE` are TBD.

### Encryption

#### Primitives

- **KEM**: [X-Wing](https://datatracker.ietf.org/doc/draft-connolly-cfrg-xwing-kem/), a hybrid KEM that combines ML-KEM-768 ([FIPS 203](https://csrc.nist.gov/pubs/fips/203/final)) and X25519. Implementations **MUST** follow `draft-connolly-cfrg-xwing-kem-11` until a final version is adopted by this NDP.
  - Public key: 1,216 bytes (ML-KEM-768 public key and X25519 public key).
  - Ciphertext: 1,120 bytes (ML-KEM-768 ciphertext and an ephemeral X25519 public key).
  - Secret key: a 32-byte seed, from which both secret keys are derived.
  - The shared secret combines both parts, so an attacker must break both ML-KEM-768 and X25519 to recover it.
- **AEAD**: ChaCha20-Poly1305 ([RFC 8439](https://www.rfc-editor.org/rfc/rfc8439)): 32-byte key, 12-byte nonce, 16-byte tag.

The X25519 part needs no pre-shared secret: the **Author** generates an ephemeral X25519 key for each encapsulation and sends its public key inside the ciphertext.

#### Key Management

- Each node registers one X-Wing public key (1,216 bytes) in the NodeRegistry contract on Ethereum. The ML-KEM-768 and X25519 parts are registered together, as one key.
- The X-Wing key is separate from the node's operator key and from its transport key (see NDP-2, Node Keys, and NDP-5). It **MUST NOT** be derived from either.
- A **Holder**'s X-Wing public key is the key registered in the NodeRegistry at block `bCreate`, the same snapshot used for stake (see NDP-4). The **Author** **MUST** encrypt the **Holder**'s slot to that key. A key rotated after `bCreate` applies only to later covenants.
- How the NodeRegistry stores and rotates keys is TBD. The full key is expected in an event log, with its `keccak256` hash in contract storage.
- Whether registration requires proof that the node holds the secret key is TBD.

#### Sealed Slots

A sealed slot holds the encrypted share of one **Holder**.

```
Container SealedSlot {
    kemCiphertext: ByteVector[1120]   # X-Wing encapsulation to the Holder's key
    sealedPayload: ByteVector[354]    # AEAD(K, SharePayload), 16-byte tag
}                                     # 1,474 bytes

Container SharePayload {
    selectionProof: ByteVector[80]    # VRF proof ρ of the Holders selection
    share:          Share
}                                     # 80 + 258 = 338 bytes

Container Share {
    index: uint16                     # Shamir share index x, equal to the Holder's position j
    value: ByteVector[SHARE_SIZE]     # Shamir share value y
}                                     # 2 + 256 = 258 bytes
```

- The **Author** encapsulates to the **Holder**'s X-Wing public key: `(kemCiphertext, ss) = X-Wing.Encaps(pk)`.
- The **Author** **MUST** run a fresh `X-Wing.Encaps` for every slot, in every share bundle, and **MUST NOT** reuse a `kemCiphertext` or `K`.
- The slot key is `K = KDF(ss, kemCiphertext, covenantId)` (32 bytes). `K` encrypts exactly one `SharePayload`.
- Because each `K` is used once, the AEAD nonce **MUST** be 12 zero bytes.
    - Being zero bytes is okay as long as `K` is only used once. 
    - It would be `okay` to randomize `K`, but this would require `K` to be provided to the Holder as part of the message adding nothing and only taken up size in the messages. 
- `sealedPayload` is the AEAD encryption under `K` of the `SharePayload`.
- Each **Holder** gets exactly one share (see NDP-2, R12). Its `index` is the **Holder**'s position `j` in the committee `C` (see NDP-4).
- `selectionProof` is the same in every slot of the bundle. It is sent only inside the encrypted payload, so that nodes outside the committee cannot compute the committee.

#### Padding

Every node receives every share bundle. Encryption hides what a slot contains, but not how many slots there are or how big they are. These would reveal the quorum size and the type of payload.

So every share bundle has the same shape:

- **Same number of slots.** Every bundle has `N_SLOTS` slots. Slots without a **Holder** are dummy slots: a real X-Wing encapsulation to a throwaway key, followed by random bytes in place of `sealedPayload`. A dummy slot then looks like a real one.
- **Same slot size.** Every slot holds one share of `SHARE_SIZE` bytes. A shorter payload is zero-filled before encryption.
- **No meaningful order.** Slots are sorted by the hash of their `kemCiphertext`.

The cost is bandwidth: a small covenant uses as many bytes as a full one (see Security Considerations, Bandwidth).

#### Recipient Processing

A node cannot tell which slot, if any, is for it. It tries every slot. For most slots the tag check fails: that is expected, and means only that the slot is for another **Holder** or is a dummy slot.

For every share bundle that passes validation, a node:

1. For each slot: computes `ss = X-Wing.Decaps(sk, kemCiphertext)` and `K = KDF(ss, kemCiphertext, covenantId)`, then checks the AEAD tag of `sealedPayload` with `K`. X-Wing returns a random-looking secret for a wrong key (implicit rejection in ML-KEM, and no failure case in X25519), so the tag check is what tells the node that a slot is not for it.
2. If the tag fails, skips the slot. This is not an error, and **MUST NOT** count against the bundle or the peer.
3. If the tag is valid, decrypts `sealedPayload` and runs `verify_selection` on `selectionProof`, with the **Holders** role and `covenantId` (see NDP-4). This returns the committee `C` and the node's position `j`. The node checks that `share.index` equals `j`. If a check fails, the node **MUST** discard the slot.
4. **MUST** process every slot, also after one has opened, so that processing time does not depend on whether the bundle is for the node.
5. **MUST** forward the bundle in the same way whether or not a slot opened.

The share bundle is gossiped to the whole network, so for most nodes no slot opens: they are not **Holders** of this covenant. A node that is a **Holder** of this covenant expects exactly one slot to open. If none opens for it, or more than one, the **Author** did not follow this NDP. What a **Holder** does then is TBD (see Covenant Release NDP).

A node tries `N_SLOTS` decapsulations per bundle. Each X-Wing decapsulation runs one ML-KEM-768 decapsulation and one X25519 operation, about 60 to 70 µs on a current x86 core (estimate, to be measured). For 64 slots this is about 4 to 5 ms per bundle.

### Signature

- The share bundle **MUST** be signed by the **Author**, with the Author's Ethereum key recorded with the covenant (see NDP-2, Node Keys). This is not necessarily the account that paid for the covenant.
- A node **MUST** check that the signer is the **Author** recorded with the covenant on Ethereum.
- The **Author**'s VRF key `pkA`, used to check the selection proof, is read from the same covenant record (see NDP-4).
- The signed data is `version`, `covenantId` and `hash_tree_root(slots)`.

### Example: Share Bundle

The size of the share bundle (see Share Bundle), with the example values `N_SLOTS = 64` and `SHARE_SIZE = 256`, and an 80-byte selection proof (ECVRF-EDWARDS25519-SHA512, [RFC 9381](https://www.rfc-editor.org/rfc/rfc9381)):

| Part | Calculation | Size |
| --- | --- | --- |
| Share | 2 (index) + 256 (value) | 258 bytes |
| Share payload | 80 (selection proof) + 258 | 338 bytes |
| `sealedPayload` | 338 + 16 (AEAD tag) | 354 bytes |
| `kemCiphertext` | X-Wing ciphertext | 1,120 bytes |
| Sealed slot | 1,120 + 354 | 1,474 bytes |
| All slots | 64 × 1,474 | 94,336 bytes |
| Header | 1 (`version`) + 32 (`covenantId`) | 33 bytes |
| Author signature | secp256k1, EIP-712 | 65 bytes |
| **Share bundle** | 33 + 94,336 + 65 | **94,434 bytes (about 92 KiB)** |

In general: `size = 33 + 65 + N_SLOTS × (1,120 + 16 + 80 + 2 + SHARE_SIZE)`.

### Validation

In addition to the validation rules of NDP-3 (Gossip Message Encoding), a node **MUST**:

1. reject a share bundle whose length is not exactly the size defined by the schema (94,434 bytes with the example values);
2. reject a share bundle whose `covenantId` does not exist on Ethereum;
3. verify the **Author**'s signature and check the signer;
4. only then forward the share bundle, or try to decrypt its slots.

A share bundle can arrive before the node has seen the covenant, or before the selection randomness is final. The node **MAY** hold it, and validate it later, as defined for held messages in NDP-5. Nodes keep share bundles for the retention window `W` of NDP-5. `W` **MUST** be long enough for a **Holder** that was offline to fetch its slot. Nodes do not keep share bundles until the covenant expires.

## Rationale

### Sealed Slots

Each **Holder**'s share is sealed directly under its X-Wing encapsulation. A separate small "control box" in front of each payload would save almost no work: the expensive step per slot is the decapsulation, which a node runs for every slot either way. Control boxes may be added in a future version, for example if payloads are fetched on demand instead of gossiped.

### X-Wing

- **Post-quantum.** Covenant payloads can stay secret for months, so ciphertexts recorded today must resist a future quantum computer. ML-KEM-768 provides this.
- **Hybrid.** X25519 keeps the shares safe if ML-KEM-768 turns out to be weaker than expected. The cost is 32 bytes per slot and per public key, and one X25519 operation per slot.
- **One KEM.** X-Wing combines both secrets in a specified way. Combining X25519 and ML-KEM by hand risks mistakes, for example leaving the X25519 public values out of the key derivation.
- **Recipient privacy.** The X25519 part uses a fresh ephemeral key, independent of the recipient, so it does not reveal who a slot is for.

### ChaCha20-Poly1305

- **Fast everywhere.** It runs fast in software, without AES hardware, and in constant time.
- **Post-quantum.** A 256-bit key keeps about 128-bit security against Grover's algorithm.
- **Fixed nonce.** Each slot key is derived from a fresh X-Wing encapsulation and used once, so a fixed zero nonce is safe and no nonce field is needed in the slot.

### Selection Proof Inside the Slot

A **Holder** needs the selection proof to check that the **Author** selected the committee correctly (see NDP-4). Anyone with the proof can compute the whole committee. The proof is therefore sent only inside the encrypted payload, and never in clear. A **Holder** can still disclose it; this is a known limit of Author-driven selection.

## Backwards Compatibility

This is the first version of the share bundle. There is nothing to be compatible with.

## Reference Implementation or High Level Design

TBD.

## Security Considerations

- **Bandwidth.** Every node receives every share bundle, and forwards it to its mesh peers. Per node, download is about bundle size × covenant rate, and upload is up to the mesh degree times that. With the example values (about 92 KiB per bundle) and 8 mesh peers, one covenant per second costs about 0.76 Mbit/s download and 6.0 Mbit/s upload. The bundle size grows with `N_SLOTS × SHARE_SIZE`, so these values **MUST** be chosen together with a target covenant rate (TBD). Sending bundles to only part of the network would save bandwidth, but reduce the set of nodes a **Holder** hides among.
- **Trial decryption, not labels.** A node tries every slot (see Recipient Processing). A public label per slot, derived from an X25519 exchange, would let a node find its slot faster, but saves at most the 4 to 5 ms per bundle, and would let a future quantum attacker link recorded slots to their **Holders**. Labels may be reconsidered if the covenant rate grows by two orders of magnitude.
- **Dishonest Author.** This NDP assumes the **Author** follows it. A dishonest **Author** can:
  - leave out a **Holder**. The **Holder** cannot notice, as it learns that it was selected only by opening its slot. The defense is an acceptance step that requires enough **Holders** to confirm receipt (TBD, Covenant Release NDP);
  - sign two different bundles for the same covenant, so that **Holders** receive shares that do not match. A commitment to `hash_tree_root(slots)` on Ethereum would leave one valid bundle (TBD);
  - send shares that are not part of a valid sharing. The index check does not catch this. Commitments to the shares, or verifiable secret sharing, are needed (TBD). The commitment `h` of NDP-4 cannot cover the shares, because it is fixed before the number of **Holders** is known.

## Copyright

Copyright and related rights waived via [CC0](https://creativecommons.org/publicdomain/zero/1.0/).

## Changelog

```
2026-12-23 #7 Signer is the Author key recorded with the covenant; N_SLOTS bound; NDP-5 hold and retention; dishonest Author; scope
```
