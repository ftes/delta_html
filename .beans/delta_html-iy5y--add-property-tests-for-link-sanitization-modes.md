---
# delta_html-iy5y
title: Add property tests for link sanitization modes
status: completed
type: task
priority: normal
created_at: 2026-02-28T07:40:50Z
updated_at: 2026-12-14T12:14:17Z
---

Add property/fuzz coverage for link sanitization in both :quill and :strict modes.

## Todo
- [x] Identify URL input classes to fuzz (schemes, malformed, encoded, quotes, unicode)
- [x] Add property tests for :quill behavior invariants
- [x] Add property tests for :strict behavior invariants
- [x] Document testing strategy and invariants in tests/docs

## Summary of Changes

Covered both link policies with generated input and parsed HTML assertions for text, anchors and attributes. Documented scheme checks and verified them with mix precommit.
