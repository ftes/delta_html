defmodule DeltaHtml.SecurityTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias DeltaHtml.Document
  alias DeltaHtml.Generators

  @url "https://example.org/a?b=1&c=2"
  @formats ~w(bold italic underline strike code script font size color background link header blockquote
              code-block list align direction indent alt width height style onclick)

  property "structurally valid documents with arbitrary format values render using only built-in markup" do
    check all(ops <- untrusted_document(), css <- boolean()) do
      assert :ok = Document.validate(ops)
      html = DeltaHtml.to_html(ops, urls: true, quill_css: css)
      html |> LazyHTML.from_fragment() |> LazyHTML.to_tree() |> Enum.each(&check_node/1)
    end
  end

  test "raw style, class and extra declarations are ignored in both CSS modes" do
    attrs = %{
      "style" => "display:none",
      "class" => "hidden",
      "direction" => "rtl extra",
      "indent" => "1 extra",
      "align" => "right extra",
      "color" => "red;display:none",
      "background" => "url(example.org)",
      "size" => "large;display:none",
      "font" => "serif;display:none"
    }

    for css <- [false, true] do
      assert DeltaHtml.to_html([%{"insert" => "visible\n", "attributes" => attrs}], quill_css: css) ==
               "<p>visible</p>"
    end
  end

  test "URL rules cannot admit malformed web destinations or unsupported schemes" do
    reject = fn _ -> flunk("built-in checks must run before the predicate") end

    for url <- [
          "https://user@example.org/",
          "http://example.org:65536",
          "http://example.org:0",
          "https://example.org/\n",
          "https://example.org/\0",
          "https://example.org/a b",
          "javascript:alert(1)",
          "//example.org",
          "data:text/plain,x"
        ],
        rule <- [true, ~r/.*/, reject] do
      delta = Document.line([Document.text("label", link: url), Document.embed(:image, url), Document.embed(:video, url)])
      assert DeltaHtml.to_html(delta, urls: rule) == "<p>label</p>"
    end
  end

  test "CSS colors respect the byte boundary and cannot add declarations" do
    color = String.duplicate("a", 64)
    render = fn value -> DeltaHtml.to_html(Document.line(Document.text("x", color: value))) end
    assert render.(color) == ~s(<p><span style="color: #{color};">x</span></p>)

    for value <- [color <> "a", "blue\n", "red;display:none", "url(example.org)", "rgb(1,2,3);"] do
      assert render.(value) == "<p>x</p>"
    end
  end

  defp untrusted_document do
    attrs = map_of(member_of(@formats), json_value(), max_length: 6)
    embed = bind(member_of(~w(image video formula unknown)), &fixed_map(%{&1 => json_value()}))
    insert = one_of([Generators.text(), member_of(["a\r\nb\n", "\n", "<tag>"]), embed])
    op = fixed_map(%{"insert" => insert, "attributes" => attrs})
    map(list_of(op, max_length: 10), &(&1 ++ [Document.newline()]))
  end

  defp json_value do
    scalar = one_of([Generators.text(), member_of([@url, nil, true, false, 1, -3, 0.5, "bullet", "right", "red", ""])])
    one_of([scalar, list_of(scalar, max_length: 2), fixed_map(%{"nested" => scalar})])
  end

  defp check_node(text) when is_binary(text), do: :ok

  defp check_node({tag, attrs, children}) do
    assert tag in ~w(p strong em u s code sup sub span a h1 h2 h3 h4 h5 h6 blockquote pre ol ul li img)

    for {name, value} <- attrs do
      assert name in allowed_attributes(tag)
      if name in ~w(src href), do: assert(value == @url)
    end

    Enum.each(children, &check_node/1)
  end

  defp allowed_attributes("a"), do: ~w(href rel target)
  defp allowed_attributes("img"), do: ~w(src alt width height)
  defp allowed_attributes("pre"), do: ~w(data-language)
  defp allowed_attributes("li"), do: ~w(class data-list)
  defp allowed_attributes("span"), do: ~w(style)
  defp allowed_attributes(tag) when tag in ~w(p h1 h2 h3 h4 h5 h6 blockquote), do: ~w(style class)
  defp allowed_attributes(_), do: []
end
