# Getting Started

`DeltaHtml` converts Quill (Slab) Delta operations into safe HTML on the server.

## Installation

Use Elixir 1.18 or later. Add to `mix.exs`:

```elixir
def deps do
  [
    {:delta_html, "~> 0.7.0"}
  ]
end
```

## Basic Usage

```elixir
DeltaHtml.to_html([%{"insert" => "Hello\n"}])
# => "<p>Hello</p>"
```

You can pass:
- a list of ops,
- a `%{"ops" => [...]}` map,
- or a JSON-encoded Delta document.

Use string keys and insert operations, as returned by `quill.getContents()`.
Edit operations (`retain` or `delete`) and invalid inserts such as numbers
raise `ArgumentError`. Invalid JSON raises `JSON.DecodeError`.
Images, videos and formulas have built-in renderers. Other embeds, including
mentions, require a [plugin](rendering-options.md#plugins).

[Run the interactive Livebook](https://livebook.dev/run?url=https%3A%2F%2Fgithub.com%2Fftes%2Fdelta_html%2Fblob%2Fmain%2Fnotebooks%2Fdemo.livemd)
to compare the same document under different renderers on the main branch.

Each newline ends a block, including when it shares an insert with text.
For example, `%{"insert" => "Title\n", "attributes" => %{"header" => 2}}`
renders the same heading as separate text and formatted newline operations.
An unterminated final line becomes a paragraph. `[]` renders an empty string;
a single newline renders `<p></p>`.

## Typical App Workflow (Quill + DeltaHtml)

Use `DeltaHtml` as a rendering layer while keeping Delta as your stored format:

1. User edits rich text in Quill on the frontend.
2. Frontend sends Quill Delta JSON to backend.
3. Backend stores Delta JSON (not pre-rendered HTML) in database.
4. On next edit page load, backend sends Delta back and Quill rehydrates editor state.
5. For display surfaces (web UI, email templates, exports), backend renders Delta to HTML with `DeltaHtml.to_html/2`.

This pattern avoids dual-source drift (Delta + stale HTML) and keeps edit fidelity for future user changes.

## Common Options

```elixir
DeltaHtml.to_html(delta, preserve_whitespace: true)
DeltaHtml.to_html(delta, quill_css: true)
DeltaHtml.to_html(delta, link_sanitization: :strict)
```

- `preserve_whitespace: true`: wraps output with `white-space: pre-wrap`.
- `quill_css: true`: emits classes for block alignment, direction and indentation.
- `link_sanitization: :strict`: keeps anchors only for explicit HTTP, HTTPS and mailto destinations.

## Recommended Defaults

- Web/email rendering with predictable output:
  use default options (`quill_css: false`, `link_sanitization: :quill`).
- Security-sensitive contexts:
  consider `link_sanitization: :strict`.
- Reusing Quill theme styles:
  set `quill_css: true` and render inside `.ql-editor`. See [rendering options](rendering-options.md).
