```
NDP: xxxx
Title: HyperCore Settlement: Private Conditional Orders on Hyperliquid
Author: David Butler <david.butler@nillion.com>
Status: Draft
Category: Standard
Created: 2026-12-11
License: CC0-1.0
Requires: 1
```

# NDP-xxxx: HyperCore Settlement: Private Conditional Orders on Hyperliquid

## Abstract

This NDP describes a new covenant version that integrates Blacklight with Hyperliquid, in particular with HyperCore, the exchange's API. This version allows an app to seal a trader's pre-signed Hyperliquid order to a committee of Blacklight nodes, under a condition on Hyperliquid's own mark price. When the condition holds, the members exchange shares over the peer-to-peer network (prerequisite to this feature, NDP-XXX), rebuild the order, and submit it to HyperCore. No share and no order ever appear on Ethereum. The exchange's answer is the only finality.

This is an integration against HyperCore, not HyperEVM. A later integration may consider Blacklight integrating with HyperEVM.

This NDP outlines how this integration is achieved.

## Motivation

At the outset of Covenants it was not clear which use cases would be the most useful first. Since then it has become clear that trading is one of the first places to look. The natural venue for that is Hyperliquid, which has some of the highest trading volume. HyperCore, the exchange's API, is the simplest and fastest way to integrate to start with, and gives users the most value. In the future we may consider a HyperEVM integration.

Every conditional order on Hyperliquid is public: stop-losses, take-profits and other trigger orders. The exchange holds a native trigger order from the moment it is placed, and anyone who reads the exchange can see its level. A trader who wants a hidden one today runs a bot with a hot key, or accepts the exposure.

Integrating any new chain or venue into the Covenants protocol takes the same three things:

- Read the venue's own price feed natively.
- Act on the venue directly and quickly when the condition holds.
- Settle on the venue.

The covenant itself still remains on Ethereum: it is posted there, committed to there, and expires there. Only the price source and the settlement move to the venue.

Before this design, the protocol could do none of this for Hyperliquid:

- Its price feed was a median of centralised exchanges with a dwell, so a condition on Hyperliquid's own mark could not be expressed, and a fire landed tens of seconds after the level.
- Its only settlement was an Ethereum hook, reached through a public reveal.
- Every covenant posted a deposit sized for Ethereum gas, and this trade spends none.

HyperCore is the first venue built this way, in a shape the next venue can copy. The goal is for **app builders**: an app can offer its traders stops, take-profits, conditional entries and brackets on their own Hyperliquid account that nobody sees before they execute, not the public and not the exchange.

## Terminology

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY" and "OPTIONAL" in this document are to be interpreted as described in RFC 2119 and RFC 8174.

Covenant, Author, Payload, Committee, Commitment, Trigger and Condition are used as in NDP-2. In addition:

- **HyperCore**: Hyperliquid's exchange and its public API (REST and WebSocket).
- **Mark price**: Hyperliquid's own mark for a perpetual. It is the price that fires the exchange's own take-profit and stop-loss orders.
- **App**: the app layer, and the user this functionality is aimed at. An app builder builds an app that lets people set up covenants easily, most likely through sponsored posting, where the app pays for the post. The app builds the payload in the trader's browser, picks the committee and posts, so the app becomes the Author.
- **Trader**: the owner of the Hyperliquid account the order trades on.
- **Agent key**: a key the trader approves on Hyperliquid to sign orders for the account (Hyperliquid calls it an API wallet). It can trade but cannot withdraw.
- **Order period**: a three-day slot. The exchange only accepts an order whose nonce is close to its own clock, so one signed order is valid for about three days.
- **Copy**: the order, signed by the agent key for one order period.
- **Ladder**: one copy per order period across the covenant's life, built by the SDK.
- **Turn**: the moment one order period ends and the next begins.
- **Label**: the order's 16-byte client order id. It is random, sealed in the payload, and carries the copy's index in its last byte.
- **Peer-to-peer communication**: committee members send shares to each other directly over authenticated connections on the peer-to-peer network, instead of posting them on Ethereum (prerequisite to this feature, NDP-XXX).
- **Finished**: a member that will never send anything to the exchange for a covenant again.
- **Note**: a signed record a member keeps of what it saw and did for one covenant.

## Specification

The Specification has two parts:

