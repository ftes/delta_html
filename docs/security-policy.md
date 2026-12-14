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
- Mentions render as plain text using a string `denotationChar` and a nonempty
  string or integer `id`. Malformed mentions and other embeds (including images,
  videos and formulas) are skipped before formatting.

## Custom plugins

Plugins are trusted application code. Treat their Delta arguments as untrusted
and handle unexpected values. Use fixed tag and attribute names, validate URLs
and styles yourself, and avoid raw-text elements such as `script` and `style`.
The built-in link policy does not inspect elements returned by plugins.
Image, video and formula handling is opt-in through plugins.

## Links

Both policies check the prefix of the supplied string, case-insensitively.
HTTP and HTTPS require `://` followed by the start of an authority; `mailto:`,
`tel:` and `sms:` require a nonempty destination. This is a scheme policy,
not full validation of hosts, addresses or telephone numbers.

- `:quill` (default) accepts all five schemes. Other links fall back to `about:blank`.
- `:strict` accepts only HTTP, HTTPS and mailto. Other links keep their contents
  without an anchor.

Relative URLs are not resolved against a base URL. An empty string omits the
anchor in either mode. All emitted links use `target="_blank"` with
`rel="noopener noreferrer"`.

Property tests parse the rendered HTML and check the link destination, attributes
and text under both policies, including quoted, Unicode and encoded inputs.
