# Quill parity

DeltaHtml renders a document, not a series of edits. Like Quill's
[`deltaToRenderBlocks`](https://github.com/slab/quill/blob/v2.0.3/packages/quill/src/blots/scroll.ts#L322-L369),
it uses the attributes on each newline to finish the current block.
Lists follow [`convertListHTML`](https://github.com/slab/quill/blob/v2.0.3/packages/quill/src/core/editor.ts#L326-L361):
a jump in depth creates empty parent items, and changing the list kind starts a
new list, even when both kinds use `<ul>`.

## Intentional differences

- Blocks use inline styles by default. `quill_css: true` emits Quill classes and
  keeps alignment and direction on list items, which Quill's `getSemanticHTML()`
  omits. Font and size always use inline styles instead of Quill classes.
- Quill replaces ordinary spaces with non-breaking spaces. DeltaHtml keeps the
  original text. Use `preserve_whitespace: true` to preserve spacing visually.
- Quill may merge adjacent inline tags or nest them in a different order.
  DeltaHtml wraps each formatted insert independently.
- Quill checks the protocol using a browser anchor, so `/help` can pass on an
  HTTPS page. DeltaHtml requires an explicit scheme and a destination even in
  `:quill` mode. See the [security policy](security-policy.md).
- Images and videos require absolute HTTP(S) URLs. DeltaHtml skips unregistered
  embeds and escapes formula source and video URLs. See
  [rendering options](rendering-options.md) for custom renderers.

## How we check this

`mix setup` installs the pinned Quill 2.0.3 reference. `mix test --only quill`
runs it in a persistent Node.js worker with jsdom. The worker calls `setContents`
for each document and returns both `getSemanticHTML()` and `getContents().ops`.
For code lines the harness supplies `innerText` from `textContent` because
jsdom lacks browser layout. Quill uses KaTeX to create formulas, then exports
their source text. A separate editor with a local registry checks overrides
without changing the default editor.

We compare HTML trees for generated documents, accounting for Quill's space
encoding and using class mode for block styles. We also check that rendering
Quill's normalized operations gives the same output. Normalization alone would
miss a rendering bug shared by both inputs.

The list test compares exact HTML for all 1,872 two- and three-item combinations
of four list kinds at depths 0–2. A separate check compares the tags applied by
all 32 combinations of boolean inline formats.

To reproduce a failing property, run `mix test --seed N` with the reported seed.
Keep the smallest failing Delta as a regression case.