1. What this integration adds to each part of the protocol.
2. How we expect an app builder to use it, with one worked example.

One limit of Hyperliquid shapes the whole design. The exchange accepts an order only if its nonce, a timestamp, is within about two days before and one day after the exchange's own clock. So a signed order can only be submitted within a three-day order period, and a covenant that lives longer cannot hold one order signed for its whole life. Instead, the app signs the same order once for each order period the covenant may live through, and the nodes submit the copy whose order period contains the moment the condition holds. The copies, the ladder, the turns and the check of earlier copies below all follow from this limit.

### What This Adds

#### The covenant

A HyperCore covenant uses a new covenant version in its sealed record (value 3). When a node sees that version, it knows three things: the condition is read from Hyperliquid, the shares travel only peer to peer, and the payload is a signed Hyperliquid order to submit to HyperCore.

The condition is on the mark price of a Hyperliquid main-dex perpetual, named by the exchange's own asset index (below 10,000). The comparators are the record's existing ones: at or above a level, at or below a level, a time window, or a level inside a window. The order may trade a different perpetual from the one the condition watches.

The payload is the trader's order, written once, plus one signature per order period. Each copy is immediate-or-cancel, so nothing ever rests on the book. Copy `i` has nonce `base + i × 3 days`, so there is exactly one copy per order period, and the payload MUST NOT hold two copies for the same order period. The layout is (multi-byte integers big-endian):

| bytes | field |
|---|---|
| 1 | format, `1` |
| 1 | network: `0` testnet, `1` mainnet |
| 20 | the trader's account address |
| 16 | label base, last byte `0` |
| 4 | asset index, below 10,000 |
| 1 | flags: bit 0 buy, bit 1 reduce-only, bit 2 builder present |
| 1 + n | price string, exactly as signed |
| 1 + n | size string, exactly as signed |
| 0 or 22 | builder address and fee, in tenths of a basis point, at most 100 |
| 8 | base nonce, in milliseconds |
| 1 | number of copies, 1 to 30 |
| 4 | bitmap of each signature's recovery byte |
| 64 per copy | signature `r ‖ s`, low `s` |

The payload MUST NOT exceed 2,016 bytes, which is the plaintext cap less the 32-byte nonce. Thirty copies cover just under 90 days, the longest time to live the market allows.

#### The contracts: a third escrow shape, `NONE`

Every covenant on Ethereum today escrows a deposit, because something comes back to Ethereum when it fires and somebody has to be paid for the gas. Under `PER_SHARE`, every member posts its share on chain and the reconstructor posts the result. Under `SINGLE_POSTER`, one member posts the result with the others' attestations. Either way, the deposit pays the nodes that do that work, and runs the author's hook.

In this version of the protocol, a HyperCore covenant sends nothing back to Ethereum. The shares travel peer to peer, the order goes to HyperCore, and the exchange's answer is final. Submitting to HyperCore costs a node no gas. So there is no result to post, no hook to run and no node to repay. A deposit would sit locked with nobody to pay, and the market's result paths would stay open for something that should never happen.

`NONE` says this on chain. `TriggerMarket.EscrowShape` gains `NONE` as its third member, appended:

- A `NONE` post escrows nothing and carries no value. The NIL protocol fee is still taken from the payer at posting and is never refunded. The shape is covered by the sponsored-post signature, so a sponsor cannot change it.
- The market MUST refuse a `NONE` post that names a hook (`HookForbiddenForShape`), because a hook only runs on a result and a `NONE` covenant never returns one.
- The market MUST refuse every result path for a `NONE` trigger: share posting, result posting, the attested result and no-show reports. No share can be anchored, no result posted and no counter moved.
- The market MUST refuse an on-chain cancel. There is no deposit to refund, and a cancel on Ethereum cannot stop an order that was already signed. The cancel that works today is revoking the agent key on the exchange.

  *Owed:* the initial testnet implementation of the protocol's cancel feature does not cover HyperCore covenants. It needs to be extended so that a HyperCore covenant can be cancelled through the protocol, one covenant at a time, and not only by revoking the agent key.
- After expiry, anyone MAY call `settleExpired`. It pays and refunds nothing.

A node MUST refuse a covenant whose public shape and sealed version disagree. The only pair this integration serves is the new covenant version with `NONE`.

If a later version brings a closing record back to Ethereum, it will need a deposit to pay for it, and so a different shape.

