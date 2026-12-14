# Contributing

Use the Elixir and Erlang versions in [`.tool-versions`](.tool-versions) and Node.js 24.15+
with npm for the Quill reference tests.

```sh
mix setup             # Install Mix dependencies and the Quill harness
mix test              # Run all tests, including Quill comparisons
mix test --only quill # Run just the Quill comparisons
mix check             # Run mix lint and the full test suite
```

Without Node.js, run `mix deps.get` and `mix test --exclude quill`. GitHub Actions runs
this subset on the [oldest supported toolchain](.tool-versions.oldest) (Elixir 1.18 on
OTP 27). On the current toolchain it runs `mix check` and compiles the unpacked Hex
package in production mode. `mix precommit` is an alias for `mix check`.

For rendering changes, add a regression test. Tag tests that call the reference renderer
in `quill_harness/` with `:quill`. Record user-facing changes under `[Unreleased]` in
[CHANGELOG.md](CHANGELOG.md).

## Releasing

1. On green `main`, preview the version, installation examples and changelog changes
   with `release/release.exs delta_html --dry-run X.Y.Z` from a checkout of
   [ftes/ci](https://github.com/ftes/ci/blob/main/release/release.exs).
2. Run the same command without `--dry-run` to push the release commits and tag.
   Wait for both GitHub Actions checks on `vX.Y.Z`. Publishing is manual for this repo.
3. From a clean checkout of that tag, run `mix deps.get` and `mix hex.publish --dry-run`.
   Check the version, package files and docs. As a package owner, run `mix hex.publish`
   and approve on Hex if prompted.
4. Once the version is live on Hex, create the GitHub release from the same tag with
   `gh release create vX.Y.Z --verify-tag --notes-file <file>`, using that version's
   changelog section as the notes.
