```
NDP: xxxx
Title: Sponsored Posting: The Author Signs, Somebody Else Pays
Author: David Butler <david.butler@nillion.com>
Status: Draft
Category: Standard
Created: 2026-12-14
Requires: 1
License: CC0-1.0
```

# NDP-xxxx: Sponsored Posting: The Author Signs, Somebody Else Pays

## Abstract

This NDP describes sponsored posting, which lets one party pay for a covenant that another party authored. The author signs a free, offline authorization over their exact sealed covenant. A sponsor, usually the app the author is using, posts it and pays the gas, the ETH escrow and the NIL protocol fee. The author needs no ETH and no NIL to post.

The chain records the signer as author and the sender as payer. The sponsor can post the covenant exactly as signed, or not at all.

This NDP outlines how this is achieved.

## Motivation

A direct post through `postTrigger` ties three roles to one address: who pays, who authorized the content, and who is recorded as author. So either an app posts everything and becomes the recorded author of every user's covenant, or each user must first hold ETH and NIL, approve the fee and send a transaction, which closes the door on consumer apps.

**App builders** want a third option: charge users in the app's own terms and pay the chain's bill themselves, while the user stays the author. Sponsored posting gives that. The user's effort is one signature, or none if the app holds a key for them.

HyperCore covenants are posted this way (the HyperCore settlement NDP, NDP-XXX).

## Terminology

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY" and "OPTIONAL" in this document are to be interpreted as described in RFC 2119 and RFC 8174.

Covenant, Author, Payload, Committee, Commitment, Trigger and Condition are used as in NDP-2. In addition:

- **Author of record**: the address the `TriggerMarket` contract stores as the trigger's author. For a direct post it is the sender. For a sponsored post it is the signer.
- **Payer**: the account that sends the posting transaction and pays the ETH escrow and the NIL protocol fee. For a direct post it is the author. The **sponsor** is whoever runs the payer account, usually an app.
- **Authorization**: the author's signed grant letting someone else post one exact covenant.
- **Author key**: the key that signs the authorization: the user's wallet, or a key the app generates in the browser.
- **Layer**: the ciphertext sealed to one committee member. Layer `i` belongs to committee member `i`.
- **Escrow**: the ETH deposit that pays nodes for their on-chain work. The unspent part is refunded.
- **Ceiling**: the highest gas price at which the escrow pays nodes. The escrow is priced from it.
- **Escrow shape**: who the escrow pays: `PER_SHARE`, `SINGLE_POSTER`, or `NONE` for a HyperCore covenant, which returns nothing to Ethereum.
- **Hook**: an optional contract the market calls when the payload is revealed.
- **Reconstruction bounty**: the part of the escrow that pays whoever rebuilds the payload and posts the result. An author can waive it.
- **Session key**: a key the author's app holds, named in the authorization, that signs the author's later steps. Used only under the end-to-end covenant protocol.
- **EIP-712**: Ethereum's standard for signing typed data. The wallet shows the fields being signed.
- **ERC-1271**: the standard by which a contract wallet says whether a signature is valid for it.

## Specification

The Specification has three parts:

1. What sponsored posting adds to each part of the protocol, and what the author and the payer can rely on.
2. How we expect an app builder to use it, with one worked example.
3. How sponsoring changes under the end-to-end covenant protocol, the new design.

### What This Adds

#### The contracts

`TriggerMarket` gains `postTriggerSponsored(p, a)` beside the unchanged `postTrigger(p)`. `p` is the same `PostParams` that a direct post takes. `a` is the `Authorization`, the tuple `(author, payer, minCeiling, nonce, deadline, signature)`. Both entry points run the same posting body. On the sponsored path the author of record is `a.author` and the payer is `msg.sender`.