#### The registry

The reachability record gains **capability bit 3**. A node MUST publish it only while it is configured for HyperCore. The SDK's default picker MUST keep only nodes that publish it.

#### The node

A node configured for HyperCore needs outbound HTTPS and WebSocket access to the exchange. It needs no exchange account, no key and no funds. A node configured for Hyperliquid mainnet MUST refuse to start in HyperCore mode until a separate rollout decision. When it sees a covenant of the new version, it does the following.

1. **Checks the payload.** It MUST check that the payload is well formed: its layout and field lengths, the copies' nonces, and that its network matches the node's. It does not judge the contents of the order. A member that finds the payload malformed never submits it, and records it as declined.
2. **Watches the price on Hyperliquid.** It keeps one WebSocket to the exchange and subscribes to the mark of every perpetual its live covenants name. It judges the condition when each price arrives, and at least once a second. It sends a heartbeat every 15 s. After 30 s with no messages, it MUST abstain on every HyperCore condition and reconnect, backing off from 1 s to 60 s. There is no dwell and no cross-venue check.
3. **Sends its share when the level is crossed.** It sends its share to the other members by peer-to-peer communication, never to Ethereum.
4. **Rebuilds the order.** A member that holds `k` shares that rebuild to the commitment, and whose own feed agrees, MUST submit to the HyperCore exchange. Every such member submits. There is no designated poster, rank or delay, because the exchange's nonce rule drops duplicates.
5. **Picks the copy for now.** It selects the copy whose order period contains its own clock's time. It MUST NOT send within 150 s of a turn, before or after, because the exchange accepts no copy within about two minutes of one. The node's clock MUST be within 20 s of true time.
6. **Checks earlier copies, after the first order period.** Before it sends any copy other than the first, it MUST read the exchange's order status for every earlier copy's label, and MUST send only if every one is unknown to the exchange. A failed read is retried, never skipped. This is what keeps a covenant from executing twice when some members missed the fire.
7. **Submits to HyperCore.** It sends the copy to the exchange's API exactly as the agent signed it. Once it has held `k` with its feed agreeing, it owes the submission: it retries the same copy, waiting 2 s and doubling up to 60 s, until the exchange answers or the copy's order period ends, whatever its feed shows meanwhile. A transport failure is not an answer.
8. **Settles on the exchange's answer.** A fill, even partial, ends the trade. A refusal also ends it: band missed, reduce-only with no position, margin, nonce window or unknown agent. Nothing is resubmitted. A member refused as a duplicate MUST read the copy's label about two seconds later, and record what the exchange recorded under it. Once answered, or once its read finds a spent copy, the member is finished: it sends nothing more and stops judging.
9. **Writes a note.** Each member writes one signed note per covenant, with one of four outcomes: *fired*, *declined* (own feed had not crossed, a copy was already spent, or payload malformed), *never reached k*, or *venue rejected* (with the class of the answer). A note says whether its answer came from the member's own submission or from reading the label. It names the covenant, the commitment, the copy index, the label base and the member's time. It MUST NOT contain the trader's address, the order, a signature, a share or the exchange's text. Notes are sent to the other members, kept for the covenant's life plus 30 days, and never served publicly. A note closes nothing at the node that receives it.

Throughout, the rebuilt order exists only in memory. It is zeroised when the member is finished or the covenant expires, and is never written to disk. Before any request leaves the node, the member records which copies it submitted, and later the answer, so that a restart neither submits twice nor writes a second note.

#### The SDK

The SDK gives the app everything it needs to build and post a HyperCore covenant from the trader's browser:

- **The agent key.** By default there is one key per app per trader. Its name is derived from the app's name and the trader's address, so the app can find it on the exchange's public agent list. The key itself is derived from the trader's wallet signature over a message naming the network, the app, the trader and the key's validity end. The trader approves it once, for up to 180 days. The app holds the key only for a visit and stores neither the key nor the signature.
- **A key for one covenant alone.** As an exception, the app MAY use a key that is generated in the browser, signs the copies, and is deleted before its address is approved, so an honest app never holds an approved key. Its validity end is drawn at random: the signing time plus the horizon, plus between 30 minutes and one day. Because the post must land within 25 minutes of signing, the end always falls after the covenant's expiry, and it equals nothing on Ethereum. The order is sign, delete, approve, post.
- **The ladder.** It signs the order once per order period across the horizon, with a random label, and writes the payload.
- **The approvals.** It builds the agent approval and the builder-fee approval for the trader's wallet to sign. The agent approval MUST be acknowledged by the exchange before the post.
- **The post.** It posts through `postTriggerSponsored` with a fresh author key, the `NONE` shape, a gas ceiling of zero and no hook. The sponsor pays the NIL fee and the gas.
- **Reading the outcome and revoking.** It reads an order's status on the exchange by label, and builds the action that revokes an agent.

