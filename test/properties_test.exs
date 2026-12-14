defmodule DeltaHtml.PropertiesTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import DeltaHtml
  import DeltaHtml.Generators

  property "list, envelope and JSON inputs produce the same HTML" do
    check all(ops <- document()) do
      envelope = %{"ops" => ops}
      expected = to_html(ops)
      assert to_html(envelope) == expected
      assert to_html(JSON.encode!(ops)) == expected
      assert to_html(JSON.encode!(envelope)) == expected
    end
  end

  property "splitting at newlines preserves both inline and block formatting" do
    check all(a <- text(), b <- text(), attrs <- block()) do
      combined = [%{"insert" => a <> "\n" <> b <> "\n", "attributes" => Map.put(attrs, "bold", true)}]

      split =
        Enum.flat_map([a, b], fn text ->
          [%{"insert" => text, "attributes" => %{"bold" => true}}, %{"insert" => "\n", "attributes" => attrs}]
        end)

      assert to_html(combined) == to_html(split)
    end
  end

  property "a formatted empty line cannot style the preceding paragraph" do
    check all(text <- text(), attrs <- block()) do
      first = [%{"insert" => text, "attributes" => %{"bold" => true}}, %{"insert" => "\n"}]
      second = [%{"insert" => "\n", "attributes" => attrs}]
      assert to_html(first ++ second) == to_html(first) <> to_html(second)
    end
  end

  property "text and mentions survive HTML escaping without creating elements" do
    check all(text <- text(), id <- text()) do
      ops = [%{"insert" => text}, %{"insert" => %{"mention" => %{"denotationChar" => "@", "id" => id}}}]
      assert [{"p", [], [content]}] = ops |> to_html() |> LazyHTML.from_fragment() |> LazyHTML.to_tree()
      assert content == text <> "@" <> id
    end
  end

  property "unsupported embeds leave no markup, even when formatted" do
    check all(type <- member_of(~w(image video formula other)), value <- text()) do
      embed = %{"insert" => %{type => value}, "attributes" => %{"bold" => true, "link" => "https://example.org"}}
      assert to_html([%{"insert" => "A"}, embed, %{"insert" => "B\n"}]) == "<p>AB</p>"
    end
  end

  property "unexpected JSON values in formatting attributes are ignored" do
    invalid = one_of([constant(%{}), constant([]), constant(nil), constant(false), integer(-100..-1)])

    check all(value <- invalid, css <- boolean()) do
      attrs = Map.new(~w(header indent align direction color background font size script list), &{&1, value})
      ops = [%{"insert" => "X", "attributes" => attrs}, %{"insert" => "\n", "attributes" => attrs}]
      assert to_html(ops, quill_css: css) == "<p>X</p>"
    end
  end

  test "heading levels and CSS values cannot introduce other tags or declarations" do
    attrs = %{"color" => "blue; display: none", "background" => "red; margin: 0"}
    block = %{"header" => "group", "align" => "left; font-size: 4em"}
    assert to_html([%{"insert" => "X", "attributes" => attrs}, %{"insert" => "\n", "attributes" => block}]) == "<p>X</p>"
  end

  test "header, color and mention values keep the supported formats" do
    for n <- 1..6, level <- [n, to_string(n)] do
      assert to_html([%{"insert" => "X\n", "attributes" => %{"header" => level}}]) == "<h#{n}>X</h#{n}>"
    end

    for color <- ["red", "#0f8", "#0f89", "#FF0000", "#ff0000aa", "rgb(0, 0, 0)", "hsla(90, 50%, 50%, 0.5)"] do
      assert to_html([%{"insert" => "X", "attributes" => %{"color" => color}}]) ==
               ~s(<p><span style="color: #{color};">X</span></p>)
    end

    assert to_html([%{"insert" => %{"mention" => %{"denotationChar" => "@", "id" => 42}}}]) == "<p>@42</p>"
  end

  test "invalid attributes do not swallow text or affect later lines" do
    for attrs <- [nil, false, "bad", [], %{"header" => 7}, %{"header" => 0}] do
      assert to_html([%{"insert" => "A\n", "attributes" => attrs}, %{"insert" => "B"}]) == "<p>A</p><p>B</p>"
    end
  end

  test "list, style and class indentation are bounded and use the same numeric values" do
    for depth <- [-1, 0, 9, 100, "9", "2x", 1.5, %{}, []] do
      assert to_html([%{"insert" => "A\n", "attributes" => %{"indent" => depth}}]) == "<p>A</p>"

      for css <- [false, true] do
        attrs = %{"list" => "bullet", "indent" => depth}

        assert to_html([%{"insert" => "A"}, %{"insert" => "\n", "attributes" => attrs}], quill_css: css) ==
                 "<ul><li>A</li></ul>"
      end
    end

    for depth <- 1..8, attrs <- [%{}, %{"list" => "bullet"}], css <- [false, true] do
      render = fn indent ->
        to_html([%{"insert" => "A\n", "attributes" => Map.put(attrs, "indent", indent)}], quill_css: css)
      end

      assert render.(depth) == render.(to_string(depth))
    end
  end

  test "malformed mentions and empty inserts are skipped before formatting" do
    for insert <- ["", %{"mention" => nil}, %{"mention" => %{}}, %{"mention" => %{"id" => %{}, "denotationChar" => "@"}}] do
      assert to_html([%{"insert" => insert, "attributes" => %{"italic" => true}}, %{"insert" => "\n"}]) == "<p></p>"
    end
  end

  test "rejects change sets and invalid document shapes explicitly" do
    for input <- [
          %{},
          %{"ops" => nil},
          [%{"retain" => 1}],
          [%{"delete" => 1}],
          [%{"insert" => "A", "delete" => 1}],
          [42],
          [%{"insert" => 42}]
        ] do
      assert_raise ArgumentError, fn -> to_html(input) end
    end
  end
end
