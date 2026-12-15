defmodule DeltaHtml.PluginsTest do
  use ExUnit.Case, async: true

  import DeltaHtml
  import DeltaHtml.Document

  alias DeltaHtml.Registry

  doctest DeltaHtml.Plugins
  doctest Registry

  test "extend an existing renderer and override it for one call in its original position" do
    base = Registry.new()
    font = Registry.fetch!(base, :inline, "font")

    custom = fn
      "brand", node -> {"span", [{"class", "brand"}], [node]}
      other, node -> font.(other, node)
    end

    registry = Registry.register(base, {:inline, "font", custom})
    ops = for name <- ~w(brand serif), do: text(name, font: name, bold: true)

    assert to_html(ops, registry: registry) ==
             ~s(<p><strong><span class="brand">brand</span></strong><strong><span style="font-family: serif;">serif</span></strong></p>)

    assert to_html(ops, registry: registry, plugins: [{:inline, "font", fn _, _ -> nil end}]) ==
             "<p><strong>brand</strong><strong>serif</strong></p>"

    assert to_html(ops, registry: base) =~ "<strong>brand</strong>"
  end

  test "replacing an embed can change its scope or suppress it before formatting" do
    ops = [text("A"), embed(:image, "https://example.org/a", bold: true), text("B")]
    registry = Registry.register(Registry.new(), {:block_embed, "image", fn _, _ -> {"figure", [], []} end})
    assert to_html(ops, registry: registry) == "<p>A</p><figure></figure><p>B</p>"
    assert_raise KeyError, fn -> Registry.fetch!(registry, :embed, "image") end
    assert to_html(ops, plugins: [{:embed, "image", fn _, _ -> nil end}]) == "<p>AB</p>"
  end

  test "list renderers receive nested children and only real items get callbacks" do
    plugins = [
      {:block, "list", fn "bullet", {"li", _, body} -> {"li", [{"class", "real"}], body} end},
      {:group, "list", fn "bullet", items -> {"ul", [{"class", "items"}], items} end}
    ]

    ops = line("x", list: "bullet", indent: 1)

    assert to_html(ops, plugins: plugins) ==
             ~s(<ul class="items"><li><ul class="items"><li class="real">x</li></ul></li></ul>)
  end

  test "paragraphs, quotes and block attributes can be replaced" do
    plugins = [
      {:block, "paragraph", fn true, {"p", attrs, body} -> {"div", attrs, body} end},
      {:block, "blockquote", fn true, {"p", attrs, body} -> {"aside", attrs, body} end},
      {:attribute, "align", fn "center", :class -> "centered" end}
    ]

    ops = document([line("A", blockquote: true, align: "center"), line("B")])
    assert to_html(ops, plugins: plugins, quill_css: true) == ~s(<aside class="centered">A</aside><div>B</div>)
  end

  test "custom groups stop at an ordinary line; code groups receive only text" do
    plugins = [
      {:group, "notice", fn true, lines -> {"aside", [], lines} end},
      {:group, "code-block", fn "elixir", [{"p", [], body}] -> {"code", [], body} end}
    ]

    ops = [
      %{"insert" => "A\nB\n", "attributes" => %{"notice" => true}},
      %{"insert" => "\n"},
      %{"insert" => "x", "attributes" => %{"bold" => true}},
      %{"insert" => %{"formula" => "y"}},
      %{"insert" => "\n", "attributes" => %{"code-block" => "elixir"}}
    ]

    assert to_html(ops, plugins: plugins) == "<aside><p>A</p><p>B</p></aside><p></p><code>x</code>"
  end

  test "mentions render only on calls that register a plugin" do
    mention = %{"denotationChar" => "@", "id" => 42, "value" => "Ada <L>"}
    ops = line(embed(:mention, mention, bold: true))

    label = fn %{"value" => value}, _ -> value end
    assert to_html(ops, plugins: [{:embed, "mention", label}]) == "<p><strong>Ada &lt;L&gt;</strong></p>"
    assert to_html(ops, plugins: [{:embed, "mention", fn _, _ -> nil end}]) == "<p></p>"
    assert to_html(ops) == "<p></p>"
  end

  test "custom inline embeds receive attributes and compose with mentions, formatting and lists" do
    badge = fn value, %{"label" => label} -> {"span", [{"title", label}], [value]} end

    ops =
      line(
        [
          embed(:mention, %{"value" => "Ada"}),
          embed(:badge, "<admin>", italic: true, label: "A\"B")
        ],
        list: "bullet"
      )

    plugins = [{:embed, "mention", fn mention, _ -> mention["value"] end}, {:embed, "badge", badge}]

    assert to_html(JSON.encode!(ops), plugins: plugins) ==
             ~s(<ul><li>Ada<em><span title="A&quot;B">&lt;admin&gt;</span></em></li></ul>)
  end

  test "unknown or ambiguous embeds do not invoke callbacks or leave wrappers" do
    ops = [
      %{"insert" => %{"unknown" => true}, "attributes" => %{"bold" => true}},
      %{"insert" => %{"badge" => 1, "other" => 2}},
      %{"insert" => "\n"}
    ]

    assert to_html(ops, plugins: [{:embed, "badge", fn _, _ -> flunk("ambiguous embed") end}]) == "<p></p>"
  end

  test "a block embed closes pending text and breaks consecutive lists" do
    plugins = [{:block_embed, "divider", fn _, _ -> {"hr", [], []} end}]
    divider = embed(:divider, true)
    item = %{"insert" => "x\n", "attributes" => %{"list" => "ordered"}}
    assert to_html([item, divider, item], plugins: plugins) == "<ol><li>x</li></ol><hr/><ol><li>x</li></ol>"
    assert to_html([text("x"), divider], plugins: plugins) == "<p>x</p><hr/>"
    assert to_html([divider, newline()], plugins: plugins) == "<hr/><p></p>"
  end

  test "formats wrap in registration order, preserving built-in formatting and block styles" do
    plugins = [
      {:inline, "highlight", fn true, node -> {"mark", [], [node]} end},
      {:inline, "emphasis", fn true, node -> {"em", [], [node]} end},
      {:block, "aside", fn true, {"p", attrs, children} -> {"aside", attrs, children} end}
    ]

    attrs = %{"highlight" => true, "emphasis" => true, "bold" => true, "aside" => true, "align" => "center"}
    ops = [%{"insert" => "A\n", "attributes" => attrs}]

    assert to_html(ops, plugins: plugins, quill_css: true) ==
             ~s(<aside class="ql-align-center"><em><mark><strong>A</strong></mark></em></aside>)
  end

  test "only the selected block and registered custom formats wrap each line, in registry order" do
    plugins = [
      {:block, "paragraph", fn _, _ -> flunk("unexpected paragraph") end},
      {:block, "aside", fn true, node -> {"aside", [], [node]} end},
      {:block, "section", fn true, node -> {"section", [], [node]} end}
    ]

    attrs = %{"header" => 2, "blockquote" => true, "paragraph" => true, "section" => true, "aside" => true}
    ops = [%{"insert" => "A\nB\n", "attributes" => attrs}]

    assert to_html(ops, plugins: plugins) ==
             "<section><aside><h2>A</h2></aside></section><section><aside><h2>B</h2></aside></section>"
  end

  test "invalid registrations fail before rendering" do
    assert_raise ArgumentError, fn -> to_html([], plugins: [{:embed, "badge", &to_string/1}]) end
  end
end
