defmodule DeltaHtml.QuillParityTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import DeltaHtml
  import DeltaHtml.Generators

  alias DeltaHtml.Document

  @moduletag :quill

  setup_all do
    path = Path.expand("../quill_harness", __DIR__)

    if !(System.find_executable("node") && File.dir?(Path.join(path, "node_modules"))) do
      raise "Quill tests need Node.js and npm dependencies. Run `mix setup` or `mix test --exclude quill`."
    end

    start_supervised!({NodeJS.Supervisor, path: path, pool_size: 1})
    :ok
  end

  property "supported documents match Quill and survive Quill normalization" do
    check all(ops <- document()) do
      assert_parity(ops)
    end
  end

  test "built documents end exactly where Quill ends the last inline or block embed" do
    for {embed, opts} <- [
          {Document.embed(:image, "https://example.org/a.png"), []},
          {Document.embed(:video, "https://example.org/v"), []},
          {Document.embed(:divider, true), [block_embeds: [:divider]]}
        ] do
      %{"ops" => ops} = Document.document([Document.line("Title", header: 1), embed], opts)
      assert %{"ops" => ^ops} = render(ops)
      assert :ok = Document.validate(ops, opts)
    end
  end

  property "code lines preserve source and group under the first language" do
    check all(
            lines <-
              list_of({one_of([text(), constant("")]), member_of([true, "elixir", "js"])}, min_length: 1, max_length: 6)
          ) do
      ops =
        Enum.flat_map(lines, fn {source, lang} ->
          [
            %{"insert" => source, "attributes" => %{"bold" => true}},
            %{"insert" => "\n", "attributes" => %{"code-block" => lang}}
          ]
        end)

      assert_parity(ops)
    end
  end

  test "image attributes, standalone video links and formula source match Quill" do
    for ops <- [
          [
            %{
              "insert" => %{"image" => "https://example.org/a.png"},
              "attributes" => %{"alt" => "A & B", "width" => "42", "height" => "20"}
            },
            %{"insert" => "\n"}
          ],
          [%{"insert" => "before"}, %{"insert" => %{"video" => "https://example.org/v"}}, %{"insert" => "after\n"}],
          [%{"insert" => %{"formula" => "x^2 + y^2"}}, %{"insert" => "\n"}]
        ] do
      assert_parity(ops)
    end
  end

  test "overriding built-ins is local to one registry in both renderers" do
    registry =
      DeltaHtml.Registry.register(DeltaHtml.Registry.new(), [
        {:inline, "bold", fn true, node -> {"b", [], [node]} end},
        {:block, "header", fn level, {"p", attrs, body} -> {"h#{level + 2}", attrs, body} end}
      ])

    for level <- [1, 2] do
      ops = [
        %{"insert" => "Hi", "attributes" => %{"bold" => true}},
        %{"insert" => "\n", "attributes" => %{"header" => level}}
      ]

      assert_parity(ops, [registry: registry], :custom)
      assert_parity(ops)
    end
  end

  test "custom formats and block embeds match registered Quill blots" do
    plugins = [
      {:inline, "highlight", fn true, node -> {"mark", [], [node]} end},
      {:block, "aside", fn true, {"p", attrs, body} -> {"aside", attrs, body} end},
      {:block_embed, "divider", fn true, _attrs -> {"hr", [], []} end}
    ]

    ops = [
      %{"insert" => "notice", "attributes" => %{"highlight" => true}},
      %{"insert" => "\n", "attributes" => %{"aside" => true}},
      %{"insert" => "before"},
      %{"insert" => %{"divider" => true}},
      %{"insert" => "after\n"}
    ]

    assert_parity(ops, plugins: plugins)
  end

  test "all two- and three-item lists at depths zero through two" do
    items = for kind <- ~w(ordered bullet checked unchecked), depth <- 0..2, do: %{"list" => kind, "indent" => depth}

    for first <- items, second <- items, third <- [nil | items] do
      ops = item("A", first) ++ item("B", second) ++ item("C", third)

      %{"html" => expected} = render(ops)
      actual = to_html(ops)
      assert actual == expected, "List transition: #{inspect(ops)}\nExpected: #{expected}\nGot: #{actual}"
    end
  end

  defp item(_, nil), do: []
  defp item(text, attrs), do: [%{"insert" => text}, %{"insert" => "\n", "attributes" => attrs}]

  test "all combinations of boolean formats apply the same tags to a single run" do
    for attrs <- combinations(~w(bold italic underline strike code)) do
      ops = [%{"insert" => "x", "attributes" => attrs}, %{"insert" => "\n"}]
      assert tags(to_html(ops)) == tags(render(ops)["html"])
    end
  end

  defp combinations([]), do: [%{}]

  defp combinations([key | rest]) do
    for attrs <- combinations(rest), value <- [false, true], do: Map.put(attrs, key, value)
  end

  # Wrapper order is part of DeltaHtml's output but differs from Quill's.
  defp tags(html) do
    html |> tree() |> nested_tags() |> Enum.sort()
  end

  defp nested_tags(["x"]), do: []
  defp nested_tags([{tag, [], children}]), do: [tag | nested_tags(children)]

  # Quill 2.0.3 test/unit/core/editor.spec.ts and test/unit/formats/*.spec.ts.
  # These also cover op boundaries that differ from Quill's canonical getContents().
  test "newline splitting, empty lines and mixed formatting" do
    for ops <- [
          [%{"insert" => "\n"}],
          [%{"insert" => "\n"}, %{"insert" => "0123", "attributes" => %{"bold" => true}}, %{"insert" => "\n\n"}],
          [%{"insert" => "a\nb", "attributes" => %{"bold" => true}}, %{"insert" => "\n"}],
          [%{"insert" => "ab\r\ncd\ref\n"}],
          [%{"insert" => "Title\n", "attributes" => %{"header" => 2}}],
          [%{"insert" => "a\nb\n", "attributes" => %{"list" => "bullet"}}],
          [%{"insert" => "x\ny\n", "attributes" => %{"bold" => true, "align" => "right"}}],
          [%{"insert" => "0"}, %{"insert" => "12", "attributes" => %{"color" => "red"}}, %{"insert" => "3\n"}],
          [%{"insert" => "a"}, %{"insert" => "2", "attributes" => %{"script" => "super"}}, %{"insert" => " + b\n"}],
          [
            %{"insert" => "0123", "attributes" => %{"italic" => true}},
            %{"insert" => "\n", "attributes" => %{"header" => 1, "align" => "center"}}
          ],
          [
            %{"insert" => "0123\n5678"},
            %{"insert" => "\n", "attributes" => %{"list" => "ordered"}},
            %{"insert" => "0123\n"}
          ],
          [
            %{"insert" => "A", "attributes" => %{"bold" => true}},
            %{"insert" => "\n"},
            %{"insert" => "\n", "attributes" => %{"align" => "center"}}
          ]
        ] do
      assert_parity(ops)
    end
  end

  test "link policy and list-item alignment in semantic output" do
    for href <- ["https://quilljs.com", "tel:123", "sms:123", "mailto:a@example.com", "ftp://example.com"] do
      assert_parity([%{"insert" => "link", "attributes" => %{"link" => href}}, %{"insert" => "\n"}])
    end

    attrs = %{"list" => "bullet", "align" => "right", "direction" => "rtl"}
    assert_parity([%{"insert" => "rtl item"}, %{"insert" => "\n", "attributes" => attrs}], quill_css: false)
  end

  defp assert_parity(ops, opts \\ [quill_css: true], editor \\ :default) do
    reference = Task.async(fn -> render(ops, editor == :custom) end)
    actual = to_html(ops, opts)
    %{"html" => html, "ops" => normalized} = Task.await(reference, 15_000)
    # Quill serializes ordinary spaces in text nodes as &nbsp;.
    expected = String.replace(html, "&nbsp;", " ")

    assert tree(actual) == tree(expected), "Delta: #{inspect(ops)}\nQuill: #{html}\nDeltaHtml: #{actual}"
    assert to_html(normalized, opts) == actual
  end

  defp tree(html), do: html |> LazyHTML.from_fragment() |> LazyHTML.to_tree(sort_attributes: true)
  defp render(ops, overrides \\ false), do: NodeJS.call!({"render.mjs", :render}, [ops, overrides], binary: true)
end
