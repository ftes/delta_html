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

One-time setup: restrict the GitHub `release` environment to `v*` tags. In
[Hex package settings](https://hex.pm/packages/delta_html), enable staged publishing
and add a [workload identity](https://hex.pm/docs/workload-identity) for owner
`ftes`, repository `delta_html`, workflow `elixir.yml`, environment `release`.
The workflow filename and environment must match exactly. No API key is needed.

1. On green `main`, preview the version, installation examples and changelog changes
   with `release/release.exs delta_html --dry-run X.Y.Z` from a checkout of
   [ftes/ci](https://github.com/ftes/ci/blob/main/release/release.exs).
2. Run the same command without `--dry-run` to push the release commits and tag.
   Once both checks on `vX.Y.Z` pass, GitHub Actions verifies the tag is on `main`,
   matches `@version` and has release notes, then stages the package and docs on Hex.
3. Review and approve the staged release on Hex within six hours. The workflow
   creates the GitHub release from the changelog once the Hex release is live.
   If the job times out, check Hex before retrying. If already published, create
   only the GitHub release with `gh release create vX.Y.Z --verify-tag --notes-file <file>`.
