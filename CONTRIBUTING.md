# Contributing to Nifoy

Start with the [setup guide](README.md#getting-started). Keep changes focused
on frontend development. Nifkit defines the TS and TSX syntax. Nifoy plans
files, compiles Nim and runs the frontend tools.

## Branches and pull requests

- Start feature, fix, documentation and CI branches from `devel`. Send regular
  pull requests to `devel`, the default branch. Keep your branch up to date,
  resolve review threads and get one approval after the latest push. Use a
  merge commit or squash merge.
- Prepare releases on `release/vX.Y` or `release/vX.Y.Z` and merge the
  preparation PR into `devel`. After the compatibility run succeeds, open a
  PR from `devel` to `main`. The merge must preserve the verified tree.
- Only the repository's own `devel` and `hotfix/*` branches can propose
  changes to `main`. Use a merge commit for promotions.
- Branch urgent hotfixes from `main` and run the full suite. Synchronize
  `main` back into `devel` after a hotfix.

## Verification

From the repository root, install the CLI and run the Nim and Node.js tests.

```sh
nimble install -y
nimble test -y
node --test tests/test_notices.mjs
```

For changes to project generation or Vite integration, build all three starters
in a fresh directory. For test runner changes, also run `nifoy test` in
[examples/counter](examples/counter). Add focused regression tests and update
the relevant examples and docs. Include the user-visible changes and test
results in your PR.

Contributions are provided under the [MIT license](LICENSE).