- A sponsored post MUST cost the same escrow and NIL fee as a direct post of the same `p`. The payer sends the escrow as the transaction's value, and MUST have approved the market to pull the fee.
- The market MUST record both parties. `TriggerPosted` names the author as an indexed field, and `postingParties(triggerId)` returns `(author, payer)`.
- Every refund of unspent escrow MUST go to the payer: after a reveal, after expiry and after a cancel. If the transfer fails, only the payer MAY pull it with `withdrawRefund`. Anyone else is refused with `NotPayer`.
- Only the author MAY cancel, from the author's own account (the covenant cancel NDP, NDP-XXX). The payer cannot.

The market MUST refuse a sponsored post for the first of these that applies. Cheap checks run first, and an authorization problem is never reported as a covenant problem.

1. New posts are paused: `PostingPaused`.
2. `block.timestamp > a.deadline`: `AuthExpired`. A post in the deadline second itself is accepted.
3. `a.payer` is not zero and is not `msg.sender`: `NotDesignatedPayer`.
4. `p.ceiling < a.minCeiling`: `CeilingBelowSigned`.
5. The pair `(a.author, a.nonce)` has already posted: `AuthConsumed`.
6. The signature does not authorize exactly this `p` and `a`: `BadAuthSignature`. Or a contract wallet's check used its whole gas budget: `AuthWalletGasExhausted`.
7. Every refusal of `postTrigger`, in its own order.

A refused post reverts, so it does not use up the nonce.

#### What the author signs

The author signs an EIP-712 `SponsoredPost` message. Its domain is the name `Covenants TriggerMarket`, version `1`, the chain id and the market's address, so an authorization is valid on one chain and one market. An in-place market upgrade keeps authorizations valid. A new market voids them.

The message has nineteen fields, signed in this order:

| field | type | what it fixes |
|---|---|---|
| `author` | `address` | the signer, who becomes author of record |
| `payer` | `address` | who may submit; zero means anyone |
| `mode` | `uint8` | 0 for a private condition (sealed to the committee), 1 for a public one |
| `layersHash` | `bytes32` | every layer, in order |
| `keyIdsHash` | `bytes32` | the exact committee, in order |
| `k` | `uint8` | the threshold |
| `ttl` | `uint32` | the lifetime, counted from inclusion |
| `commit` | `bytes32` | the commitment to the payload |
| `minCeiling` | `uint256` | the lowest ceiling the payer may post |
| `hook` | `address` | the hook, or zero for none |
| `t1` | `uint64` | the start of the public time window, or zero for none |
| `t2` | `uint64` | the end of the public time window |
| `publicConditionHash` | `bytes32` | the public condition, if any |
| `hookGasLimit` | `uint32` | the hook's gas |
| `retryWindowSecs` | `uint32` | the hook's retry window |
| `noBounty` | `bool` | whether the reconstruction bounty is waived |
| `escrowShape` | `uint8` | 0 `PER_SHARE`, 1 `SINGLE_POSTER`, 2 `NONE` |
| `nonce` | `uint256` | single use |
| `deadline` | `uint64` | the last second the post may land |

The hashes are `keccak256`: `layersHash` over the hash of each layer, concatenated in order; `keyIdsHash` over the committee's key ids, each as 32 bytes, in order; `publicConditionHash` over the public condition's bytes, which are empty for a private condition. A covenant with a public time window has a `ttl` of zero and expires at `t2`.

A payer that changes any signed field is refused. Two things are not signed, on purpose:

- **The posted ceiling.** The payer MAY post any ceiling at or above `minCeiling`. The escrow is priced from the posted one.
- **The amounts.** The escrow follows from the posted ceiling and the committee, and any other value is refused with `WrongValue`. The NIL fee is the market's flat fee.

**Checking the signature.** `AuthVerifier`, a separately upgradeable helper that the market calls read-only, checks the signature:

