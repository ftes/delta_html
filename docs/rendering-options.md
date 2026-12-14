# Rendering Options

`DeltaHtml.to_html/2` supports a small set of options that control output behavior.
If an option appears more than once, the first value wins.

## `preserve_whitespace`

When enabled, output is wrapped in:

```html
<div style="white-space: pre-wrap;">...</div>
```

Use this when preserving multiple spaces and tabs is important in rendered text.

## `quill_css`

- `false` (default): style-based block rendering (`text-align`, `direction`, `padding-left`).
- `true`: class-based block rendering (`ql-align-*`, `ql-direction-rtl`, `ql-indent-*`).

Quill's stylesheet scopes these classes to `.ql-editor`. Provide that wrapper
or your own CSS. Neither mode changes inline font, size or color styles.

Headers accept levels 1–6. Indents accept levels 1–8. Both also accept single-digit
strings. Other levels are ignored. Lists use nesting for indentation in both modes.
List-item alignment and direction are emitted only in class mode.

## `link_sanitization`

### `:quill` (default)

- Allowed schemes: `http`, `https`, `mailto`, `tel`, `sms`
- Unsupported schemes and missing destinations become `href="about:blank"`

### `:strict`

- Allowed schemes: `http`, `https`, `mailto`
- Unsupported schemes and missing destinations lose the `<a>` tag; the text remains

An empty link string never creates a link. See the [security policy](security-policy.md)
for what is checked.

## `plugins`

Match the names your Quill editor stores in the Delta. Register Elixir callbacks
for one render, for example:

```elixir
plugins = [
  {:inline, "highlight", fn
    true, node -> {"mark", [], [node]}
    _, _ -> nil
  end},
  {:block_embed, "divider", fn _, _ -> {"hr", [], []} end}
]

DeltaHtml.to_html([
  %{"insert" => "Important", "attributes" => %{"highlight" => true}},
  %{"insert" => %{"divider" => true}}
], plugins: plugins)
# => "<p><mark>Important</mark></p><hr/>"
```

Embed inserts must have exactly one key. Unregistered, empty and multi-key
embed maps are skipped. Both embed callbacks receive the value and attributes:

- `:embed` returns text or an element. Inline formats apply to the result.
- `:block_embed` returns a standalone element. It closes pending text as a
  paragraph and interrupts lists. A following newline starts a separate line.

Use `:inline` for attributes on content, `:block` for line elements and
`:attribute` for block classes or CSS declarations. Matching format callbacks
run in registration order. A replacement keeps the original position, so
overriding `bold` does not move it outside `italic`. Returning `nil` skips an
embed or leaves the current inline or block node alone.
See `DeltaHtml.Plugins` for signatures and the [security policy](security-policy.md)
for handling untrusted values.

## `registry`

Make a registry once and pass it to multiple renders. `DeltaHtml.Registry.new/0`
starts with all built-ins. Register a callback or list with
`DeltaHtml.Registry.register/2`. The last registration for a scope and name wins;
inline and block embeds share a namespace. `plugins:` applies last, just for
the current render. There is no process or application state.

To extend a built-in, capture it **before** replacing it. This example adds
one font and keeps the existing behavior for every other value:

```elixir
alias DeltaHtml.Registry

base = Registry.new()
default_font = Registry.fetch!(base, :inline, "font")
font = fn
  "brand", node -> {"span", [{"class", "brand"}], [node]}
  value, node -> default_font.(value, node)
end

registry = Registry.register(base, {:inline, "font", font})
DeltaHtml.to_html([%{"insert" => "Hi", "attributes" => %{"font" => "brand"}}], registry: registry)
# => "<p><span class=\"brand\">Hi</span></p>"
```

### Lines and groups

`{:block, "header", callback}` gets the level and a paragraph with the line's
attributes and content. `blockquote` and `paragraph` get `true` and a paragraph.
For lists, `{:block, "list", callback}` gets the list kind and an `<li>` with
nested lists attached. `{:group, "list", callback}` gets the kind and all items
at that level. The core handles nesting and splits lists when the kind changes.

Use `:group` for consecutive lines sharing an attribute. The callback receives
the first value and the lines, and returns one element:

```elixir
notice = fn _, lines -> {"aside", [], lines} end
ops = [%{"insert" => "First\nSecond\n", "attributes" => %{"notice" => true}}]
DeltaHtml.to_html(ops, plugins: [{:group, "notice", notice}])
# => "<aside><p>First</p><p>Second</p></aside>"
```

`{:group, "code-block", callback}` gets the first language (`"plain"` for
`true`) and plain paragraphs containing only source text. Adjacent code lines
stay together even if the language changes. A regular newline ends the group.
Code takes precedence over headings, quotes, lists and custom groups, in that order.

## Option Interactions

- `quill_css` only affects block-level formatting output.
- `link_sanitization` only affects link attribute behavior.
- Both options can be used together safely.
