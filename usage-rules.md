# DeltaHtml

- Pass a document from `quill.getContents()` to `DeltaHtml.to_html/2` as JSON,
  a string-keyed map with `"ops"`, or a list of insert operations. Apply edits
  (`retain` and `delete`) to the document before rendering.
- Build documents with `DeltaHtml.Document.document/2`, `line/2`, `text/2` and
  `embed/3`. Use `DeltaHtml.Document.validate/2` on decoded data before storage
  to check structure. Format values and embed payloads are application-defined.
  Pass `block_embeds: [:divider]` to `document/2` and `validate/2`
  if a custom block embed can end the document.
- Put block formatting on the terminating newline. Use `quill_css: true` when
  the page loads Quill styles and `preserve_whitespace: true` to keep spacing.
- Use `link_sanitization: :strict` to omit links outside HTTP, HTTPS and mailto.
  The default also permits tel and SMS and substitutes `about:blank` for blocked links.
- Images, videos and formula source render by default. Register other embeds, including mentions, per call with
  `plugins: [{:embed, "mention", &MyApp.render_mention/2}]`. The callback receives
  the embed value and attributes. Return text, a `LazyHTML.Tree` element or `nil`
  to skip the insert. Use fixed tag and attribute names and validate URLs yourself.
  See `DeltaHtml.Plugins` for block embeds and custom formats.
- Use `DeltaHtml.Registry.register/2` on `DeltaHtml.Registry.new/0` to replace
  built-ins, then pass `registry:` to `to_html/2`. Capture a previous callback
  with `DeltaHtml.Registry.fetch!/3` to delegate. Code blocks use `:group`.
- Rendering does not require Node.js. The Quill harness is only for DeltaHtml's own tests.