- A zero `author` MUST be refused.
- A 65-byte signature with `v` of 27 or 28 that recovers to `author` MUST be accepted. This is tried first, so an EIP-7702 account, which holds code but signs as an ordinary account, can author.
- Otherwise, if `author` holds code, the verifier asks it through ERC-1271, in a read-only call with 250,000 gas. That is enough for a multisig and for most passkey wallets.

**Nonces.** The market keeps used nonces as a bitmap per author, so only the author's own signature can use one up. `authNonceUsed(author, nonce)` reads it. Any unused nonce is valid, in any order. An author SHOULD use them in sequence from zero: the first nonce in each run of 256 costs about 22,100 gas to record, and the rest about 5,000.

#### The node

Nodes need no change. Both entry points emit the same `TriggerPosted` event, and a node never reads the payer.

#### The SDK

- `signPostAuthorization` is the author's side. It only reads the chain, so an author with an empty wallet can sign. Its defaults are `payer` zero, `minCeiling` twice the current basefee, a `deadline` 600 s ahead and the next unused `nonce`. It MUST return a signature only if its own digest equals the one the chain will check, read from `AuthVerifier.digestOf`.
- `postSponsored` is the payer's side. It refuses a ceiling below the signed minimum and simulates the call before sending, so a bad authorization costs the payer no gas.
- `createAuthorKey` generates an author key in the page. The SDK never stores the key and never creates one unasked: custody is the app's decision.

#### Properties

These hold as long as only the author can produce the author's signature.

- **P1 Exact covenant**: a sponsored covenant is on chain only if its author signed every field in the table with those values, and its ceiling is at least the signed minimum.
- **P2 Single use**: one authorization posts at most one covenant, and never after its deadline.
- **P3 Named payer**: if `payer` is not zero, only that account can post.
- **P4 Same price**: a sponsored post costs what a direct post of the same parameters costs.
- **P5 Refunds**: every refund of unspent escrow goes to the payer.
- **P6 Control**: only the author can cancel.

Not protected: whether and when the payer posts within the deadline, and the link between author and payer on chain.

### Choosing the Author Key

Author and payer appear in one transaction, so anyone can list every author a sponsor paid for, and an author wallet's history becomes linked to the app.

- An author key needs no funds to sign, so a fresh one costs nothing. An app whose users need privacy SHOULD sign each covenant with a fresh author key. The author address then links the covenant to no wallet and to no other covenant.
- Whoever holds the author key is the author. If the app generates and keeps the key, the app is in effect the author, and it SHOULD tell its users so.
- A cancel is a transaction from the author's own account, so that account needs ETH for gas at that moment. There is no sponsored cancel in this version. A covenant whose author key was discarded cannot be cancelled.

### The App Builder's Flow: A Private Message

A user wants a message released if ETH falls to 3,000 within 30 days, without publishing the condition and without holding ETH or NIL.

1. **Set up, once.** The app's sponsor account holds ETH and NIL and approves the market to pull the fee.
2. **Seal.** The page gets a committee of `m = 5` members with threshold `k = 3` from the app's server, and seals in the browser: five layers and a commitment.
3. **Sign.** The page calls `createAuthorKey()` and then `signPostAuthorization`: private condition, a `ttl` of 30 days, no hook, `PER_SHARE`, and `payer` set to the sponsor's address. The basefee is 0.5 gwei, so the signed minimum ceiling is 1 gwei. The nonce is 0.
4. **Post.** The page sends the sealed covenant and the authorization to the app's server, which calls `postSponsored` with a 1.5 gwei ceiling. The sponsor pays the escrow, priced at 1.5 gwei, and the NIL fee.
5. **Confirm.** The chain records the fresh key as author and the sponsor as payer. The page checks that the posted commitment is the one it sealed.
6. **Settle.** After the reveal, or at expiry, the unspent escrow returns to the sponsor.

If the server has not posted within 600 s, the authorization has expired and the page signs a new one.

### Sponsoring Under the End-to-End Covenant Protocol

