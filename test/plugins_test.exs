defmodule DeltaHtml.PluginsTest do
  use ExUnit.Case, async: true

  import DeltaHtml

  doctest DeltaHtml.Plugins

  test "mentions can be replaced or disabled without changing the default for other calls" do
    mention = %{"denotationChar" => "@", "id" => 42, "value" => "Ada <L>"}
    ops = [%{"insert" => %{"mention" => mention}, "attributes" => %{"bold" => true}}, %{"insert" => "\n"}]

    label = fn %{"value" => value}, _ -> value end
    assert to_html(ops, plugins: [{:embed, "mention", label}]) == "<p><strong>Ada &lt;L&gt;</strong></p>"
    assert to_html(ops, plugins: [{:embed, "mention", fn _, _ -> nil end}]) == "<p></p>"
    assert to_html(ops) == "<p><strong>@42</strong></p>"
  end

  test "custom inline embeds receive attributes and compose with mentions, formatting and lists" do
    badge = fn value, %{"label" => label} -> {"span", [{"title", label}], [value]} end

    ops = [
      %{"insert" => %{"mention" => %{"denotationChar" => "+", "id" => "name"}}},
      %{"insert" => %{"badge" => "<admin>"}, "attributes" => %{"italic" => true, "label" => "A\"B"}},
      %{"insert" => "\n", "attributes" => %{"list" => "bullet"}}
    ]

    assert to_html(JSON.encode!(ops), plugins: [{:embed, "badge", badge}]) ==
             ~s(<ul><li>+name<em><span title="A&quot;B">&lt;admin&gt;</span></em></li></ul>)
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
    divider = %{"insert" => %{"divider" => true}}
    item = %{"insert" => "x\n", "attributes" => %{"list" => "ordered"}}
    assert to_html([item, divider, item], plugins: plugins) == "<ol><li>x</li></ol><hr/><ol><li>x</li></ol>"
    assert to_html([%{"insert" => "x"}, divider], plugins: plugins) == "<p>x</p><hr/>"
    assert to_html([divider, %{"insert" => "\n"}], plugins: plugins) == "<hr/><p></p>"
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

  test "invalid registrations fail before rendering" do
    assert_raise ArgumentError, fn -> to_html([], plugins: [{:embed, "badge", &to_string/1}]) end
  end
end
