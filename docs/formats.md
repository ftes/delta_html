# Formats and embeds

These are the built-in renderers for `DeltaHtml.to_html/2`. Unknown attributes
leave the content intact. To add or replace a renderer, see
[Customize the HTML](rendering-options.md).

## Inline formats

Put these attributes on the text or inline embed.

| Attribute | Value | HTML |
| --- | --- | --- |
| `bold`, `italic`, `underline`, `strike`, `code` | `true` | `<strong>`, `<em>`, `<u>`, `<s>`, `<code>` |
| `script` | `super`, `sub` | `<sup>`, `<sub>` |
| `font` | `serif`, `monospace` | Inline `font-family` |
| `size` | `small`, `large`, `huge` | `font-size` of `0.75em`, `1.5em`, `2.5em` |
| `color`, `background` | Hex, names, numeric RGB(A) or HSL(A) | Inline `color` or `background-color` |
| `link` | Explicit HTTP, HTTPS, mailto, tel or SMS by default | `<a>` subject to the [link policy](security-policy.md#links) |

## Block formats

Put these attributes on the newline that ends the line. An ordinary line
becomes a paragraph. Heading and indent levels accept integers or single-digit strings.

| Attribute | Value | HTML |
| --- | --- | --- |
| `header` | 1–6 | `<h1>`–`<h6>` |
| `blockquote` | `true` | `<blockquote>` |
| `code-block` | `true` for plain text or a nonempty language string | `<pre data-language="…">` |
| `list` | `ordered`, `bullet`, `checked`, `unchecked` | `<ol>` or `<ul>`; checklist state in `data-list` on `<li>` |
| `align` | `center`, `right`, `justify` | `text-align` or `ql-align-*` |
| `direction` | `rtl` | `direction: rtl` or `ql-direction-rtl` |
| `indent` | 1–8 | Nested lists; otherwise `padding-left` of `2em` per level or `ql-indent-*` |

Consecutive code lines share one `<pre>` and use the first line's language.
Spaces and blank lines survive; inline formatting and inline embeds do not.
A regular newline ends the code block.

Changing the list kind starts a new list, even between `checked` and `unchecked`.
Skipping an indent level creates an empty parent item. List items keep alignment
and direction only with [Quill CSS](rendering-options.md#quill-css).

## Embeds

An embed has one key, as in `%{"insert" => %{"formula" => "x^2"}}`.
Empty, multi-key and unregistered embed maps are skipped.

| Key | Value | HTML |
| --- | --- | --- |
| `image` | Absolute HTTP(S) URL; optional `alt`, `width` and `height` attributes | Inline `<img>` when enabled with `urls: [image: true]` |
| `video` | Absolute HTTP(S) URL | Standalone `<a>` showing the URL |
| `formula` | Nonempty string | Inline `<span>` showing escaped source |

See [URL length and repetition limits](security-policy.md#limit-document-size-before-rendering).
Images can load [remote content](security-policy.md#remote-images).
A video ends the current block. A newline immediately after it adds an empty paragraph.
