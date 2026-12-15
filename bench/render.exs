# MIX_ENV=test mix run bench/render.exs
# Measure decoded input only. Build fixtures and encode their sizes outside the timed region.
defmodule RenderBench do
  @moduledoc false

  def run do
    IO.puts("case,n,input_bytes,output_bytes,median_us")

    for n <- [1_000, 2_000, 4_000, 8_000] do
      measure("long text", n, [%{"insert" => String.duplicate("Tea & coffee. ", n * 10)}])
      measure("small ops", n, List.duplicate(%{"insert" => "x"}, n * 10))
      measure("blank lines", n, [%{"insert" => String.duplicate("\n", n * 10)}])
      measure("skipped embeds", n, List.duplicate(%{"insert" => %{"unknown" => true}}, n * 10))
      measure("nested list", n, [multiline(n, %{"list" => "bullet", "indent" => 8})])
      measure("linked lines", n, [multiline(n, %{"link" => "https://example.org"})])
      measure("escaped link", n, [multiline(n, %{"link" => "https://example.org/" <> String.duplicate("&", 44)})])
      measure("growing link", n, [multiline(n, %{"link" => "https://example.org/" <> String.duplicate("a", n)})])

      # Adding a paragraph key to 32 entries can change the BEAM map representation.
      attrs = Map.new(1..31, &{"extra#{&1}", true})
      measure("unknown attributes", n, [multiline(n, Map.put(attrs, String.duplicate("k", n), true))])
    end
  end

  defp multiline(n, attrs), do: %{"insert" => String.duplicate("x\n", n), "attributes" => attrs}

  defp measure(name, n, ops) do
    bytes = byte_size(JSON.encode!(ops))
    render(ops)

    times =
      for _ <- 1..5 do
        :erlang.garbage_collect()
        :timer.tc(fn -> render(ops) end)
      end

    {us, size} = Enum.at(Enum.sort(times), 2)
    IO.puts("#{name},#{n},#{bytes},#{size},#{us}")
  end

  defp render(ops), do: byte_size(DeltaHtml.to_html(ops))
end

RenderBench.run()
