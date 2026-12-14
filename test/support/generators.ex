defmodule DeltaHtml.Generators do
  @moduledoc false
  use ExUnitProperties

  def text do
    string([?a..?z, ?0..?9, ?\s, ?\t, ?<, ?>, ?&, ?", ?', ?é, ?界, ?🙂], min_length: 1, max_length: 20)
  end

  def document do
    line =
      gen all(
            runs <- list_of(run(), max_length: 3),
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

  defp run do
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
