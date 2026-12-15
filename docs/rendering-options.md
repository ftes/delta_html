# Customize the HTML

Pass options as the second argument to `DeltaHtml.to_html/2`. You can combine
options. If you repeat a top-level key, the first value wins. Repeated
keys inside `urls:` raise `ArgumentError`.

## Preserve whitespace

Browsers normally collapse runs of spaces and tabs. To keep them visible,
wrap the entire fragment in a styled `<div>`:

```elixir
DeltaHtml.to_html([%{"insert" => "a   b\n"}], preserve_whitespace: true)
# => "<div style=\"white-space: pre-wrap;\"><p>a   b</p></div>"
```

## Quill CSS

By default, block formatting uses inline styles. To reuse Quill's stylesheet,
load it on the page and put the output inside an element with class `ql-editor`.
DeltaHtml supplies only the inner HTML:

```elixir
ops = [%{"insert" => "Menu\n", "attributes" => %{"align" => "center"}}]

DeltaHtml.to_html(ops)
# => "<p style=\"text-align: center;\">Menu</p>"

DeltaHtml.to_html(ops, quill_css: true)
# => "<p class=\"ql-align-center\">Menu</p>"
```

This switches alignment, direction and indentation to classes. Lists still
nest, and inline fonts, sizes and colors still use styles. See
[Formats and embeds](formats.md) for all supported values.

## Links

Use `urls: false` to omit links, images and videos while keeping linked text.
Use `urls: [link: false]` to disable only inline links. Images are off by
default. See [URL policies](security-policy.md#links) for URI predicates
and per-type rules.

## Plugins

Register a callback under the name your editor writes into the Delta. For
example, display a `quill-mention` label as text:

```elixir
mention = fn
  %{"value" => name}, _attrs when is_binary(name) -> name
  _, _ -> nil
end

ops = [%{"insert" => %{"mention" => %{"value" => "Ada"}}}, %{"insert" => "\n"}]
DeltaHtml.to_html(ops, plugins: [{:embed, "mention", mention}])
# => "<p>Ada</p>"
```

Return text or an element tuple `{tag, attributes, children}`. Strings are
escaped. Follow the [plugin safety guidelines](security-policy.md#plugins)
when using values from a document.

Choose the callback by where the format appears:

- `:embed` receives the embed value and attributes. Inline formats wrap its result.
- `:block_embed` receives the same arguments but interrupts lists and closes
  pending text as a paragraph. For a divider, use
  `{:block_embed, "divider", fn _, _ -> {"hr", [], []} end}`.
- `:inline` wraps the current text or element. `:block` transforms a line element.
- `:attribute` returns a CSS declaration or class according to the requested mode.
- `:group` wraps consecutive lines in one element.

See `DeltaHtml.Plugins` for callback signatures. Returning `nil` skips an
embed or leaves the current inline or block node unchanged.

## Reuse a registry

Start with the built-ins and capture a callback before replacing it to keep
the default behavior for other values:

```elixir
alias DeltaHtml.Registry

base = Registry.new()
default_font = Registry.fetch!(base, :inline, "font")

font = fn
  "brand", node -> {"span", [{"class", "brand"}], [node]}
  value, node -> default_font.(value, node)
end

registry = Registry.register(base, {:inline, "font", font})
ops = [%{"insert" => "Hi\n", "attributes" => %{"font" => "brand"}}]
DeltaHtml.to_html(ops, registry: registry)
# => "<p><span class=\"brand\">Hi</span></p>"
```

The registry is immutable. `plugins:` applies last for one call. The last
registration for a scope and name wins; inline and block embeds share names.
Matching formats run in registration order. A replacement keeps its position.

An image or video callback fetched from `DeltaHtml.Registry.new/0` checks the built-in
URL format but does not inherit per-render `urls:` rules. If a custom plugin
delegates to that callback, enforce your URL policy in the plugin first.
Wrapping the built-in link callback also replaces its multiline repetition
limit. Prefer `urls:` over a plugin for destination filtering.

## Group lines

The group callback receives the first attribute value and all consecutive
lines with that attribute, even if the value changes:

```elixir
notice = fn _, lines -> {"aside", [], lines} end
ops = [%{"insert" => "First\nSecond\n", "attributes" => %{"notice" => true}}]
DeltaHtml.to_html(ops, plugins: [{:group, "notice", notice}])
# => "<aside><p>First</p><p>Second</p></aside>"
```

Code takes precedence over headings, quotes, lists and custom groups, in
that order. The `code-block` group gets the first language (`"plain"` for
`true`) and plain paragraphs of source text. For `list`, the block callback
gets one `<li>` with nested lists attached; the group callback gets the list
kind and the items at that level.
