# Build and validate documents

Use `DeltaHtml.Document` (since 0.8.0) to prepare content for Quill or
check incoming documents before saving. To [generate HTML](getting-started.md)
from a stored Delta, pass it directly to `DeltaHtml.to_html/2`.

## Build a document

```elixir
import DeltaHtml.Document

delta = document([
  line("Menu", header: 2),
  line(["Tea", text(" (hot)", italic: true)], list: "bullet"),
  line("Coffee", list: "bullet")
])

DeltaHtml.to_html(delta)
# => "<h2>Menu</h2><ul><li>Tea<em> (hot)</em></li><li>Coffee</li></ul>"
```

`text/2`, `embed/3` and `newline/1` each return one insert operation.
Attributes are optional keyword lists or maps with atom or string keys.
Embed names can also be atoms or strings.

```elixir
line("Menu", header: 2)
# => [%{"insert" => "Menu"}, %{"insert" => "\n", "attributes" => %{"header" => 2}}]

document([embed(:image, "https://example.org/menu.png", alt: "Menu"), newline()])
```

`line/2` returns a flat list ending in a newline with the line attributes.
`document/2` flattens nested fragments into `%{"ops" => [...]}` and adds a
final newline if needed. You can pass the result to Quill as JSON with
`JSON.encode!/1`.

## Validate before saving

Pass a **decoded** document map or operation list to `validate/2`. Decode JSON
separately so you can distinguish a JSON error from a document error.

```elixir
validate(delta)
# => :ok

validate(%{"ops" => "text"})
# => {:error, :invalid_document}

validate([text("Tea"), %{"delete" => 1}])
# => {:error, {1, :invalid_operation}}

validate([text("Tea")])
# => {:error, :missing_newline}
```

An insert must contain nonempty text or a single-key embed. Embed and
attribute maps need string keys. Validation reports the first invalid
operation by zero-based index and requires a complete ending. It doesn't check
[format support](formats.md), URLs, plugin-specific values or
[resource limits](security-policy.md#limit-document-size-before-rendering).

## End with a block embed

A final `video` stands alone and needs no newline. For custom block embeds,
tell both functions which additional names follow that rule:

```elixir
delta = document([embed(:divider, true)], block_embeds: [:divider])
validate(delta, block_embeds: ["divider"])
# => :ok
```

Register a [block embed renderer](rendering-options.md#plugins) separately
to display the divider in HTML.
