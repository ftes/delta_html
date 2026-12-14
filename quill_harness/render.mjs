import { JSDOM } from 'jsdom';

const { window } = new JSDOM('<!doctype html><div id="editor"></div>', { pretendToBeVisual: true });

// Node exposes navigator as a read-only global in recent versions.
for (const name of ['window', 'document', 'navigator', 'Node', 'Text', 'Element',
                    'HTMLElement', 'MutationObserver', 'DOMParser']) {
  Object.defineProperty(globalThis, name, { value: window[name], configurable: true });
}
globalThis.getComputedStyle = window.getComputedStyle.bind(window);
globalThis.getSelection = window.getSelection.bind(window);
document.execCommand = () => false;
// Quill reads innerText from each plain code line. jsdom has no layout engine.
if (!('innerText' in HTMLElement.prototype)) {
  Object.defineProperty(HTMLElement.prototype, 'innerText', {
    get() { return this.textContent; },
    set(text) { this.textContent = text; },
  });
}
window.katex = (await import('katex')).default;

// Quill accesses the DOM at import time. Reuse one editor per Node worker.
const { default: Quill } = await import('quill');

// Counterparts of the custom renderers in the plugin parity test.
class Highlight extends Quill.import('blots/inline') {
  static blotName = 'highlight';
  static tagName = 'MARK';
}
class Aside extends Quill.import('blots/block') {
  static blotName = 'aside';
  static tagName = 'ASIDE';
}
class Divider extends Quill.import('blots/block/embed') {
  static blotName = 'divider';
  static tagName = 'HR';
}
Quill.register(Highlight);
Quill.register(Aside);
Quill.register(Divider);

const editor = new Quill('#editor');

// A format allowlist creates an editor-local Parchment registry.
const custom = new Quill(document.createElement('div'), { formats: ['bold', 'header'] });
class Bold extends Quill.import('formats/bold') {
  static tagName = 'B';
}
class Header extends Quill.import('formats/header') {
  static tagName = ['H3', 'H4'];
}
custom.scroll.registry.register(Bold, Header);

export function render(ops, overrides = false) {
  const target = overrides ? custom : editor;
  target.setContents(ops);
  return { html: target.getSemanticHTML(), ops: target.getContents().ops };
}
