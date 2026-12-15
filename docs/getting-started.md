# Render a Quill document

## Save the full document

When the user saves, send the result of
[`quill.getContents()`](https://quilljs.com/docs/api#getcontents) to your server:

```javascript
const body = JSON.stringify(quill.getContents());
```

Store that JSON or its decoded map. To resume editing, pass the decoded
document to `quill.setContents(document)`. The Delta from a `text-change`
event describes only an edit. Even an insert-only edit can omit existing text.

## Generate HTML

After [installation](../README.md#installation), try a heading and a paragraph:

```elixir
json = ~S"""
{"ops":[
  {"insert":"Menu"},
  {"insert":"\n","attributes":{"header":2}},
  {"insert":"Tea & coffee\n"}
]}
"""

DeltaHtml.to_html(json)
# => "<h2>Menu</h2><p>Tea &amp; coffee</p>"
```

Already decoded the JSON? Pass the string-keyed map or its `"ops"` list
directly. `DeltaHtml.to_html/2` also accepts a JSON array of operations.

Inline attributes such as `bold` apply to content. A block attribute such as
`header` belongs to the newline **ending** the line. A single insert containing
`"Menu\n"` with `header: 2` also works. Each extra newline makes another block.
An empty list renders `""`; a lone newline renders `"<p></p>"`.

## Display the result in Phoenix

HEEx escapes strings by default. To display the generated tags, mark the
renderer’s output as HTML in the body of your template:

```heex
<article>{Phoenix.HTML.raw(DeltaHtml.to_html(@post.body))}</article>
```

Only pass rendered HTML to `raw/1`. For user submissions, review the
[link and image policies](security-policy.md), especially if you add plugins.

## Handle unexpected input

Invalid JSON raises `JSON.DecodeError`. A bad document shape, `retain`,
`delete` or a numeric insert raises `ArgumentError`. Rendering tolerates some
incomplete input: trailing text without a newline becomes a paragraph, unknown
formats leave the text intact and unregistered embeds disappear.

To reject malformed documents before saving, see
[Build and validate documents](documents.md) (unreleased). If content is
missing from the HTML, check [Formats and embeds](formats.md) or
[register a renderer](rendering-options.md#plugins).
