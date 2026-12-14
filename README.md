# DeltaHtml

[![Hex.pm Version](https://img.shields.io/hexpm/v/delta_html)](https://hex.pm/packages/delta_html)
[![Hex Docs](https://img.shields.io/badge/hex-docs-lightgreen.svg)](https://hexdocs.pm/delta_html/)
[![License](https://img.shields.io/hexpm/l/delta_html.svg)](https://github.com/ftes/delta_html/blob/main/LICENSE.md)
[![CI](https://img.shields.io/github/actions/workflow/status/ftes/delta_html/ci.yml)](https://github.com/ftes/delta_html/actions/workflows/ci.yml)

Server-side renderer for Quill (Slab) [Delta](https://quilljs.com/docs/delta): keep Delta as your source of truth in storage, rehydrate Quill for editing, and render HTML for display surfaces (web UI, emails, PDFs).

[![Run in Livebook](https://livebook.dev/badge/v1/blue.svg)](https://livebook.dev/run?url=https%3A%2F%2Fgithub.com%2Fftes%2Fdelta_html%2Fblob%2Fmain%2Fnotebooks%2Fdemo.livemd)

Try the [interactive notebook](https://github.com/ftes/delta_html/blob/main/notebooks/demo.livemd):
edit in Quill and see the Delta, HTML source and Elixir preview side by side.

## 30-Second Start

```elixir
# 1) Add dependency
# {:delta_html, "~> 0.7.0"}

# 2) Convert Quill Delta to HTML
DeltaHtml.to_html([
  %{"insert" => "Hello "},
  %{"attributes" => %{"bold" => true}, "insert" => "world"},
  %{"insert" => "!\n"}
])
# => "<p>Hello <strong>world</strong>!</p>"
```

## What This Is Useful For

Typical production workflow with Quill:

1. Use Quill in your frontend edit form.
2. Save only the Delta JSON in your backend/database.
3. When user edits again, load that Delta back into Quill (rehydrate editor state).
4. When rendering rich text (web UI, emails, PDFs), convert stored Delta to HTML with `DeltaHtml`.

This keeps a single source of truth (Delta) while generating HTML only when you need to display content.

## Usage

```elixir
iex> DeltaHtml.to_html([%{"insert" => "word\n"}])
"<p>word</p>"

# With whitespace preservation
iex> DeltaHtml.to_html([%{"insert" => "a   b\tc\n"}], preserve_whitespace: true)
"<div style=\"white-space: pre-wrap;\"><p>a   b\tc</p></div>"
```

### Quill CSS Mode

Use `quill_css: true` to emit Quill-style classes for block attributes:

```elixir
iex> DeltaHtml.to_html(
...>   [%{"insert" => "x"}, %{"attributes" => %{"align" => "center", "direction" => "rtl", "indent" => 2}, "insert" => "\n"}],
...>   quill_css: true
...> )
"<p class=\"ql-align-center ql-direction-rtl ql-indent-2\">x</p>"
```

Quill's stylesheet targets these classes inside `.ql-editor`. Supply that
container and stylesheet or define your own rules. DeltaHtml emits neither.

## Supported Features

Pass a document from `quill.getContents()` as JSON, a `%{"ops" => [...]}` map or a list of
inserts. Apply edits first: `retain` and `delete` raise `ArgumentError`.
Inline formats apply to content; block formats go on the terminating newline.

| Delta attribute | Supported values | HTML |
| --- | --- | --- |
| `bold`, `italic`, `underline`, `strike`, `code` | `true` | `<strong>`, `<em>`, `<u>`, `<s>`, `<code>` |
| `script` | `super`, `sub` | `<sup>`, `<sub>` |
| `font` | `serif`, `monospace` | Inline `font-family` |
| `size` | `small`, `large`, `huge` | Inline `font-size` of `0.75em`, `1.5em`, `2.5em` |
| `color`, `background` | Hex, names, numeric RGB(A) or HSL(A) | Inline `color` or `background-color` |
| `link` | Explicit `http`, `https`, `mailto`, `tel`, `sms` by default | `<a>` (see below) |
| `header` | Levels 1–6 | `<h1>`–`<h6>` |
| `blockquote` | `true` | `<blockquote>` |
| `code-block` | `true` (plain) or a nonempty language string | One `<pre data-language="…">` per run of code lines |
| `list` | `ordered`, `bullet`, `checked`, `unchecked` | `<ol>` or `<ul>`; checklist state in `data-list` on `<li>` |
| `align` | `center`, `right`, `justify` | `text-align` or `ql-align-*` |
| `direction` | `rtl` | `direction: rtl` or `ql-direction-rtl` |
| `indent` | Levels 1–8 | Nested lists; otherwise left padding of `2em` per level or a Quill class |

**Block styles.** `quill_css: true` switches alignment, direction and indentation
from styles to classes. Lists always nest; only class mode keeps alignment and
direction on list items. Inline styles stay the same in both modes.

**Links.** Blocked links, including relative URLs, point to `about:blank` by
default. `link_sanitization: :strict` also blocks `tel` and `sms` and removes
the anchor from blocked links, keeping the content. An empty string creates
no anchor in either mode. See the [security policy](docs/security-policy.md).

**Code blocks.** The first line sets the language. Blank code lines and spacing
are preserved. Inline formatting and inline embeds are omitted.

### Embeds

| Insert | Supported values | HTML |
| --- | --- | --- |
| `image` | Absolute HTTP(S) URL; optional `alt`, `width` and `height` attributes | Inline `<img>` |
| `video` | Absolute HTTP(S) URL | Standalone `<a>` with the URL as text, not an iframe |
| `formula` | Nonempty string | Inline `<span>` with escaped source, not typeset math |
| `mention` and other custom embeds | Application plugin | Skipped unless registered |

Unknown formatting leaves the text intact. For untrusted documents, consider
[restricting remote images](docs/security-policy.md). See
[Quill parity](docs/quill-parity.md) for differences from `getSemanticHTML()`.

## Plugins

To display names from `quill-mention`, register a renderer for the `mention` key:

```elixir
mention = fn
  %{"value" => name}, _attrs when is_binary(name) -> name
  _, _ -> nil
end

delta = [%{"insert" => %{"mention" => %{"value" => "Ada"}}}, %{"insert" => "\n"}]
DeltaHtml.to_html(delta, plugins: [{:embed, "mention", mention}])
# => "<p>Ada</p>"
```

To **replace** a built-in across multiple renders, start from the default registry:

```elixir
bold = fn
  true, node -> {"b", [], [node]}
  _, _ -> nil
end

registry = DeltaHtml.Registry.register(DeltaHtml.Registry.new(), {:inline, "bold", bold})
DeltaHtml.to_html([%{"insert" => "Hi", "attributes" => %{"bold" => true}}], registry: registry)
# => "<p><b>Hi</b></p>"
```

The registry is immutable. `plugins:` overrides it for one call. See
[rendering options](docs/rendering-options.md) for extending a built-in and
grouping adjacent lines.

## Alternatives

- Convert in browser
  - [`quill.getSemanticHTML(0)`](https://quilljs.com/docs/api#getsemantichtml)
  - Con: Need to store Delta and HTML.
  - Con: Need to sanitize HTML on server.
  - Con: Less control over output (separate transform pass on server?), especially for plugins like [quill-mention](https://github.com/quill-mention/quill-mention).
- NIF
  - Rust: [quill-core-rs](https://github.com/mundo-68/quill-core-rs) (untested)
- Markdown instead of Delta/Quill
  - WYSIWYG editor, e.g. [milkdown](https://milkdown.dev/)
  - HTML conversion: [earmark](https://hexdocs.pm/earmark)

## Development

Run `mix setup`, then `mix check`. The tests compare generated documents with Quill 2.0.3
running in Node.js. Rendering in your application only needs Elixir.
For the Elixir-only suite, run `mix deps.get` and `mix test --exclude quill`.

See [Contributing](https://github.com/ftes/delta_html/blob/main/CONTRIBUTING.md) for setup and releases.