The SDK MUST refuse to build a HyperCore covenant with a public condition, which would publish the asset and level. It MUST refuse a horizon longer than the copy cap, the market's maximum time to live, or the agent's remaining validity less a 30-minute floor. It MUST refuse a price, size or asset the exchange's format rules would refuse. It MUST NOT post more than 25 minutes after signing.

### The App Builder's Flow: A Hidden Stop-Loss

A trader holds a long ETH position on Hyperliquid and wants a stop at 3,000 that nobody can see. The app builder's app gives them one.

1. **Set up the app, once.** The app builder chooses a builder address, which earns the app's fee on fills, and a sponsor key, which pays for posts. The sponsor key MUST NOT be linked to the builder address or to any public identity of the app, because the exchange publishes which builders an account approved. Otherwise a watcher could link the trader's account to the post on Ethereum.
2. **The trader's first visit.** The trader connects their wallet and signs the app's key message, from which the SDK derives the app's agent key for this trader. The trader then signs two approvals on Hyperliquid: the agent key, for up to 180 days, and the app's builder fee. Each happens once. On later visits the trader signs only the key message.
3. **Set the stop.** The trader picks the condition (ETH mark at or below 3,000), the limit price (no worse than 2,970), the size, reduce-only, and how long the stop should stand, say 30 days. The SDK signs one copy for each order period, 11 copies in this case, seals them to a committee of nodes that publish the HyperCore bit, and the app's sponsor posts the covenant with the `NONE` shape. The trader needs no ETH and no NIL.
4. **Tell the trader when it is live.** The covenant is live only once the post is in a block and the members have seen it and subscribed to the mark, some tens of seconds after the post. The app SHOULD report the stop as live only after that.
5. **ETH hits 3,000.** Each member sees the price on its own Hyperliquid feed and sends its share to the others. Every member that holds `k` shares, and whose feed agrees, rebuilds the order and submits the copy for the current order period. If the level is hit in the fourth order period, each member first asks the exchange whether copies 0 to 2 were used. The first submission to arrive fills, about a second after the print. The exchange refuses the rest as duplicates. The position closes at 2,970 or better. If no buyer is inside that limit, the copy is cancelled and the trade is over.
6. **Show the outcome.** Nothing about the fill reaches Ethereum, so the app reads the order's status on Hyperliquid by its label and tells the trader: filled, cancelled, or not yet fired. *Unknown* means either that the level has not been hit or that the exchange could not be reached, and the app cannot tell which.
7. **Cancel or renew.** To cancel, the app revokes the agent key on the exchange, which kills every copy it signed and so ends every trade the app placed for this trader with that key. To cancel one trade alone, the app must have used a key for that covenant alone. Renewing the app's key before it expires also ends the trades still running under the old one, so the app says so first. After a fill, the unused copies stay valid until their order periods end, so the app SHOULD offer to revoke a covenant-only key once it sees the fill.

The same flow covers a take-profit, a conditional entry (reduce-only off), and a bracket, which is two reduce-only covenants: the one that fires second finds no position and is refused.

### Exchange Assumptions

The design depends on these Hyperliquid rules. Where testnet measurements differ from the documentation, the measured value is given. If one of them changes, the fix is a node release and a new payload format, never a contract change.

- **A1** The exchange accepts a nonce from two days before its clock to one day after. On testnet each bound sits 120 s inside the documented one. So order periods never overlap, and no copy is accepted within 120 s of a turn.
- **A2** Nonces are per signer. Any action the exchange processes spends its nonce, including a refused one. A second action with a spent nonce is refused as a duplicate.
- **A3** Anyone may submit a signed action. The exchange checks the signature against the approved agent.
- **A4** An account may hold one unnamed and at least three named agents, each valid for at most 180 days. Revoking an agent makes the orders it pre-signed invalid. A revoked or expired agent keeps its slot until the exchange's hourly sweep.
- **A5** The exchange reports an order's status by account and label. A refusal with a documented status is recorded under the label. Some refusals are not, such as an unapproved builder fee. The exchange accepts a second order under a label it has already seen, so a label does not stop a repeat, and each copy carries its own.
- **A6** The venue is trusted to execute the order it receives.
- **A7** Fewer than `k` committee members collude, as in NDP-2.

