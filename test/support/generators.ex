defmodule DeltaHtml.Generators do
  @moduledoc false
  use ExUnitProperties

  alias DeltaHtml.Document

  def text do
    chars = [?a..?z, ?0..?9, ?\s, ?\t, ?<, ?>, ?&, ?", ?', ?é, ?界, ?🙂, 0x300..0x36F, ?א..?ת, ?😀..?🙏]
    string(chars, min_length: 1, max_length: 80)
  end

  def url, do: map(text(), &("https://example.org/?a=1&b=" <> URI.encode_www_form(&1)))

  def inline do
    optional_map(%{
      "bold" => constant(true),
      "italic" => constant(true),
      "underline" => constant(true),
      "strike" => constant(true),
      "code" => constant(true),
      "script" => member_of(~w(super sub)),
      "color" => member_of(~w(red blue)),
      "link" => url()
    })
  end

  def fragment do
    run = gen(all(value <- text(), attrs <- inline()), do: Document.text(value, attrs))
    image = map(url(), &Document.embed(:image, &1))
    formula = map(text(), &Document.embed(:formula, &1))
    one_of([run, text(), image, formula, constant("")])
  end

  def document do
    line = gen(all(runs <- list_of(fragment(), max_length: 6), attrs <- block()), do: Document.line(runs, attrs))
    code = map(text(), &Document.line(&1, "code-block": "elixir"))
    video = map(url(), &Document.embed(:video, &1))

    [{6, line}, {1, code}, {1, video}]
    |> frequency()
    |> list_of(min_length: 1, max_length: 10)
    |> map(&List.flatten/1)
  end

  def quill_document do
    line =
      gen all(
            runs <- list_of(quill_run(), max_length: 3),
            attrs <- block()
          ) do
        # Keep runs distinct: Quill coalesces adjacent matching wrappers.
        Enum.intersperse(runs, %{"insert" => "|"}) ++ [%{"insert" => "\n", "attributes" => attrs}]
      end

    line |> list_of(min_length: 1, max_length: 6) |> map(&List.flatten/1)
  end

  def block do
    one_of([
      constant(%{}),
      constant(%{"blockquote" => true}),
      fixed_map(%{"header" => integer(1..6)}),
      fixed_map(%{"list" => member_of(~w(ordered bullet checked unchecked)), "indent" => integer(0..3)}),
      fixed_map(%{"align" => member_of(~w(center right justify))}),
      constant(%{"direction" => "rtl"}),
      fixed_map(%{"indent" => integer(1..8)})
    ])
  end

  defp quill_run do
    format =
      member_of([
        %{},
        %{"bold" => true},
        %{"italic" => true},
        %{"underline" => true},
        %{"strike" => true},
        %{"code" => true},
        %{"script" => "super"},
        %{"script" => "sub"},
        %{"color" => "red"},
        %{"background" => "blue"},
        %{"link" => "https://example.org/?a=1&b=2"}
      ])

    fixed_map(%{"insert" => text(), "attributes" => format})
  end
end
