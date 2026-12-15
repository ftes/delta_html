defmodule DeltaHtml.Formats do
  @moduledoc false

  alias DeltaHtml.URLPolicy

  @sizes %{"small" => "0.75em", "large" => "1.5em", "huge" => "2.5em"}
  @link_allowance 8192
  @link_bytes_per_text_byte 32

  # Inline order is innermost first, independent of JSON key order.
  def defaults do
    [
      {:inline, "script", &script/2},
      {:inline, "link", &link/3},
      {:inline, "size", &size/2},
      {:inline, "font", &font/2},
      {:inline, "background", &color("background-color", &1, &2)},
      {:inline, "color", &color("color", &1, &2)},
      {:inline, "code", tag("code")},
      {:inline, "strike", tag("s")},
      {:inline, "bold", tag("strong")},
      {:inline, "italic", tag("em")},
      {:inline, "underline", tag("u")},
      {:attribute, "align", &align/2},
      {:attribute, "direction", &direction/2},
      {:attribute, "indent", &indent/2},
      {:block, "paragraph", fn _, node -> node end},
      {:block, "header", &header/2},
      {:block, "blockquote", &quote_line/2},
      {:block, "list", &item/2},
      {:group, "list", &list/2},
      {:group, "code-block", &code_block/2},
      {:embed, "image", &image/2},
      {:embed, "formula", &formula/2},
      {:block_embed, "video", &video/2}
    ]
  end

  defp tag(name), do: fn value, node -> if value == true, do: {name, [], [node]} end

  defp script("super", node), do: {"sup", [], [node]}
  defp script("sub", node), do: {"sub", [], [node]}
  defp script(_, _), do: nil

  defp size(value, node) when is_map_key(@sizes, value), do: span(node, "font-size", @sizes[value])
  defp size(_, _), do: nil
  defp font(value, node) when value in ~w(monospace serif), do: span(node, "font-family", value)
  defp font(_, _), do: nil

  # HTML escaping alone cannot delimit CSS declarations.
  defp color(property, value, node) when is_binary(value) and byte_size(value) <= 64 do
    if Regex.match?(~r"\A(?:#[a-f0-9]{3,4}|#[a-f0-9]{6}(?:[a-f0-9]{2})?|[a-z]+|(?:rgb|hsl)a?\([0-9.,% +/-]+\))\z"i, value) do
      span(node, property, value)
    end
  end

  defp color(_, _, _), do: nil
  defp span(node, property, value), do: {"span", [{"style", "#{property}: #{value};"}], [node]}

  # A single link is serialized once per nonempty line. Bound total copies
  # relative to the insert, with room for a long URL on short text.
  def limit_link(%{"link" => url} = attrs, [_, _ | _] = parts, bytes, registry) when is_binary(url) do
    copies = Enum.count(parts, &(&1 != ""))
    budget = @link_allowance + @link_bytes_per_text_byte * bytes

    if copies * byte_size(url) > budget and
         List.keyfind(registry.inline, "link", 0) == {"link", &link/3} do
      Map.delete(attrs, "link")
    else
      attrs
    end
  end

  def limit_link(attrs, _, _, _), do: attrs

  defp link(url, node, opts) do
    rules = Keyword.get_lazy(opts, :url_rules, fn -> URLPolicy.rules(opts) end)

    if URLPolicy.allowed?(url, :link, rules.link) do
      {"a", [{"href", url}, {"rel", "noopener noreferrer"}, {"target", "_blank"}], [node]}
    end
  end

  defp align(value, mode) when value in ~w(center right justify) do
    if mode == :class, do: "ql-align-#{value}", else: "text-align: #{value};"
  end

  defp align(_, _), do: nil
  defp direction("rtl", :class), do: "ql-direction-rtl"
  defp direction("rtl", :style), do: "direction: rtl;"
  defp direction(_, _), do: nil

  defp indent(value, mode) do
    depth = level(value)
    if depth > 0, do: if(mode == :class, do: "ql-indent-#{depth}", else: "padding-left: #{2 * depth}em;")
  end

  def level(n) when n in 1..8, do: n
  def level(<<n>>) when n in ?1..?8, do: n - ?0
  def level(_), do: 0

  defp header(value, {_, attrs, body}) do
    level = level(value)
    if level in 1..6, do: {"h#{level}", attrs, body}
  end

  defp quote_line(true, {_, attrs, body}), do: {"blockquote", attrs, body}
  defp quote_line(_, _), do: nil

  defp item(kind, {"li", attrs, body}) when kind in ~w(checked unchecked) do
    {"li", attrs ++ [{"data-list", kind}], body}
  end

  defp item(_, node), do: node
  defp list("ordered", items), do: {"ol", [], items}
  defp list(_, items), do: {"ul", [], items}

  defp code_block(language, lines) do
    text = Enum.flat_map(lines, fn {"p", [], body} -> body ++ ["\n"] end)
    {"pre", [{"data-language", language}], ["\n" | text]}
  end

  # Bind per-render rules only to built-ins, preserving custom renderers and their arity.
  def configure_media(registry, rules) do
    registry
    |> configure("image", &image/2, &image(&1, &2, rules.image))
    |> configure("video", &video/2, &video(&1, &2, rules.video))
  end

  defp configure(registry, name, default, configured) do
    case registry.embeds[name] do
      {scope, ^default} -> put_in(registry.embeds[name], {scope, configured})
      _ -> registry
    end
  end

  defp image(url, attrs, rule \\ true) do
    if URLPolicy.allowed?(url, :image, rule) do
      alt = if is_binary(attrs["alt"]), do: [{"alt", attrs["alt"]}], else: []
      dimensions = for name <- ~w(width height), value = attrs[name], dimension?(value), do: {name, to_string(value)}
      {"img", [{"src", url} | alt ++ dimensions], []}
    end
  end

  defp dimension?(n) when is_integer(n), do: n in 1..99_999
  defp dimension?(n) when is_binary(n) and byte_size(n) <= 5, do: Regex.match?(~r/\A[1-9][0-9]*\z/, n)
  defp dimension?(_), do: false

  defp video(url, _, rule \\ true), do: if(URLPolicy.allowed?(url, :video, rule), do: {"a", [{"href", url}], [url]})

  defp formula(value, _) when is_binary(value) and value != "", do: {"span", [], [value]}
  defp formula(_, _), do: nil
end
