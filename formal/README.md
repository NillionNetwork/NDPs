# Formal definitions in Lean

This folder holds Lean formalisations of NDPs: the rules of a proposal written as definitions a computer checks, the claims it makes written as statements, and proofs of some of those statements.

**This is a trial.** We do not yet know whether it grows into one model of the whole protocol or stays as one standalone library per NDP, and we have not worked out how the pieces would fit together. The aims are to find gaps while a proposal is still being designed, and to give readers something precise where the text leaves a question open.

## What is here

| NDP | Library | Start with |
|---|---|---|
| Author-Driven Committee Selection ([ndp-draft-xxxx.md](../ndp-draft-xxxx.md)) | [AuthorDrivenCommitteeSelection/](AuthorDrivenCommitteeSelection/) | [README.md](AuthorDrivenCommitteeSelection/README.md) |

Each library has one document next to its Lean files. Its `README.md` is a commentary on the Lean, file by file, to read with the Lean open. It also gives the status, what is not modelled, and the open points.

## Two words

- **Formally specified:** written in Lean as a definition or statement that Lean accepts. This does not claim that anything is true.
- **Formally verified:** proved as a theorem Lean has checked, under the assumptions the theorem names.

A proof shows that a Lean statement follows from the Lean definitions. Whether the definitions say what the NDP means is for a human reader to judge.

## How to build

Install [elan](https://github.com/leanprover/elan), which reads the Lean version from `lean-toolchain`. Then, from this folder:

```bash
lake exe cache get
```

```bash
lake build
```

The first command downloads a prebuilt Mathlib, so that it is not compiled from source. Lean `v4.37.0` and Mathlib `v4.37.0` are pinned by `lean-toolchain` and `lake-manifest.json`.

## Layout

One Lean project, one library per NDP. A library `Name` is the file `Name.lean` and the folder `Name/`, and is declared in `lakefile.toml`.