Everything above describes sponsored posting for the deployed protocol, where one transaction carries the whole sealed covenant. The end-to-end covenant protocol NDP (NDP-XXX) describes a new design, in which the author sends and pays for every call. This section gives sponsoring for that design, as a list of differences from it. `create`, `commit_shares`, `cancel`, `id`, `r`, `pkA`, `RW`, `RH`, `T` and the funds rule are used as in that NDP.

This section is a first draft. The points under [Open](#open) are not decided.

#### What changes

In the deployed protocol the author signs once, because the sealed covenant is complete before it is posted. In the new design it is not:

1. The author calls `create` with commitments to the condition and the payload.
2. The Watchers and the Holders are drawn from the randomness `r`, which exists only two blocks later. Only the author can draw them, because the draw uses the author's secret VRF key. Only the author can make the shares, because that needs the condition and the payload in the clear.
3. The author calls `commit_shares` and sends the shares to the nodes.

So the author acts twice, some blocks apart, and one authorization over a whole sealed covenant cannot exist. Sponsoring MUST cover every call the author makes, so that a sponsored author never needs ETH or NIL.

#### The session key

The author's wallet signs once, at `create`. That authorization names a **session key**: a secp256k1 key that the author's app generates and holds, beside the secret VRF key it already holds for the draw. The session key signs everything the author signs after `create`.

The user sees one wallet prompt. The app has to stay open until `commit_shares` has landed. If it closes before that, the covenant stays `Created` until `T`.

#### The calls

- **`create`.** The sponsored form takes the arguments of `create` and an authorization. The author signs an EIP-712 message over every argument of `create` (`SW`, `SH`, `T`, `δ`, `pkA`, `nonce`, `hC`, `hP`), the payer (zero means anyone), the session key and a deadline. The payer sends the call and pays the ETH escrow and the NIL fee. The contract MUST compute `id` from the author's account, not from the sender, and MUST record the author, the payer and the session key. The `nonce` of the `id` makes the authorization single use, because `create` reverts if the `id` exists.
- **`commit_shares`.** The app signs `(id, RW, RH)` with the session key. Anyone MAY send the call, and normally the payer does. The contract MUST check the signature against the session key recorded for that `id`.
- **The shares.** The app builds the share bundles and signs them with the session key. The sponsor MAY pass them to the network. Each share MUST already be encrypted to its node, so the sponsor learns no share. A node MUST check a bundle's signature against the session key recorded for that `id`.
- **`cancel`.** The author signs `(cancel, id)` and anyone MAY send the call. In the deployed protocol a cancel has to come from the author's own account. Here it does not, so an author with no ETH can cancel.

#### What the author and the payer can rely on

P1 to P6 carry over with these changes:

- **P1 Exact covenant**: a sponsored covenant is created only with the arguments the author signed, and its share roots are committed only as the session key signed them.
- **P2 Single use**: follows from the `id`. One authorization creates at most one covenant, and never after its deadline.
- **P5 Refunds**: under the funds rule, the ETH left after the nodes are repaid goes to the payer, not to the author. The NIL fee is never returned.
- **P6 Control**: only the author's signature can cancel.

Two more hold:

- **P7 Blind sponsor**: the sponsor never holds the condition, the payload, a share in the clear, the secret VRF key or the session key.
- **P8 No hostage**: a sponsor that sends `create` and then stops cannot block the covenant. Anyone can send the `commit_shares` that the session key signed.

Not protected: an author who does not return after `create`. The payer has paid the NIL fee, and its ETH stays in escrow until `T`.

#### Open

- Whether the payer may cancel a covenant that is still `Created`, to free its ETH when the author does not return.
- Whether the escrow amount is signed, or only a minimum, as `minCeiling` is today.
- Whether the session key may also sign a cancel, and when it stops being valid.
- How long the app waits between the two steps. The end-to-end NDP has the author wait until the block that gives `r` is final.
- The Holder share bundle NDP has the bundle signed by the account that posted the covenant. It needs to accept the session key. How the Watchers' shares travel is not yet specified in the end-to-end NDP, and they need to be encrypted as the Holders' are.

## Rationale

**A second entry point.** `postTrigger` stays untouched. Adding the authorization to `PostParams` would have made every direct post larger and cost more contract code.

**Sign every field that carries intent.** The sponsor is a courier, not a co-author. Unsigned layers would let it keep the commitment and swap the ciphertexts, leaving a covenant that can never be opened. An unsigned bounty flag, hook or escrow shape would let it strip the reveal's funding, redirect settlement or change who is paid.

**Sign the minimum ceiling.** Gas can rise before posting. A signed exact ceiling would strand the covenant. A floor lets the payer raise it and still funds the reveal.

**Refunds to the payer.** It was the payer's money. The author gets attribution, not someone else's change.

**Nonces on the signer.** If single use were keyed on the commitment, anyone who saw a commitment could post junk under it first and block the real post.

**The domain names the market,** not the protocol's permanent configuration address, so authorizations die with the market whose rules they were signed for.

**Any payer by default.** A zero `payer` lets anyone who holds the signed covenant post it if the app stalls. Naming the payer stops a stranger posting it first, at the cost of that rescue.

**Short deadlines, not revocation.** There is no revoke call, because an author without funds could not send one. An unwanted authorization expires within minutes.

**Alternatives rejected.** A trusted forwarder (ERC-2771) adds a trusted party to the posting path, which has none. A permit for the NIL fee still leaves the user paying the ETH. A paymaster (ERC-4337) adds gas to an already large call, still needs NIL in the smart account, and moves posting into the wallet layer. Apps may layer it on top.

**Future work:**

- Consider a sponsored cancel, so that an app can cancel for an author who holds no ETH (the covenant cancel NDP, NDP-XXX). It is not supported today.

## Backwards Compatibility

- **Contracts.** `postTrigger` is unchanged. A direct post records the author as payer, so its refunds behave as before.
- **Older markets.** A market at rule-set version 1 (the version it stamps on each trigger) knows only `PER_SHARE` and checks an eighteen-field message: the table above without `escrowShape`. The SDK reads the market's `PROTOCOL_VERSION` and signs what that market checks. A signature made for one version fails on the other.
- **Nodes.** Existing nodes serve sponsored covenants without an upgrade. A sponsored post emits the same event as a direct one.
- **SDK.** Sponsored posting adds new functions. Existing direct posting code is unaffected.

## Reference Implementation or High Level Design

The Specification section is the high level design.

## Security Considerations

- **What the sponsor sees.** What the chain will show after posting, a little earlier: the layers, commitment, committee, ceiling, hook and payload size. Never the payload or a private condition. A sponsor that does not post has still seen this.
- **Timing.** The lifetime counts from inclusion, so within the deadline the payer chooses when the clock starts, or does not post at all. A covenant with a public time window is refused once `t1` has passed. A short deadline bounds both.
- **An authorization open to any payer.** With `payer` zero, anyone who holds the signed covenant can post it first. They pay the full cost and become its payer, and the intended sponsor's post is then refused with `AuthConsumed`. Naming the payer prevents this.
- **One covenant, posted twice.** Two authorizations with different nonces over the same sealed covenant can both post, so a hook may run twice. Hooks and apps SHOULD key on the commitment, not the trigger id.
- **The app chooses the committee,** and the author usually cannot judge it. If a member becomes unusable after signing, the post is refused and the author signs again.
- **Contract-wallet authors.** A wallet whose check uses its whole 250,000 gas fails the payer's transaction. The SDK's simulation catches this before any gas is spent.
- **Duties follow the app.** Settling at expiry, retrying a hook and revealing a covenant whose bounty was waived remain the app's job.

## Changelog

```
2026-12-14 Initial draft
2026-12-23 Add sponsoring under the end-to-end covenant protocol
```