### Security Properties

- **P1 Order confidentiality**: before any `k` members hold their shares, nobody learns the order, its account, or that it exists. One share reveals nothing.
- **P2 No link on Ethereum**: nothing on Ethereum names the trader's account, and no field of the post equals a field on the exchange. This holds only if the app's paying key is unrelated to its builder address.
- **P3 Custody**: the trader's funds never leave the exchange. Nodes hold no key and no funds.
- **P4 Price bound**: the order executes at the trader's limit or better, or not at all. A reduce-only order never flips a position.
- **P5 At most once**: within an order period the exchange refuses duplicates, and across order periods the check of earlier copies stops a later copy.
- **P6 Latency**: about one second from the price print to the exchange's answer, or up to five minutes when the level is hit near a turn.
- **P7 Chain footprint**: Ethereum shows a `NONE` post, its committee, threshold, expiry, commitment, ciphertext length, a fresh author key and the sponsor. Later, an expiry event if someone calls for one. Nothing else.

Not protected: early execution by `k` colluding members, the condition from committee members, and the fact that an account approved an agent and when.

## Rationale

**Pre-signed copies, not a threshold-signed agent.** The alternative was for the committee to hold shares of an agent key and sign a new order when the condition holds. That would remove the ladder, the fixed size and the horizon cap. It was rejected because a Hyperliquid agent cannot be limited to one market or one position: `k` colluding members could open leveraged trades on the account and lose the trader's margin. It would also put a long-lived key share on every node's disk. It remains the candidate successor, once a slashable bond larger than the account at risk exists or Hyperliquid offers scoped agents.

**Not native trigger orders, and not HyperEVM yet.** A native trigger order is the public stop this design exists to replace. Settling through a contract account on HyperEVM is a separate design and is parked.

**The ladder is an SDK technique, not a protocol rule.** The protocol carries whatever signed copies the app seals, at most one per order period. A short trade needs one copy, which is a valid three-day covenant. Allowing two copies in one order period would force the protocol to choose between orders, which it never does.

**Hyperliquid's own mark, from one source.** A stop meant for Hyperliquid should fire on Hyperliquid's prices, the same ones that fire the exchange's own stops. The centralised-exchange median cannot express that and is tens of seconds slower. Instead of the dwell and the cross-venue check, the design relies on `k` independent observers that must each agree. The trader's limit price bounds the fill.

**A `NONE` shape, not an ordinary covenant that never resolves.** Posting with an ordinary shape and never resolving would have hidden the venue, but it would also have locked a deposit nobody spends and left the market's result paths open. `NONE` says plainly "this settles elsewhere" and closes every path on chain. With one venue, that tells an observer the covenant is a Hyperliquid one; this was accepted. A closing record on Ethereum is not in this version. Likely, a future version of the protocol must reconcile all covenants on Ethereum once they have been settled on the destination chain. This is not yet in the core protocol, so this version of the Hyperliquid integration does not consider it. Hence, we introduce the `NONE` shape for now.

**Every holder submits.** On Ethereum, one designated poster avoids paying gas `k` times. On Hyperliquid, submitting costs nothing and the exchange drops duplicates by nonce. So every member that reaches `k` submits at once, and redundancy is free.

**The exchange's record decides, not a note.** An earlier design had the first member to fill send a note telling the others to stop. That was rejected: one forged note would silence every honest member. Notes are now receipts only. A member that might send a later copy asks the exchange whether an earlier one was used, which costs one round trip (about 290 ms) and only in order periods after the first.

**The crossing is the event.** Once a member has reached `k` with an agreeing feed, it keeps retrying until the exchange answers, even if the price moves back. That is how the exchange's own stop orders behave, and the limit price in the copy, not the node's feed, is the trader's protection.

