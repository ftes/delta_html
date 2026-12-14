defmodule DeltaHtml do
  @moduledoc """
  Convert a Quill [Delta](https://quilljs.com/docs/delta) document to HTML.

  Use `to_html/2` to render rich text for web pages and emails.
  See the [README](readme.html) for usage, feature support, and alternatives.
  """

  alias DeltaHtml.Plugins

  @type option ::
          {:preserve_whitespace, boolean()}
          | {:quill_css, boolean()}
          | {:link_sanitization, :quill | :strict}
          | {:plugins, [Plugins.registration()]}

  @doc """
  Renders a list of insert operations, a map with an `"ops"` list, or either encoded as JSON.

  A newline ends a block and supplies its formatting. A final unterminated line
  becomes a paragraph. Unsupported embeds and invalid formatting are ignored.
  Raises `ArgumentError` for a change set or an invalid document shape.

  ## Options

    * `:preserve_whitespace` - Wrap the output in a div with `white-space: pre-wrap`.
      Defaults to `false`.
    * `:quill_css` - Use Quill classes instead of inline styles for block formatting.
      Defaults to `false`.
    * `:plugins` - Per-call custom embed and format callbacks. See `DeltaHtml.Plugins`.
    * `:link_sanitization` - `:quill` (default) accepts explicit HTTP, HTTPS, mailto,
      tel and SMS links and falls back to `about:blank`. `:strict` accepts only
      HTTP, HTTPS and mailto and drops the wrapper otherwise.
      See [Security policy](security-policy.html).

  ## Examples

      iex> DeltaHtml.to_html([%{"insert" => "word\\n"}])
      "<p>word</p>"

      iex> DeltaHtml.to_html([%{"insert" => "word\\n"}], preserve_whitespace: true)
      "<div style=\\"white-space: pre-wrap;\\"><p>word</p></div>"
  """
  @spec to_html(String.t() | map() | [map()], [option()]) :: String.t()
  def to_html(delta, opts \\ []) do
    plugins = Plugins.registry(Keyword.get(opts, :plugins, []))
    opts = Keyword.put(opts, :plugins, plugins)

    delta
    |> ops()
    |> Enum.flat_map(&normalize(&1, plugins))
    |> build_lines(opts)
    |> render_blocks([])
    |> maybe_preserve_whitespace(opts[:preserve_whitespace])
    |> LazyHTML.Tree.to_html()
  end

  defp ops(json) when is_binary(json), do: document_ops(JSON.decode!(json))
  defp ops(document), do: document_ops(document)

  defp document_ops(%{"ops" => ops}) when is_list(ops), do: ops
  defp document_ops(ops) when is_list(ops), do: ops
  defp document_ops(_), do: raise(ArgumentError, "expected a list of operations or a Delta document")

  # Only newlines carry block formatting, even when they share an op with text.
  defp normalize(%{"insert" => insert} = op, plugins)
       when not is_map_key(op, "retain") and not is_map_key(op, "delete") do
    attrs = if is_map(op["attributes"]), do: op["attributes"], else: %{}
    normalize(insert, attrs, plugins)
  end

  defp normalize(_, _), do: raise(ArgumentError, "expected a document Delta with insert operations")

  defp normalize(text, attrs, _) when is_binary(text) do
    text
    |> String.split(["\r\n", "\r", "\n"])
    |> Enum.intersperse(:newline)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(&{&1, attrs})
  end

  defp normalize(embed, attrs, plugins) when is_map(embed) and map_size(embed) == 1 do
    [{name, value}] = Map.to_list(embed)

    with {scope, fun} <- Map.get(plugins.embeds, name),
         node when node not in [nil, ""] <- fun.(value, attrs) do
      case scope do
        :embed -> [{node, attrs}]
        :block_embed -> [{:block, node}]
      end
    else
      _ -> []
    end
  end

  defp normalize(%{}, _, _), do: []
  defp normalize(_, _, _), do: raise(ArgumentError, "expected an insert string or embed")

  defp build_lines(tokens, opts) do
    {blocks, pending} =
      Enum.reduce(tokens, {[], []}, fn
        {:newline, attrs}, {blocks, line} ->
          {[block(Enum.reverse(line), attrs, opts) | blocks], []}

        {:block, node}, {blocks, line} ->
          {[node | flush_line(blocks, line)], []}

        {node, attrs}, {blocks, line} ->
          {blocks, [inline(node, attrs, opts) | line]}
      end)

    blocks |> flush_line(pending) |> Enum.reverse()
  end

  defp flush_line(blocks, []), do: blocks
  defp flush_line(blocks, line), do: [{"p", [], Enum.reverse(line)} | blocks]

  defp block(body, attrs, opts) do
    depth = level(attrs["indent"])
    header = level(attrs["header"])
    kind = attrs["list"]

    cond do
      header in 1..6 -> {"h#{header}", line_attrs(attrs, depth, opts), body}
      attrs["blockquote"] == true -> {"blockquote", line_attrs(attrs, depth, opts), body}
      kind in ~w(ordered bullet checked unchecked) -> {:item, depth, kind, item_attrs(attrs, kind, opts), body}
      true -> Plugins.format({"p", line_attrs(attrs, depth, opts), body}, attrs, opts[:plugins].block)
    end
  end

  defp level(n) when n in 1..8, do: n
  defp level(<<n>>) when n in ?1..?8, do: n - ?0
  defp level(_), do: 0

  defp line_attrs(attrs, depth, opts) do
    align = if attrs["align"] in ~w(center right justify), do: attrs["align"]
    rtl = attrs["direction"] == "rtl"

    if opts[:quill_css] do
      attribute("class", [
        if(align, do: "ql-align-#{align}"),
        if(rtl, do: "ql-direction-rtl"),
        if(depth > 0, do: "ql-indent-#{depth}")
      ])
    else
      attribute("style", [
        if(align, do: "text-align: #{align};"),
        if(depth > 0, do: "padding-left: #{2 * depth}em;"),
        if(rtl, do: "direction: rtl;")
      ])
    end
  end

  defp attribute(name, parts) do
    case Enum.reject(parts, &is_nil/1) do
      [] -> []
      values -> [{name, Enum.join(values, " ")}]
    end
  end

  defp item_attrs(attrs, kind, opts) do
    classes = if opts[:quill_css], do: line_attrs(attrs, 0, opts), else: []
    if kind in ~w(checked unchecked), do: classes ++ [{"data-list", kind}], else: classes
  end

  defp render_blocks([], html), do: Enum.reverse(html)

  defp render_blocks([{:item, _, _, _, _} | _] = blocks, html) do
    {nodes, rest} = lists(blocks, 0, [])
    render_blocks(rest, Enum.reverse(nodes, html))
  end

  defp render_blocks([node | rest], html), do: render_blocks(rest, [node | html])

  # Consume this level and its descendants. On a depth jump, synthesize
  # an empty parent of the incoming kind without consuming the actual item.
  defp lists([{:item, depth, kind, attrs, body} | tail] = blocks, level, acc) when depth >= level do
    {attrs, body, rest} = if depth == level, do: {attrs, body, tail}, else: {[], [], blocks}
    {nested, rest} = lists(rest, level + 1, [])
    item = {"li", attrs, body ++ nested}

    # Keep the kind until the level closes: three kinds render as ul.
    acc =
      case acc do
        [{^kind, items} | prev] -> [{kind, [item | items]} | prev]
        _ -> [{kind, [item]} | acc]
      end

    lists(rest, level, acc)
  end

  defp lists(rest, _, acc) do
    nodes =
      Enum.reduce(acc, [], fn {kind, items}, nodes ->
        tag = if kind == "ordered", do: "ol", else: "ul"
        [{tag, [], Enum.reverse(items)} | nodes]
      end)

    {nodes, rest}
  end

  # Apply wrappers from innermost to outermost, independent of JSON key order.
  @formats ~w(script link size font background color code strike bold italic underline)
  @tags %{"code" => "code", "strike" => "s", "bold" => "strong", "italic" => "em", "underline" => "u"}
  @sizes %{"small" => "0.75em", "large" => "1.5em", "huge" => "2.5em"}

  defp inline(node, attrs, _) when map_size(attrs) == 0, do: node

  defp inline(node, attrs, opts) do
    formatted =
      for key <- @formats, Map.has_key?(attrs, key), reduce: node do
        current -> wrap(current, key, attrs[key], opts)
      end

    Plugins.format(formatted, attrs, opts[:plugins].inline)
  end

  defp wrap(node, key, true, _) when is_map_key(@tags, key), do: {@tags[key], [], [node]}
  defp wrap(node, "script", "super", _), do: {"sup", [], [node]}
  defp wrap(node, "script", "sub", _), do: {"sub", [], [node]}
  defp wrap(node, "size", size, _) when is_map_key(@sizes, size), do: span(node, "font-size", @sizes[size])
  defp wrap(node, "font", font, _) when font in ~w(monospace serif), do: span(node, "font-family", font)

  defp wrap(node, key, value, _) when key in ~w(color background) and is_binary(value) do
    if color?(value) do
      property = if key == "color", do: "color", else: "background-color"
      span(node, property, value)
    else
      node
    end
  end

  defp wrap(node, "link", href, opts) do
    case sanitize_link(href, opts[:link_sanitization]) do
      nil -> node
      url -> {"a", [{"href", url}, {"rel", "noopener noreferrer"}, {"target", "_blank"}], [node]}
    end
  end

  defp wrap(node, _, _, _), do: node

  defp span(node, property, value), do: {"span", [{"style", "#{property}: #{value};"}], [node]}

  # Allow a single color token. HTML attribute escaping alone cannot delimit CSS declarations.
  defp color?(value) do
    byte_size(value) <= 64 and
      Regex.match?(~r"\A(?:#[a-f0-9]{3,4}|#[a-f0-9]{6}(?:[a-f0-9]{2})?|[a-z]+|(?:rgb|hsl)a?\([0-9.,% +/-]+\))\z"i, value)
  end

  defp sanitize_link("", _), do: nil

  defp sanitize_link(url, mode) do
    cond do
      is_binary(url) and Regex.match?(~r"\A(?:https?://[^\s/?#]|mailto:\S)"i, url) -> url
      mode == :strict -> nil
      is_binary(url) and Regex.match?(~r"\A(?:tel|sms):\S"i, url) -> url
      true -> "about:blank"
    end
  end

  defp maybe_preserve_whitespace(html, true), do: [{"div", [{"style", "white-space: pre-wrap;"}], html}]
  defp maybe_preserve_whitespace(html, _), do: html
end
