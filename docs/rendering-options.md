# Rendering Options

`DeltaHtml.to_html/2` supports a small set of options that control output behavior.

## `preserve_whitespace`

When enabled, output is wrapped in:

```html
<div style="white-space: pre-wrap;">...</div>
```

Use this when preserving multiple spaces and tabs is important in rendered text.

## `quill_css`

- `false` (default): style-based block rendering (`text-align`, `direction`, `padding-left`).
- `true`: class-based block rendering (`ql-align-*`, `ql-direction-rtl`, `ql-indent-*`).

This mode is useful when your frontend already includes Quill styles.
Headers accept levels 1–6. Indents accept levels 1–8. Both also accept single-digit
strings. Other levels are ignored. Lists use nesting for indentation in both modes.
List-item alignment and direction are emitted only in class mode.

## `link_sanitization`

### `:quill` (default)

- Allowed schemes: `http`, `https`, `mailto`, `tel`, `sms`
- Unsupported schemes and missing destinations become `href="about:blank"`

### `:strict`

- Allowed schemes: `http`, `https`, `mailto`
- Unsupported schemes and missing destinations lose the `<a>` tag; the text remains

An empty link string never creates a link. See the [security policy](security-policy.md)
for what is checked.

## Option Interactions

- `quill_css` only affects block-level formatting output.
- `link_sanitization` only affects link attribute behavior.
- Both options can be used together safely.