**One agent per app.** An account has only three named agent slots, shared across every app and bot the trader uses. One key per covenant would use them up quickly. One key per app uses one slot. The key for one covenant alone is kept because, until there is a protocol-level cancel, it is the only way to cancel one trade without cancelling all of them.

**A random validity end.** The exchange lists every account's agents and their validity ends publicly. If the end equalled the covenant's expiry on Ethereum, a watcher could link the two. A random offset leaves only a timing correlation.

**No node reward from fires.** Nodes spend no gas, so there is nothing to repay. Nodes earn emissions. The app's builder fee is the app's. The protocol takes nothing from fills.

**Notes now, consequences later.** Nothing in this version punishes a node. The notes are the evidence a later accountability design will use, and the exchange's own fill record is the ground truth they are checked against.

**Not settled:**

- Whether a delisted perpetual's index is ever reused.
- When, and under what conditions, Hyperliquid mainnet is served.

**Future work:**

- A closing record on Ethereum, once the core protocol reconciles covenants settled on other chains.

## Backwards Compatibility

- **Contracts.** `NONE` is appended to the enum, and storage is appended only. It arrived with the second protocol rule-set version, alongside `SINGLE_POSTER`. Existing `PER_SHARE` and `SINGLE_POSTER` covenants behave as before.
- **Nodes.** A node that does not know the new covenant version does nothing with it and posts nothing about it. A node that knows it but is not configured for HyperCore does nothing and does not publish bit 3.
- **Crypto core.** The sealed record gains a third version. Its length and the public length checks are unchanged.
- **SDK.** An older SDK cannot post a `NONE` covenant or sign a sponsored post for one.
- **Exchange changes.** A change in any of A1 to A5 is handled with a node release and a new payload format, never a contract change.

## Reference Implementation or High Level Design

The Specification section is the high level design.

## Security Considerations

- **Early execution.** Any `k` members can rebuild the order at any time after the post and send it. For a stop, that closes the position at the market price before the level. For a breakout entry, it opens the position before the breakout. Nothing punishes this yet.
- **Front-running.** A member holding `k` sees the order about a second before the exchange does, or up to five minutes before near a turn, and could trade ahead of it. The trader's limit still holds; what can be taken is the room inside the band.
- **Silent failure.** If fewer than `k` members are up and agree when the level is hit, nothing happens and nothing says so. If the exchange cannot be reached, members retry for as long as the covenant lives and nothing reports the delay. If every member that saw the level restarts before the exchange answers, the attempt is lost until the level is crossed again.
- **Single source.** The price is Hyperliquid's mark and nothing else. A hostile feed at one node can make that node abstain or send early, but it cannot fire the covenant alone.
- **The agent key's reach.** The key can place or cancel any order on the account, change leverage and margin, and move funds between sub-accounts or into a vault. It cannot withdraw, send to another address, or approve another key or builder. An app that keeps the key, or a site that tricks the trader into signing the key message, holds that power until the key expires or is replaced. Traders should sign the key message only on the app's own site.
- **Leftover copies.** After a fill, the unused copies stay valid until their order periods end. Unless the trader revokes the agent, `k` colluding members can send one: a repeated exit finds no position, but a repeated entry opens one.
- **Unrecorded refusals.** A refusal the exchange does not record under the label ends the trade only at the members that saw it. A member that missed it may send a later copy, which fills if the cause has gone.
- **Linkability.** The exchange's public agent and builder lists show that an account approved a key and roughly when, and which app's builder it uses. A watcher may match that moment to a post on Ethereum. The ciphertext length shows roughly how many copies a ladder holds. Nothing is padded or delayed to hide either. The checks of earlier copies show the exchange which nodes watch an account.
- **Turns and clocks.** A fill accepted just before a turn might not yet show in a read made just after it. The 150 s guard closes that gap unless a member's clock runs more than about 270 s fast. A fast clock near a turn can spend the next copy for the whole committee.
- **Shared exchange limits.** The exchange limits requests per IP and actions per address. An agent's order is charged to the trader's address, not the agent's. Duplicates are not charged on testnet, so a fire normally costs the trader one action, however many members submit. An author with no stake can make a committee submit on its behalf for the price of the NIL fee. This risk is open.
- **Data at rest.** The rebuilt order, including the trader's address, exists only in the memory of members holding `k`. Notes, logs and restart state never hold the address, the order or a signature.

## Changelog

```
2026-12-11 Initial draft
```
