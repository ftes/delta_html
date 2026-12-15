# Render untrusted content

DeltaHtml escapes text and attribute values when serializing HTML. The
built-in renderers choose the tags and attribute names. When displaying
user submissions, decide which links and remote images to allow:

```elixir
DeltaHtml.to_html(delta,
  link_sanitization: :strict,
  plugins: [{:embed, "image", fn _, _ -> nil end}]
)
```

## Limit document size before rendering

Enforce a byte limit on the **uncompressed request body before JSON decoding**,
including imports and uploads. Apply the same limit when saving generated
documents. Choose it based on the largest documents your application needs
and how many renders can run at once. `DeltaHtml.Document.validate/2` checks
structure, not resource use.

Also limit operation and line counts before rendering untrusted documents.
Even one short insert with many line breaks can generate many elements.
Rendering builds the HTML tree and returns a single string, so both occupy
memory during serialization.

The built-ins skip image and video URLs over 8,192 bytes and remove inline
links over that size, keeping their content. A multiline text insert produces
one copy of its link URL per nonempty line. If those copies would total more
than 8,192 bytes plus 32 times the insert's text size in bytes, all lines in
that insert keep their content without the link. This budget counts raw URL
bytes, **not output bytes**. HTML escaping can expand a byte to six bytes,
and tags and formatting add more. There is no hard output size limit.

## Links

`link_sanitization` controls the inline `link` format:

| Policy | Allowed schemes | Blocked destination |
| --- | --- | --- |
| `:quill` (default) | `http`, `https`, `mailto`, `tel`, `sms` | Link to `about:blank` |
| `:strict` | `http`, `https`, `mailto` | Keep content without the anchor |

Both policies block relative URLs and omit the anchor for an empty string.
Links open with `target="_blank"` and `rel="noopener noreferrer"`.

The check is case-insensitive and covers the prefix only. HTTP(S) requires
`://` and the start of an authority. Other schemes require a nonempty
destination. Hosts, addresses and phone numbers aren't verified.

## Remote images

Opening a page or email with an image can contact the image host. The example
above suppresses all images. To allow specific hosts, check the URL in an
image plugin and delegate accepted values to the
[built-in renderer](rendering-options.md#reuse-a-registry).

Images and videos require an HTTP(S) URI with a host. Relative and `data:`
URLs are skipped. Image attributes are limited to string `alt` and positive
integer `width` and `height` up to 99,999 (numbers or digit strings). Videos render as
standalone links without a target. Neither embed uses `link_sanitization`.

## Styles and source text

The renderer accepts only [supported formatting values](formats.md). Colors
are limited to 64 bytes: a hex color, alphabetic name or numeric RGB(A) or
HSL(A) function. The browser interprets the color. Additional declarations
and URLs are excluded. Code and formula source render as escaped text.

## Plugins

Plugins are trusted application code. Replacing a built-in also replaces
its checks. Use fixed tag and attribute names, handle unexpected inputs,
and validate URLs and CSS yourself. Avoid raw-text elements such as `script`
and `style`. The link policy doesn't inspect elements returned by plugins.
