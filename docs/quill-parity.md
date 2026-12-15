# Differences from Quill

DeltaHtml renders the document returned by `quill.getContents()`. If you're
switching from [`quill.getSemanticHTML()`](https://quilljs.com/docs/api#getsemantichtml),
expect differences in the markup even when the result looks the same.

## Layout and styling

- Quill replaces ordinary spaces with non-breaking spaces. DeltaHtml keeps
  the original text. Use `preserve_whitespace: true` to show repeated spaces.
- Quill may merge adjacent inline tags or nest them in a different order.
  DeltaHtml wraps each formatted insert independently.
- Block styles default to inline CSS. [Quill CSS mode](rendering-options.md#quill-css)
  also keeps alignment and direction on list items, which `getSemanticHTML()`
  omits. Font and size always use inline styles.

## Links and embeds

Quill checks links using a browser anchor, so `/help` can pass on an HTTPS
page. DeltaHtml requires an explicit scheme and destination even with the
default [link policy](security-policy.md#links). Blocked links lose their
anchor instead of pointing to `about:blank`.

Images are disabled by default. Images and videos require absolute HTTP(S) URLs. Videos become links and
formulas show their source. For custom embeds, register a matching
[Elixir plugin](rendering-options.md#plugins) or the embed will be skipped.

## Compatibility testing

The test suite loads generated documents into Quill 2.0.3, compares HTML
trees with `getSemanticHTML()` and checks that rendering the normalized
`getContents().ops` gives the same result. It also checks list nesting,
changes of list kind and combinations of inline formats.

To run the comparison locally, see
[Contributing](https://github.com/ftes/delta_html/blob/main/CONTRIBUTING.md).
