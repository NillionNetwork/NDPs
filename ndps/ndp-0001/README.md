```
NDP: 1
Title: NDP Purpose and Guidelines
Author: Bruno Martins <bruno.martins@nillion.com>
Status: Draft
Category: Process
Created: 2026-12-07
License: CC0-1.0
```

# NDP-1: NDP Purpose and Guidelines

## Abstract

A Nillion Design Proposal (NDP) is a design document that gives information to the Nillion community or describes a new feature, standard, or process for the Nillion Network. Each NDP gives a concise technical specification and the rationale for it.

NDPs are the main mechanism to propose changes, to collect community input, and to record design decisions.

This document defines what an NDP is, the NDP categories, the NDP workflow, and the required NDP format.

## Motivation

NDPs are intended to be the primary mechanism for proposing new features, for collecting community input on a proposal, issue, or enhancement, and for documenting the design decisions that have been implemented.

### What is Nillion

Nillion is a distributed network focused on privacy and security. It is **NOT** itself a blockchain, but it is a network that can be used to trigger flows in other systems, including blockchains. The Nillion token is a utility token used to pay for services and reward participants.  

## Specification

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY" and "OPTIONAL" in this document are to be interpreted as described in RFC 2119 and RFC 8174.

### What is an NDP

An NDP MUST be a clear and concise technical specification of the feature and a rationale for the feature.

### Roles

* **Author**: Writes the NDP, builds consensus, and records dissenting opinions.
* **Editor**: Checks format and scope, assigns numbers, and changes status. An editor does not judge the merit of a proposal.
* **Reviewer**: Any community member who gives feedback on an NDP.

The current editors are listed in the repository README.

### Category

The NDP category MUST be one of the following:

* **Standard**: An NDP that proposes a new feature or change to the Nillion Network.
* **Informational**: An NDP that provides information to the Nillion community, but does not propose a new feature or change.
* **Wallet**: An NDP that proposes a new feature or change to the Nillion Wallet.
* **Process**: An NDP that proposes a new process or change to an existing process.

### Status

The NDP status MUST be one of the following: 

* **Draft**: Open for discussion. Can change freely. Gets a number when its pull request is opened.
* **Review**: The author considers the NDP complete. The community reviews it.
* **Final**: Accepted. Only corrections and clarifications are allowed.
* **Withdrawn**: The author stopped work on the NDP.
* **Rejected**: The community did not reach rough consensus.
* **Superseded**: Replaced by a newer NDP (see `Superseded-By`).

### Process

Every NDP follows the same path from idea to acceptance. Moving forward at each step depends on community agreement, not on the author alone.

**Idea** -> **Draft** (numbered when the pull request is opened) -> **Review** -> **Final**

#### 1. Discuss the idea

Before writing an NDP, the author SHOULD share the idea publicly with the community (venue: TBD). This checks if the idea is new, useful, and likely to get support, and saves the author from writing a full proposal that will not be accepted.

#### 2. Submit a Draft

The author opens a pull request to this repository with the proposal written in the NDP format.

* The author MUST NOT pick a number. The Draft is opened as `ndps/ndp-xxxx/README.md`, and the header uses `NDP: xxxx`. Here `x` is a placeholder for the number.
* The header uses `Status: Draft`.
* When the pull request is opened, an NDP editor assigns the next free number. The author renames the folder to `ndps/ndp-NNNN/` (4 digits, for example `ndps/ndp-0004/`) and sets the number in the header and the title.
* An assigned number is never reused, also if the pull request is closed without merging.
* An NDP editor checks that the Draft is complete, in scope, and follows this document. The Draft is then merged.

Merging a Draft does **not** mean it is accepted. It means the proposal is well-formed and open for discussion. A Draft can change freely.

#### 3. Move to Review

When the author considers the NDP complete, the author asks to change the status to **Review**. During Review:

* The community reviews the NDP and gives feedback.
* The author MUST answer every substantial objection, either by changing the NDP or by explaining in the Rationale section why the objection was not adopted.
* If the feedback requires large changes, the NDP goes back to `Draft`.

#### 4. Reach Final

An NDP moves to **Final** when there is rough consensus in the community that it should be adopted, and no substantial objection remains unanswered. For Standard and Wallet NDPs, a reference implementation or a high level design MUST also exist.

A `Final` NDP can only receive corrections and clarifications. Any change in behaviour requires a new NDP that lists the old one in `Replaces`. The old NDP is then marked `Superseded`.

#### NDPs that do not move forward

Not every proposal is accepted. If the community does not reach rough consensus, the NDP is marked `Rejected`. If the author stops work on it, the NDP is marked `Withdrawn`. In both cases the NDP and its discussion stay on record, so that future proposals can learn from them.

### NDP Template

#### Header
```
NDP: <number>
Title: <title>
Author: <name <email>>
Status: <Draft | Review | Final | Withdrawn | Rejected | Superseded>
Category: <Standard | Informational | Wallet | Process>
Created: <YYYY-MM-DD>
Requires: <NDP numbers> (optional)
Replaces: <NDP number> (optional)
Superseded-By: <NDP number> (optional)
License: CC0-1.0
```

The `NDP` field is a plain number (for example `2`).

#### Files and Folders

Every NDP has its own folder under `ndps/`, named `ndp-` followed by its number in 4 digits. The NDP itself is the `README.md` of that folder, so that it is shown when the folder is opened. The folder also holds any files that belong to the NDP, such as images, diagrams or formal proofs.

```
ndps/
  ndp-0002/
    README.md
  ndp-0004/
    README.md
    formal/
```

Links to other NDPs and to files inside the folder MUST be relative, for example `../ndp-0002/README.md`.

#### Body

```
Abstract
Motivation
Specification
Rationale
Backwards Compatibility
Reference Implementation or High Level Design
Security Considerations
Changelog
```

##### Rationale

This section describes why the design decisions were made and what other designs were considered and why they were rejected.

##### Backwards Compatibility

The implications of the proposed changes to existing implementations and protocols MUST be clearly described. NDPs that are not backwards compatible MUST include a section describing how the author proposes to deal with these incompatibilities.

##### Reference Implementation or High Level Design

Standard and Wallet NDPs MUST provide a reference implementation or a high level design before they move to `Final`. A reference implementation is RECOMMENDED. It MUST be maintained until the NDP is accepted and merged into the Nillion codebase.

High level design is an alternative to a reference implementation. It is a detailed description of the proposed changes, including diagrams and examples, that allows implementers to understand the proposal and implement it correctly.

##### Security Considerations

Any security considerations MUST be clearly described. This includes potential attack vectors, mitigations, and any other relevant information.

##### Changelog

Every change to an NDP MUST be logged and dated. Each entry SHOULD include the commit hash of the change, so that earlier versions can be found. One entry per line:

```
YYYY-MM-DD <commit> <summary>
```

## Copyright

Copyright and related rights waived via [CC0](https://creativecommons.org/publicdomain/zero/1.0/).
