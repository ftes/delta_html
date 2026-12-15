# Render untrusted content

DeltaHtml escapes text and attribute values when serializing HTML. The
built-in renderers choose the tags and attribute names. When displaying
user submissions, decide which links and remote images to allow:

```elixir
DeltaHtml.to_html(delta, urls: false)
```

Use the result as an HTML fragment in the body of a page. These checks
apply only to the generated HTML. They do not change the stored Delta
or control what the browser editor and other renderers load.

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

`urls:` controls the built-in renderers. The defaults are:

| Type | Supported schemes | Default |
| --- | --- | --- |
| `link` | `http`, `https`, `mailto`, `tel`, `sms` | Enabled |
| `video` | `http`, `https` | Enabled as a link |
| `image` | `http`, `https` | Disabled |

The renderer checks `URI.new/1` and the scheme before applying your rule.
HTTP(S) requires a host, a port in 1–65,535 and no user information.
Other supported schemes require a nonempty path without an authority.
Encode spaces and other characters that aren't valid in a URI. A valid URI
doesn't establish the identity or trustworthiness of a site.

Rejected links keep their formatted content. Rejected embeds disappear.
Inline links open with `target="_blank"` and `rel="noopener noreferrer"`.

Prefer a predicate on the parsed URI. The HTTP(S) host retains its original
case; `mailto`, `tel` and `sms` have a `nil` host. Return `true` to allow a destination:

```elixir
DeltaHtml.to_html(delta, urls: [
  image: &(&1.scheme == "https" and &1.host == "cdn.example.org" and &1.port == 443),
  link: &(&1.scheme in ~w(http https mailto)),
  video: false
])
```

Omitted types keep their defaults. A single global rule replaces **all**
defaults, including the image rule. `true` allows every supported destination;
`false` disables all three types. A regex matches the original URL string:

```elixir
DeltaHtml.to_html(delta, urls: &(&1.scheme == "https"))
DeltaHtml.to_html(delta, urls: [image: ~r{\Ahttps://cdn\.example\.org/}])
```

## Remote images

Opening a page or email with an image can contact the image host. DeltaHtml
doesn't fetch URLs. If a PDF generator or preview service does, restrict its
network access and check redirects there too.

Images and videos require an HTTP(S) URI with a host. Relative and `data:`
URLs are skipped. Image attributes are limited to string `alt` and positive
integer `width` and `height` up to 99,999 (numbers or digit strings). Videos render as
standalone links without a target.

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
