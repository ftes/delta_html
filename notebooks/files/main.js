export async function init(ctx, initial) {
  const cdn = "https://cdn.jsdelivr.net/npm/quill@2.0.3";
  await Promise.all([ctx.importCSS(`${cdn}/dist/quill.snow.css`), ctx.importJS(`${cdn}/dist/quill.js`)]);
  ctx.root.innerHTML = `
    <style>
      .demo { color: #163438; font: 15px/1.5 system-ui; }
      .demo header, .demo label { display: flex; align-items: center; gap: .6rem; flex-wrap: wrap; }
      .demo header { justify-content: space-between; padding: 12px; background: #e7f4ef; border-radius: 8px; }
      .demo select { padding: .3rem; font: inherit; border: 1px solid #9dbbb5; border-radius: 4px; background: white; }
      .panes { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 300px), 1fr)); gap: 16px; }
      .panes section { min-width: 0; }
      .demo h3 { margin: 14px 0 6px; font-size: 13px; letter-spacing: .06em; text-transform: uppercase; }
      .demo .ql-editor { min-height: 165px; font-size: 16px; }
      .demo .ql-container { height: auto; }
      .result { min-height: 190px; padding: 8px 18px; border-left: 3px solid #1b8271; background: #f5faf8; overflow: auto; }
      .result mark { background: #ffe580; }
      .source { margin: 0; padding: 14px; font: 13px/1.6 monospace; color: #d3f7e8; background: #143036;
                border-radius: 6px; max-height: 250px; white-space: pre-wrap; overflow-wrap: anywhere; overflow: auto; }
    </style>
    <div class="demo">
      <header>
        <label>Example <select><option>Invitation</option><option>Packing list</option><option>Code</option></select></label>
        <label><input type="checkbox"> Highlight bold</label>
      </header>
      <div class="panes">
        <section><h3>Quill editor</h3><div class="editor"></div></section>
        <section><h3>Elixir preview</h3><div class="result"></div></section>
        <section><h3>Delta JSON</h3><pre class="source delta"></pre></section>
        <section><h3>HTML source</h3><pre class="source html"></pre></section>
      </div>
    </div>`;
  const find = (selector) => ctx.root.querySelector(selector);
  const examples = [
    initial,
    ["Breakfast", "Coffee", "Bread", "Water"].flatMap((insert, index) => [
      { insert }, { insert: "\n", attributes: { list: "bullet", indent: index === 1 || index === 2 ? 1 : 0 } }
    ]),
    [{ insert: "if tide < 2 do\n  :wait\nend\n", attributes: { "code-block": "elixir" } }]
  ];
  const quill = new window.Quill(find(".editor"), {
    theme: "snow",
    modules: { toolbar: [
      [{ header: [1, 2, false] }], ["bold", "italic", "code-block"],
      [{ list: "ordered" }, { list: "bullet" }, { indent: "-1" }, { indent: "+1" }], ["clean"]
    ] }
  });
  const render = () => {
    const { ops } = quill.getContents();
    find(".delta").textContent = JSON.stringify({ ops }, null, 2);
    ctx.pushEvent("render", { ops, highlight: find("input[type=checkbox]").checked });
  };
  ctx.handleEvent("html", (html) => {
    find(".result").innerHTML = html;
    find(".html").textContent = html;
  });
  find("select").onchange = (event) => quill.setContents(examples[event.target.selectedIndex]);
  find("input[type=checkbox]").onchange = render;
  quill.on("text-change", render);
  quill.setContents(initial);
}
