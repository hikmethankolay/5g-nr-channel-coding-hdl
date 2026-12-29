# Contributing

1. Read the [development guide](docs/development.md). It has the steps, naming rules and HDL rules.
2. Change the reference model first, then the HDL design. Never edit `rtl/` or `data/` by hand.
3. Rebuild the core with `buildCore` and run its tests, including the RTL test.
4. Update the block page in `docs/blocks/` when ports, timing or results change. Write only numbers you
   measured.
5. Run `python3 tools/checkDocs.py`. Diagrams are changed in `docs/diagrams/content.py`, see the
   [development guide](docs/development.md#documentation-and-diagrams).
6. Commit a change to `hdl/` together with its regenerated `rtl/` folder.
7. Write commit messages as [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/), see below.
8. In the pull request, say which clause of TS 38.212 the change concerns and paste the test output.

## Commit messages

```text
type(scope): short description

Why the change is needed, with the clause of the specification.
```

* Lower case, imperative ("add", not "added"), no full stop, at most 72 characters in the first line.
* **Types:** `feat`, `fix`, `docs`, `test`, `build`, `ci`, `refactor`, `perf`, `chore`.
* **Scopes:** `crc`, `segmentation`, `ldpc`, `polar`, `small-block`, `pbch`, `uci`, `ulsch`, `dci`, `sidelink`, `wakeup`,
  `tools`.
* A change to the ports of a core or the inputs of a function gets `!` and a footer:

```text
feat(small-block)!: add signal detection outputs to the decoder

BREAKING CHANGE: small_block_decoder_hdl has two new ports, out_peak and out_energy.
```

Do not commit 3GPP documents or text copied from them. The folder `specs/` is ignored by Git.

## Reporting a problem

When you report a problem, include the MATLAB release, the core, its configuration ports, and the
smallest input that shows it.
