defmodule DeltaHtml.PropertiesTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import DeltaHtml
  import DeltaHtml.Generators

  alias DeltaHtml.Document

  property "builder output validates and rebuilding from ops preserves every insert" do
    check all(ops <- document()) do
      assert :ok = Document.validate(ops)
      envelope = Document.document(ops)
      assert envelope == %{"ops" => ops}
      expected = to_html(ops)
      assert to_html(envelope) == expected
      assert to_html(JSON.encode!(ops)) == expected
      assert to_html(JSON.encode!(envelope)) == expected
    end
  end

  property "nested fragments preserve order and payloads through JSON" do
    leaf = one_of([fragment(), map(text(), &Document.line(&1, header: 2)), map(text(), &(&1 <> "\n"))])
    fragments = tree(leaf, &list_of(&1, max_length: 4))

    check all(parts <- list_of(fragments, max_length: 6)) do
      ops = for part <- List.flatten(parts), part != "", do: if(is_binary(part), do: %{"insert" => part}, else: part)
      doc = Document.document([parts, [[], "tail"]])
      assert doc == %{"ops" => ops ++ [Document.text("tail"), Document.newline()]}
      assert JSON.decode!(JSON.encode!(doc)) == doc
      assert :ok = Document.validate(doc)
    end
  end

  property "validation reports the first change at its position in the flattened document" do
    check all(ops <- document(), index <- integer(0..length(ops)), change <- member_of(~w(retain delete))) do
      {before, rest} = Enum.split(ops, index)
      invalid = %{change => 1}
      assert Document.validate(before ++ [invalid, %{} | rest]) == {:error, {index, :invalid_operation}}
      assert_raise ArgumentError, fn -> Document.document([before, [invalid], rest]) end
    end
  end

  property "mixed blocks preserve text, formula source and media in order" do
    check all(ops <- document(), css <- boolean()) do
      tree = ops |> to_html(urls: true, quill_css: css) |> LazyHTML.from_fragment() |> LazyHTML.to_tree()
      assert Enum.flat_map(tree, &content/1) == Enum.flat_map(ops, &inserted/1)
    end
  end

  # Text nodes can merge, but embeds must retain their types and positions.
  defp content(text) when is_binary(text), do: String.to_charlist(text)
  defp content({"img", [{"src", url}], []}), do: [%{"image" => url}]
  defp content({"span", [], [source]}), do: [%{"formula" => source}]
  defp content({"a", [{"href", url}], [url]}), do: [%{"video" => url}]
  defp content({_, _, children}), do: Enum.flat_map(children, &content/1)

  defp inserted(%{"insert" => "\n", "attributes" => %{"code-block" => _}}), do: [?\n]
  defp inserted(%{"insert" => "\n"}), do: []
  defp inserted(%{"insert" => text}) when is_binary(text), do: String.to_charlist(text)
  defp inserted(%{"insert" => embed}), do: [embed]

  property "splitting at newlines preserves both inline and block formatting" do
    check all(values <- list_of(text(), min_length: 2, max_length: 8), formats <- inline(), attrs <- block()) do
      combined = Document.text(Enum.join(values, "\n") <> "\n", Map.merge(formats, attrs))
      lines = for value <- values, do: Document.line(Document.text(value, formats), attrs)
      assert to_html([combined]) == to_html(Document.document(lines))
    end
  end

  property "a formatted empty line cannot style the preceding paragraph" do
    check all(text <- text(), attrs <- block()) do
      first = [%{"insert" => text, "attributes" => %{"bold" => true}}, %{"insert" => "\n"}]
      second = [%{"insert" => "\n", "attributes" => attrs}]
      assert to_html(first ++ second) == to_html(first) <> to_html(second)
    end
  end

  property "text and plugin output survive HTML escaping without creating elements" do
    check all(text <- text(), id <- text()) do
      ops = [%{"insert" => text}, %{"insert" => %{"mention" => id}}]
      plugins = [{:embed, "mention", fn value, _ -> "@" <> value end}]
      assert [{"p", [], [content]}] = ops |> to_html(plugins: plugins) |> LazyHTML.from_fragment() |> LazyHTML.to_tree()
      assert content == text <> "@" <> id
    end
  end

  property "unsupported embeds leave no markup, even when formatted" do
    check all(type <- member_of(~w(mention other)), value <- text()) do
      embed = %{"insert" => %{type => value}, "attributes" => %{"bold" => true, "link" => "https://example.org"}}
      assert to_html([%{"insert" => "A"}, embed, %{"insert" => "B\n"}]) == "<p>AB</p>"
    end
  end

  property "media destinations must be absolute web URLs" do
    check all(
            type <- member_of(~w(image video)),
            prefix <- member_of(["data:", "javascript:", "//", "/", "mailto:"]),
            value <- text()
          ) do
      embed = %{"insert" => %{type => prefix <> value}, "attributes" => %{"italic" => true}}
      assert to_html([%{"insert" => "a"}, embed, %{"insert" => "b"}], urls: true) == "<p>ab</p>"
    end
  end

  property "image alt, code languages and formulas stay in their original nodes" do
    check all(value <- text()) do
      src = "https://example.org/a.png?x=1&y=2"

      ops = [
        %{
          "insert" => %{"image" => src},
          "attributes" => %{"alt" => value, "width" => 12, "height" => "1px", "onload" => value}
        },
        %{"insert" => %{"formula" => value}},
        %{"insert" => "\n"},
        %{"insert" => "a < b\n", "attributes" => %{"code-block" => value}}
      ]

      assert [
               {"p", [], [{"img", [{"alt", ^value}, {"src", ^src}, {"width", "12"}], []}, {"span", [], [^value]}]},
               {"pre", [{"data-language", ^value}], ["a < b\n"]}
             ] = ops |> to_html(urls: true) |> LazyHTML.from_fragment() |> LazyHTML.to_tree(sort_attributes: true)
    end
  end

  test "malformed embeds leave no empty wrappers or block breaks" do
    for type <- ~w(image video formula), value <- [false, nil, "", %{}, [], 2] do
      embed = %{"insert" => %{type => value}, "attributes" => %{"bold" => true}}
      assert to_html([%{"insert" => "a"}, embed, %{"insert" => "b"}], urls: true) == "<p>ab</p>"
    end
  end

  test "image dimensions accept up to five digits without converting oversized integers" do
    src = "https://example.org/a.png"

    for {small, large} <- [{99_999, 100_000}, {"99999", "100000"}, {99_999, Integer.pow(10, 1000)}] do
      op = Document.embed(:image, src, width: small, height: large)
      assert to_html([op], urls: true) == ~s(<p><img src="#{src}" width="99999"/></p>)
    end
  end

  test "unexpected JSON values in formatting attributes are ignored" do
    for value <- [%{}, [], nil, false, -1, -100], css <- [false, true] do
      attrs = Map.new(~w(header indent align direction color background font size script list code-block), &{&1, value})
      ops = [%{"insert" => "X", "attributes" => attrs}, %{"insert" => "\n", "attributes" => attrs}]
      assert to_html(ops, quill_css: css) == "<p>X</p>"
    end
  end

  test "heading levels and CSS values cannot introduce other tags or declarations" do
    attrs = %{"color" => "blue; display: none", "background" => "red; margin: 0"}
    block = %{"header" => "group", "align" => "left; font-size: 4em"}
    assert to_html([%{"insert" => "X", "attributes" => attrs}, %{"insert" => "\n", "attributes" => block}]) == "<p>X</p>"
  end

  test "header and color values keep the supported formats" do
    for n <- 1..6, level <- [n, to_string(n)] do
      assert to_html([%{"insert" => "X\n", "attributes" => %{"header" => level}}]) == "<h#{n}>X</h#{n}>"
    end

    for color <- ["red", "#0f8", "#0f89", "#FF0000", "#ff0000aa", "rgb(0, 0, 0)", "hsla(90, 50%, 50%, 0.5)"] do
      assert to_html([%{"insert" => "X", "attributes" => %{"color" => color}}]) ==
               ~s(<p><span style="color: #{color};">X</span></p>)
    end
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

  test "unregistered embeds and empty inserts are skipped before formatting" do
    for insert <- ["", %{}, %{"unknown" => true}] do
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
