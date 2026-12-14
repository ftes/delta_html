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

## Dependency updates

The oldest lane uses `.tool-versions.oldest` and `mix.lock.oldest`. It tests the
minimum supported version of each runtime dependency, currently LazyHTML 0.1.13.
When changing a minimum, regenerate the oldest lock in a clean checkout using the
oldest toolchain. Temporarily pin the dependency to the exact minimum, update it,
restore `mix.exs`, and verify `mix deps.get --check-locked` and `mix test --exclude quill`.
Save that lock as `mix.lock.oldest`. Renovate updates the current lane only.

`usage-rules.md` ships with the library for consumers. For contributor skills,
run `MIX_ENV=test mix usage_rules.sync --yes` after dependency changes and commit
`.agents/skills`. The sync workflow does this on same-repository Renovate PRs
and dispatches `ci.yml` for the resulting commit.

## Repository automation

Enable the Renovate and CodeRabbit GitHub Apps for this repository to use their
shared presets. To enable OpenCode reviews, maintainer `/agent` commands and
nightly simplifications, install the OpenCode GitHub App, configure the Actions
secret `CLAUDE_CODE_OAUTH_TOKEN`, then set the Actions variable `OPENCODE_ENABLED`
to `true`. See [ftes/ci](https://github.com/ftes/ci) for model selection.

Automatic reviews read the PR diff from the default-branch workflow. Nightly
proposals must pass `mix check` in a separate GitHub Actions job before the
publisher opens a PR.

## Releasing

One-time setup: restrict the GitHub `release` environment to `v*` tags. In
[Hex package settings](https://hex.pm/packages/delta_html), enable staged publishing
and add a [workload identity](https://hex.pm/docs/workload-identity) for owner
`ftes`, repository `delta_html`, workflow `ci.yml`, environment `release`.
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
