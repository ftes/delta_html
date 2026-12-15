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
integer `width` and `height` (numbers or digit strings). Videos render as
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
