defmodule DeltaHtmlTest do
  use ExUnit.Case, async: true

  import DeltaHtml
  import DeltaHtml.Document

  doctest DeltaHtml

  test "empty input" do
    assert to_html([%{"insert" => "\n"}]) == "<p></p>"
  end

  test "single word" do
    assert to_html([%{"insert" => "word\n"}]) == "<p>word</p>"
  end

  test "single word without trailing newline" do
    assert to_html([%{"insert" => "word"}]) == "<p>word</p>"
  end

  test "multiline formatted text in a single op preserves formatting" do
    assert to_html([
             %{"attributes" => %{"bold" => true}, "insert" => "a\nb"},
             %{"insert" => "\n"}
           ]) ==
             "<p><strong>a</strong></p><p><strong>b</strong></p>"
  end

  test "unsupported embed is ignored instead of raising" do
    assert to_html([
             %{"insert" => %{"unknown" => "https://example.com/a.png"}},
             %{"insert" => "\n"}
           ]) ==
             "<p></p>"
  end

  test "unsupported embed in a text line is skipped" do
    assert to_html([
             %{"insert" => "A"},
             %{"insert" => %{"unknown" => "https://example.com/video"}},
             %{"insert" => "B\n"}
           ]) ==
             "<p>AB</p>"
  end

  test "preserve whitespace" do
    assert to_html([%{"insert" => "This    has    multiple\tspaces\n"}], preserve_whitespace: true) ==
             "<div style=\"white-space: pre-wrap;\"><p>This    has    multiple\tspaces</p></div>"
  end

  test "heading" do
    assert to_html(line("Heading", header: 1)) == "<h1>Heading</h1>"
  end

  test "bold" do
    assert to_html(line(text("bold", bold: true))) == "<p><strong>bold</strong></p>"
  end

  test "italic" do
    assert to_html(line(text("italic", italic: true))) == "<p><em>italic</em></p>"
  end

  test "underline" do
    assert to_html(line(text("underline", underline: true))) == "<p><u>underline</u></p>"
  end

  test "underlined header" do
    assert to_html(line(text("Header", underline: true), header: 1)) ==
             "<h1><u>Header</u></h1>"
  end

  test "multiple inline formattings" do
    assert to_html(line(text("multiple", underline: true, italic: true, bold: true))) ==
             "<p><u><em><strong>multiple</strong></em></u></p>"
  end

  test "consecutive inline formattings" do
    assert to_html(line(["a", text("b", bold: true), "c"])) ==
             "<p>a<strong>b</strong>c</p>"
  end

  test "links preserve encoded brackets and escape ampersands" do
    url = "https://example.com?val=%3Ctest%3E&a=1&b=2"

    assert to_html(line(text("link", link: url))) ==
             ~s(<p><a href="https://example.com?val=%3Ctest%3E&amp;a=1&amp;b=2" rel="noopener noreferrer" target="_blank">link</a></p>)
  end

  test "blocked protocols, malformed URLs and unencoded quotes leave only the label" do
    for url <- [
          "javascript:alert(1)",
          "mailto://foo@bar.com?body=<script>alert('Powned')</script>",
          "data:text/html,<script>alert(1)</script>",
          "about:blank",
          "not-a-url",
          "",
          ~s|https://example.com" onclick="alert(1)|
        ] do
      assert to_html(line(text("label", link: url))) == "<p>label</p>", "Expected #{inspect(url)} to be blocked"
    end
  end

  test "formula source is escaped as text" do
    assert to_html(line(embed(:formula, "</span><img src=x onerror=alert(1)>"))) ==
             "<p><span>&lt;/span&gt;&lt;img src=x onerror=alert(1)&gt;</span></p>"
  end

  test "malicious video embed payload in text line is dropped" do
    assert to_html([
             %{"insert" => "A"},
             %{"insert" => %{"video" => "\"><script>alert(1)</script><a href=\""}},
             %{"insert" => "B\n"}
           ]) ==
             "<p>AB</p>"
  end

  test "video is a standalone escaped link, even when surrounded by code blocks" do
    code = %{"insert" => "\n1 < 2\n", "attributes" => %{"code-block" => true}}
    video = embed(:video, "https://example.org/?a&b")
    pre = "<pre data-language=\"plain\">\n\n1 &lt; 2\n</pre>"

    assert to_html([code, video, code]) ==
             pre <> ~s(<a href="https://example.org/?a&amp;b">https://example.org/?a&amp;b</a>) <> pre
  end

  test "malicious image embed payload is dropped" do
    assert to_html(line(embed(:image, "x\" onerror=\"alert(1)")), urls: true) ==
             "<p></p>"
  end

  test "numbered list" do
    assert to_html(document([line("1", list: "ordered"), line("2", list: "ordered")])) ==
             "<ol><li>1</li><li>2</li></ol>"
  end

  test "numbered list with indent" do
    assert to_html(document([line("1", list: "ordered"), line("a", list: "ordered", indent: 1)])) ==
             "<ol><li>1<ol><li>a</li></ol></li></ol>"
  end

  test "numbered list and bullet list" do
    assert to_html(document([line("1", list: "ordered"), line("x", list: "bullet")])) ==
             "<ol><li>1</li></ol><ul><li>x</li></ul>"
  end

  test "list item with alignment and direction" do
    assert to_html(line("rtl item", list: "bullet", align: "right", direction: "rtl")) ==
             "<ul><li>rtl item</li></ul>"
  end

  test "checklist list items" do
    assert to_html(document([line("todo", list: "checked"), line("todo-2", list: "unchecked")])) ==
             ~s(<ul><li data-list="checked">todo</li></ul><ul><li data-list="unchecked">todo-2</li></ul>)
  end

  test "deeply nested lists" do
    delta =
      document([
        line("b1", list: "bullet"),
        line("b2", list: "bullet"),
        line("b2.1", list: "bullet", indent: 1),
        line("b2.1.1", list: "bullet", indent: 2),
        line("n1.1", list: "ordered", indent: 1),
        line("n1", list: "ordered"),
        line("n2", list: "ordered"),
        line("n2.1.1", list: "ordered", indent: 2)
      ])

    assert to_html(delta) ==
             "<ul><li>b1</li><li>b2<ul><li>b2.1<ul><li>b2.1.1</li></ul></li></ul><ol><li>n1.1</li></ol></li></ul><ol><li>n1</li><li>n2<ol><li><ol><li>n2.1.1</li></ol></li></ol></li></ol>"
  end

  test "unregistered embeds leave surrounding text intact" do
    assert to_html([
             %{"attributes" => %{"bold" => true}, "insert" => "Dear "},
             %{"attributes" => %{"bold" => true}, "insert" => %{"unknown" => true}},
             %{"attributes" => %{"bold" => true}, "insert" => ","},
             %{"insert" => "\nthank you.\n"}
           ]) ==
             "<p><strong>Dear </strong><strong>,</strong></p><p>thank you.</p>"
  end

  test "inline styles use supported colors, fonts and sizes" do
    for {attrs, style} <- [
          {[color: "#ff0000"], "color: #ff0000"},
          {[background: "#ffff00"], "background-color: #ffff00"},
          {[font: "serif"], "font-family: serif"},
          {[font: "monospace"], "font-family: monospace"},
          {[size: "small"], "font-size: 0.75em"},
          {[size: "large"], "font-size: 1.5em"},
          {[size: "huge"], "font-size: 2.5em"}
        ] do
      assert to_html(line(text("text", attrs))) == ~s(<p><span style="#{style};">text</span></p>)
    end
  end

  test "unsupported inline formats are ignored" do
    for attrs <- [[font: "Arial"], [size: "medium"], [script: "invalid"]] do
      assert to_html(line(text("text", attrs))) == "<p>text</p>"
    end
  end

  test "indent with newlines" do
    assert to_html([
             %{"insert" => "zero\none"},
             %{"attributes" => %{"indent" => 1}, "insert" => "\n"},
             %{"insert" => "two"},
             %{"attributes" => %{"indent" => 2}, "insert" => "\n"}
           ]) ==
             ~s(<p>zero</p><p style="padding-left: 2em;">one</p><p style="padding-left: 4em;">two</p>)
  end

  test "superscript" do
    assert to_html(line(["x", text("2", script: "super")])) ==
             "<p>x<sup>2</sup></p>"
  end

  test "subscript" do
    assert to_html(line(["H", text("2", script: "sub"), "O"])) ==
             "<p>H<sub>2</sub>O</p>"
  end

  test "inline code" do
    assert to_html(line(["This is ", text("inline code", code: true), "."])) ==
             "<p>This is <code>inline code</code>.</p>"
  end

  test "blockquote" do
    assert to_html([
             %{"insert" => "This is a blockquote"},
             %{"attributes" => %{"blockquote" => true}, "insert" => "\n"}
           ]) ==
             "<blockquote>This is a blockquote</blockquote>"
  end

  test "text alignment - center" do
    assert to_html([
             %{"insert" => "Centered text"},
             %{"attributes" => %{"align" => "center"}, "insert" => "\n"}
           ]) ==
             ~s(<p style="text-align: center;">Centered text</p>)
  end

  test "text alignment - right" do
    assert to_html([
             %{"insert" => "Right aligned text"},
             %{"attributes" => %{"align" => "right"}, "insert" => "\n"}
           ]) ==
             ~s(<p style="text-align: right;">Right aligned text</p>)
  end

  test "text alignment - multiple blocks" do
    assert to_html([
             %{"insert" => "left\ncenter"},
             %{"attributes" => %{"align" => "center"}, "insert" => "\n"},
             %{"insert" => "right"},
             %{"attributes" => %{"align" => "right"}, "insert" => "\n"}
           ]) ==
             ~s(<p>left</p><p style="text-align: center;">center</p><p style="text-align: right;">right</p>)
  end

  test "text direction - rtl" do
    assert to_html([
             %{"insert" => "rtl"},
             %{"attributes" => %{"direction" => "rtl"}, "insert" => "\n"}
           ]) ==
             ~s(<p style="direction: rtl;">rtl</p>)
  end

  test "header with alignment" do
    assert to_html([
             %{"insert" => "Heading"},
             %{"attributes" => %{"header" => 1, "align" => "center"}, "insert" => "\n"}
           ]) ==
             ~s(<h1 style="text-align: center;">Heading</h1>)
  end

  test "inline embed with size and indent" do
    assert to_html(
             [
               %{
                 "attributes" => %{"size" => "large"},
                 "insert" => %{"field" => "department"}
               },
               %{"attributes" => %{"indent" => 1}, "insert" => "\n\n"}
             ],
             plugins: [{:embed, "field", fn name, _ -> name end}]
           ) ==
             ~s(<p style="padding-left: 2em;"><span style="font-size: 1.5em;">department</span></p><p style="padding-left: 2em;"></p>)
  end

  test "quill_css mode uses classes for block attributes" do
    assert to_html(
             [
               %{"insert" => "x"},
               %{"attributes" => %{"align" => "center", "direction" => "rtl", "indent" => 2}, "insert" => "\n"}
             ],
             quill_css: true
           ) ==
             ~s(<p class="ql-align-center ql-direction-rtl ql-indent-2">x</p>)
  end

  test "quill_css mode uses list item classes when present" do
    assert to_html(
             [
               %{"insert" => "rtl item"},
               %{"attributes" => %{"align" => "right", "direction" => "rtl", "list" => "checked"}, "insert" => "\n"}
             ],
             quill_css: true
           ) ==
             ~s(<ul><li class="ql-align-right ql-direction-rtl" data-list="checked">rtl item</li></ul>)
  end

  test "quill_css mode applies classes to header and blockquote blocks" do
    assert to_html(
             [
               %{"insert" => "heading"},
               %{
                 "attributes" => %{"header" => 2, "align" => "justify", "direction" => "rtl", "indent" => 1},
                 "insert" => "\n"
               }
             ],
             quill_css: true
           ) ==
             ~s(<h2 class="ql-align-justify ql-direction-rtl ql-indent-1">heading</h2>)

    assert to_html(
             [
               %{"insert" => "quote"},
               %{
                 "attributes" => %{"blockquote" => true, "align" => "center", "direction" => "rtl", "indent" => 2},
                 "insert" => "\n"
               }
             ],
             quill_css: true
           ) ==
             ~s(<blockquote class="ql-align-center ql-direction-rtl ql-indent-2">quote</blockquote>)
  end

  test "quill_css mode keeps list nesting for indent and classes for list-item alignment/direction" do
    assert to_html(
             [
               %{"insert" => "nested"},
               %{
                 "attributes" => %{"list" => "bullet", "indent" => 1, "align" => "right", "direction" => "rtl"},
                 "insert" => "\n"
               }
             ],
             quill_css: true
           ) ==
             ~s(<ul><li><ul><li class="ql-align-right ql-direction-rtl">nested</li></ul></li></ul>)
  end
end
