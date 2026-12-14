import { JSDOM } from 'jsdom';

const { window } = new JSDOM('<div id="editor"></div>', { pretendToBeVisual: true });

// Node exposes navigator as a read-only global in recent versions.
for (const name of ['window', 'document', 'navigator', 'Node', 'Text', 'Element',
                    'HTMLElement', 'MutationObserver', 'DOMParser']) {
  Object.defineProperty(globalThis, name, { value: window[name], configurable: true });
}
globalThis.getComputedStyle = window.getComputedStyle.bind(window);
globalThis.getSelection = window.getSelection.bind(window);
document.execCommand = () => false;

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

export function render(ops) {
  editor.setContents(ops);
  return { html: editor.getSemanticHTML(), ops: editor.getContents().ops };
}
