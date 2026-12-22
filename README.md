# Nillion Design Proposals (NDPs)

This repository holds the Nillion Design Proposals (NDPs). An NDP is a design document that describes a new feature, standard or process for the Nillion Network, or gives information to the Nillion community. Each NDP gives a concise technical specification and the rationale for it.

NDPs are the main mechanism to propose changes, to collect community input, and to record design decisions.

The NDP process itself is defined in [NDP-1](ndps/ndp-0001/README.md). Read it before you write a proposal.

## NDP Index

| NDP | Title | Category | Status |
| --- | ----- | -------- | ------ |
| [1](ndps/ndp-0001/README.md) | NDP Purpose and Guidelines | Process | Draft |
| [2](ndps/ndp-0002/README.md) | Network Rules, Security and Properties | Informational | Draft |
| [3](ndps/ndp-0003/README.md) | Gossip Message Encoding | Standard | Draft |

## Statuses

- **Draft**: Open for discussion. Can change freely. Gets a number when its pull request is opened.
- **Review**: The author considers the NDP complete. The community reviews it.
- **Final**: Accepted. Only corrections and clarifications are allowed.
- **Withdrawn**: The author stopped work on the NDP.
- **Rejected**: The community did not reach rough consensus.
- **Superseded**: Replaced by a newer NDP.

## How to Propose an NDP

1. **Discuss the idea.** Share the idea publicly with the community first (venue: TBD), to check that it is new, useful and likely to get support.
2. **Write a Draft.** Copy the template from [NDP-1](ndps/ndp-0001/README.md#ndp-template) to `ndps/ndp-xxxx/README.md`. Use `NDP: xxxx` and `Status: Draft` in the header. Do not pick a number.
3. **Open a pull request.** An editor assigns the next free number. Rename the folder to `ndps/ndp-NNNN/` (4 digits, for example `ndps/ndp-0004/`) and set the number in the header. The editor checks that the Draft is complete, in scope and well-formed, then merges it.
4. **Move to Review, then Final.** When the NDP is complete, ask an editor to move it to Review. It becomes Final once there is rough consensus and no substantial objection remains unanswered.

Merging a Draft does not mean it is accepted. It means the proposal is well-formed and open for discussion.

## Editors

Editors check format and scope, assign numbers and change status. Editors do not judge the merit of a proposal.

## License

All NDPs are released under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/): copyright and related rights are waived.
