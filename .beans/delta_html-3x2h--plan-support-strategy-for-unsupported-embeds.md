---
# delta_html-3x2h
title: Plan support strategy for unsupported embeds
status: completed
type: task
priority: normal
created_at: 2026-02-28T07:40:50Z
updated_at: 2026-12-14T13:21:24Z
---

Decide roadmap for unsupported embeds (image, video, formula): implement support or explicitly document non-support guarantees.

## Todo
- [x] Reassess current embed handling and security constraints
- [x] Compare implementation effort/risk for image/video/formula support
- [x] Propose recommendation (implement vs explicitly out-of-scope)
- [x] Update docs with final stance and guarantees

User follow-up: allow application plugins like Quill.
- [x] Register consumer renderers per call for embeds and formats
- [x] Move quill-mention into a replaceable default plugin
- [x] Verify custom plugin behavior, escaping and compatibility

Media URLs need application-specific trust rules and formulas require a math renderer. Keep these out of the default set and allow explicit consumer plugins.

## Summary of Changes

Added per-call embed and format callbacks and a replaceable default mention plugin. Verified escaping, registration isolation and custom Quill blot parity with mix precommit.
