# Security policy

DeltaHtml renders supported Delta operations, not arbitrary HTML. Text, mention
labels and attribute values are escaped by `LazyHTML.Tree.to_html/1`. Tags and
attribute names come from the renderer or your plugins.

## Formatting and embeds

- Heading levels are limited to 1–6, indentation to 1–8 and alignment to
  `center`, `right` or `justify`. Unsupported values are ignored.
- Color and background accept a single token of up to 64 bytes: a hex color,
  an alphabetic name or a numeric RGB(A) or HSL(A) function. The browser
  interprets the color; extra declarations and URLs are excluded.
- Code and formula source is escaped as text. Language names are attribute values.
- Images and videos require an HTTP or HTTPS URI with a host. Relative and
  `data:` URLs are skipped. Image attributes are limited to string `alt` and
  positive integer `width` and `height` (numbers or digit strings).
- Other embeds, including mentions, are skipped unless registered.

### Remote images

Displaying an image can cause the viewer to contact its host. To suppress images
in email or untrusted content, override the image renderer:

```elixir
DeltaHtml.to_html(delta, plugins: [{:embed, "image", fn _, _ -> nil end}])
```

To allow only certain hosts, check the URL in your callback, then delegate to
`DeltaHtml.Registry.fetch!(registry, :embed, "image")` for accepted images.

## Custom plugins

Plugins are trusted application code. Treat their Delta arguments as untrusted
and handle unexpected values. Use fixed tag and attribute names, validate URLs
and styles yourself, and avoid raw-text elements such as `script` and `style`.
The built-in link policy does not inspect elements returned by plugins.
Replacing a built-in also replaces its validation.

## Links

Both policies check the prefix of the supplied string, case-insensitively.
HTTP and HTTPS require `://` followed by the start of an authority; `mailto:`,
`tel:` and `sms:` require a nonempty destination. This is a scheme policy,
not full validation of hosts, addresses or telephone numbers.

- `:quill` (default) accepts all five schemes. Other links fall back to `about:blank`.
- `:strict` accepts only HTTP, HTTPS and mailto. Other links keep their contents
  without an anchor.

Relative URLs are not resolved against a base URL. An empty string omits the
anchor in either mode. The inline `link` format uses `target="_blank"` with
`rel="noopener noreferrer"`. A video is a standalone link with no target;
its URL follows the media rules above.

Property tests parse the rendered HTML and check the link destination, attributes
and text under both policies, including quoted, Unicode and encoded inputs.
