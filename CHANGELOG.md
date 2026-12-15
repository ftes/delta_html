# Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

Development continues in [quill_delta](https://github.com/ftes/quill_delta) starting with 0.9.0.
### Changed
- **Breaking:** Images are opt-in. Use `urls: [image: true]` to enable HTTP(S) images or supply a URI predicate to restrict hosts.
- **Breaking:** `urls:` replaces `link_sanitization:`. For the former strict scheme list, use `urls: [link: &(&1.scheme in ~w(http https mailto))]`. Blocked links keep their content without an anchor. URLs must parse as URIs; web URLs with credentials or invalid ports are rejected.

### Fixed
- Bound HTML expansion from links repeated across multiline inserts. Built-in renderers omit URLs over 8,192 bytes and image dimensions over 99,999.
- Avoid reprocessing unknown attribute names on every line of a multiline insert.

## [0.8.0] — 2026-12-15
### Added
- Build Quill document Deltas on the server and check their structure before storage with `DeltaHtml.Document`.

## [0.7.0] — 2026-12-14
### Added
- Render consecutive code lines in one `pre`, images as `img`, videos as standalone links and formula source as escaped text.
- Register or replace built-ins with `DeltaHtml.Registry`, including list items, grouped blocks and block attributes.
- Try editing Quill documents and comparing renderers in the [Livebook demo](https://github.com/ftes/delta_html/blob/main/notebooks/demo.livemd).

### Changed
- **Breaking:** HTTP(S) images now render by default and may load remote content. Override `image` with a callback returning `nil` to suppress them.
- Registrations with the same scope and name now replace earlier callbacks instead of stacking. Use `DeltaHtml.Registry.fetch!/3` to extend a renderer.
- Documented supported Delta values, CSS modes, link policies and embeds in the README.

## [0.6.0] — 2026-12-14
### Fixed
- Preserve the first value of repeated options, including `link_sanitization`.
- Apply block formatting to the line ending at each newline, even in multiline inserts. Normalize CRLF and CR line breaks.
- Preserve list boundaries when checklists skip indentation levels or return to an earlier level.
- Skip unsupported embeds without leaving empty formatting or link wrappers.
- Ignore out-of-range heading and indentation levels and prevent formatting values from introducing extra CSS declarations.
- Apply the configured link fallback to empty destinations such as `https://`.

### Added
- Ship `usage-rules.md` for applications using `mix usage_rules.sync`.
- Register custom embeds and inline or block formats per render with `plugins:`.
- Added structured HexDocs guides (`docs/`) with grouped ExDoc navigation for getting started, rendering options, security policy, and Quill parity notes.
- Added a concise "30 Seconds" quickstart section to README for first-time users.
- Added explicit documentation of the Quill + Delta storage workflow (store Delta, rehydrate editor, render HTML for web/email output).

### Changed
- **Breaking:** Mentions no longer render automatically. Register `{:embed, "mention", callback}` to render them.
- Require Elixir 1.18 or later. Invalid document shapes and edit operations now raise `ArgumentError`.
- Improved ExDoc configuration with guide grouping and source references for clearer hexdocs.pm output.
- Tightened README opening paragraph so the HexDocs landing page states concrete workflow/value immediately.

## [0.5.0] — 2026-02-28
### Added
- `link_sanitization: :strict` option to allow only `http|https|mailto` and drop malformed/non-whitelisted links.
- Checklist rendering support for `checked`/`unchecked` lists via `data-list` attributes.

### Changed
- Link output now consistently includes `rel="noopener noreferrer"` with `target="_blank"`.
- Link sanitization now allows `tel` and `sms`, and falls back to `about:blank` for malformed/non-whitelisted URLs (empty link values still remove link wrapping).
- Empty paragraphs now render as `<p></p>` instead of `<p><br/></p>`.

### Fixed
- Preserve inline attributes when splitting multi-line text inserts into per-line ops.
- Handle deltas that do not end with a newline without raising.
- Ignore unsupported embeds instead of crashing during HTML conversion.
- Emit valid nested list HTML by nesting child lists under parent list items.
- Apply line-level attributes (align/indent/direction) consistently across block elements.

## [0.4.0] — 2025-03-18
### Fixed
- Deeply nested lists

### Added
- Support JSON as input
- Preserve whitespace with optional wrapper

### Changed
- Rename to `DeltaHtml.to_html`


## [0.3.0] — 2025-03-17
### Added
- Text alignment and indent

## [0.2.0] — 2025-03-17
### Added
- Sanitize links

## [0.1.0] — 2025-03-16
### Added
- Initial release
