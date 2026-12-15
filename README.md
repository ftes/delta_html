# DeltaHtml

> **Renamed to [QuillDelta](https://github.com/ftes/quill_delta).** Development
> continues there. Replace the old dependency with `{:quill_delta, "~> 0.9.0"}`
> and rename `DeltaHtml` modules to `QuillDelta`. See the
> [migration notes](https://github.com/ftes/quill_delta#migrating-from-delta_html)
> for changes to images and links. Stored documents need no conversion.

[![Hex.pm Version](https://img.shields.io/hexpm/v/delta_html)](https://hex.pm/packages/delta_html)
[![Hex Docs](https://img.shields.io/badge/hex-docs-lightgreen.svg)](https://hexdocs.pm/delta_html/)
[![License](https://img.shields.io/hexpm/l/delta_html.svg)](https://github.com/ftes/delta_html/blob/main/LICENSE.md)
[![CI](https://img.shields.io/github/actions/workflow/status/ftes/delta_html/ci.yml)](https://github.com/ftes/delta_html/actions/workflows/ci.yml)

Render [Quill Delta](https://quilljs.com/docs/delta) documents as HTML in Elixir.
Store the Delta for editing and generate HTML for a web page, email or PDF
without running Quill on the server.

```elixir
delta = %{"ops" => [
  %{"insert" => "Hello "},
  %{"insert" => "world", "attributes" => %{"bold" => true}},
  %{"insert" => "!\n"}
]}

DeltaHtml.to_html(delta)
# => "<p>Hello <strong>world</strong>!</p>"
```

Pass the full document from `quill.getContents()` as JSON, a decoded map or
the list of inserts. DeltaHtml doesn't apply edits (`retain` or `delete`).
Images are opt-in: see [URL policies](docs/security-policy.md#links) before enabling them.

## Installation

Add DeltaHtml to `deps` in `mix.exs` (Elixir 1.18 or later):

```elixir
{:delta_html, "~> 0.8.0"}
```

Run `mix deps.get`, then try the example in `iex -S mix`. Or edit a document
in Quill and compare the Delta, HTML source and preview in the
[interactive notebook](https://github.com/ftes/delta_html/blob/main/notebooks/demo.livemd).

[![Run in Livebook](https://livebook.dev/badge/v1/blue.svg)](https://livebook.dev/run?url=https%3A%2F%2Fgithub.com%2Fftes%2Fdelta_html%2Fblob%2Fmain%2Fnotebooks%2Fdemo.livemd)

## Guides

- [Render a Quill document](docs/getting-started.md) from editor to Phoenix template.
- [Check supported formats and embeds](docs/formats.md) and [differences from Quill](docs/quill-parity.md).
- [Customize the HTML](docs/rendering-options.md) with Quill CSS, mentions or your own renderers.
- [Render untrusted content](docs/security-policy.md) with a policy for links and remote images.
- [Build and validate documents](docs/documents.md) in Elixir with `DeltaHtml.Document` (since 0.8.0).

See [Contributing](https://github.com/ftes/delta_html/blob/main/CONTRIBUTING.md) for development and testing.
