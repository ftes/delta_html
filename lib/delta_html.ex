defmodule DeltaHtml do
  @moduledoc """
  Renders Quill [Delta](https://quilljs.com/docs/delta) documents as HTML.

  Pass the full document from `quill.getContents()` to `to_html/2`.
  See [Formats and embeds](formats.html) for built-ins and
  [Customize the HTML](rendering-options.html) for plugins.

  Use `DeltaHtml.Document` to build or validate a document in Elixir.
  """

  alias DeltaHtml.Formats
  alias DeltaHtml.Plugins
  alias DeltaHtml.Registry
  alias DeltaHtml.URLPolicy

  @type url_rule :: boolean() | Regex.t() | (URI.t() -> boolean())
  @type url_policy :: url_rule() | [image: url_rule(), video: url_rule(), link: url_rule()]

  @type option ::
          {:preserve_whitespace, boolean()}
          | {:quill_css, boolean()}
          | {:urls, url_policy()}
          | {:registry, Registry.t()}
          | {:plugins, [Plugins.registration()]}

  @doc """
  Returns an HTML fragment as a string.

  Accepts a string-keyed `%{"ops" => [...]}` map, its list of insert operations,
  or either encoded as JSON. Pass the whole document, including unchanged text.

  Each newline supplies the block formatting for the line it ends.
  Rendering tolerates a missing final newline and wraps trailing text in a
  paragraph. Unknown formats leave the content intact; unknown embeds are skipped.

  Raises `ArgumentError` for `retain`, `delete`, missing inserts or an invalid
  document shape. Invalid JSON raises `JSON.DecodeError`. To check the structure
  before rendering, pass decoded input to `DeltaHtml.Document.validate/1`.

  ## Options

    * `:preserve_whitespace` - Wrap the output in a div with `white-space: pre-wrap`.
      Defaults to `false`.
    * `:quill_css` - Use Quill classes for alignment, direction and indentation.
      Supply the stylesheet and `.ql-editor` wrapper. Defaults to `false`.
    * `:registry` - A reusable `DeltaHtml.Registry`. Defaults to the built-in renderers.
    * `:plugins` - Per-call registrations applied on top of the registry. See `DeltaHtml.Plugins`.
    * `:urls` - Controls built-in links and media. Defaults to
      `[image: false, video: true, link: true]`. Set a boolean, a predicate on
      `URI` structs or a regex on the original URL globally or per type.
      A global rule replaces all three defaults, including the image rule.
      See [Render untrusted content](security-policy.html).

  ## Examples

      iex> DeltaHtml.to_html(%{"ops" => [%{"insert" => "Tea & coffee\\n"}]})
      "<p>Tea &amp; coffee</p>"

      iex> DeltaHtml.to_html([%{"insert" => "a   b\\n"}], preserve_whitespace: true)
      "<div style=\\"white-space: pre-wrap;\\"><p>a   b</p></div>"
  """
  @spec to_html(String.t() | map() | [map()], [option()]) :: String.t()
  def to_html(delta, opts \\ []) do
    URLPolicy.validate!(opts)
    registry = Keyword.get_lazy(opts, :registry, &Registry.new/0)
    registry = Registry.register(registry, Keyword.get(opts, :plugins, []))
    registry = Formats.configure_media(registry, Keyword.get(opts, :urls, []))
    opts = Keyword.put(opts, :registry, registry)

    delta
    |> ops()
    |> Enum.flat_map(&normalize(&1, registry))
    |> build_lines(opts)
    |> render_blocks(registry, [])
    |> maybe_preserve_whitespace(opts[:preserve_whitespace])
    |> LazyHTML.Tree.to_html()
  end

  defp ops(json) when is_binary(json), do: document_ops(JSON.decode!(json))
  defp ops(document), do: document_ops(document)

  defp document_ops(%{"ops" => ops}) when is_list(ops), do: ops
  defp document_ops(ops) when is_list(ops), do: ops
  defp document_ops(_), do: raise(ArgumentError, "expected a list of operations or a Delta document")

  # Only newlines carry block formatting, even when they share an op with text.
  defp normalize(%{"insert" => insert} = op, registry)
       when not is_map_key(op, "retain") and not is_map_key(op, "delete") do
    attrs = if is_map(op["attributes"]), do: op["attributes"], else: %{}
    normalize(insert, attrs, registry)
  end

  defp normalize(_, _), do: raise(ArgumentError, "expected a document Delta with insert operations")

  defp normalize(text, attrs, registry) when is_binary(text) do
    parts = String.split(text, ["\r\n", "\r", "\n"])
    attrs = Formats.limit_link(attrs, parts, byte_size(text), registry)

    parts
    |> Enum.intersperse(:newline)
    |> Enum.reject(&(&1 == ""))
    |> Enum.map(&{&1, attrs})
  end

  defp normalize(embed, attrs, registry) when is_map(embed) and map_size(embed) == 1 do
    [{name, value}] = Map.to_list(embed)

    with {scope, fun} <- Map.get(registry.embeds, name),
         node when node not in [nil, ""] <- fun.(value, attrs) do
      case scope do
        :embed -> [{:embed, node, attrs}]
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
          {[node | flush_line(blocks, line, opts)], []}

        token, {blocks, line} ->
          {blocks, [token | line]}
      end)

    blocks |> flush_line(pending, opts) |> Enum.reverse()
  end

  defp flush_line(blocks, [], _), do: blocks
  defp flush_line(blocks, line, opts), do: [block(Enum.reverse(line), %{}, opts) | blocks]

  # Delay inline rendering until we know whether the line is plain code.
  defp block(line, attrs, opts) do
    case attrs["code-block"] do
      true -> code_line(line, "plain")
      lang when is_binary(lang) and lang != "" -> code_line(line, lang)
      _ -> rich_line(Enum.map(line, &inline(&1, opts)), attrs, opts)
    end
  end

  defp code_line(line, language) do
    text = for {text, _} <- line, do: text
    {:group, "code-block", language, {"p", [], text}}
  end

  defp rich_line(body, attrs, opts) do
    registry = opts[:registry]
    kind = attrs["list"]

    cond do
      Formats.level(attrs["header"]) in 1..6 ->
        render_line("header", attrs["header"], body, attrs, opts)

      attrs["blockquote"] == true ->
        render_line("blockquote", true, body, attrs, opts)

      kind in ~w(ordered bullet checked unchecked) ->
        classes = if opts[:quill_css], do: line_attrs(attrs, opts, "indent"), else: []
        {:item, Formats.level(attrs["indent"]), kind, classes, body}

      group = Enum.find(registry.group, fn {name, _} -> name not in ["list", "code-block"] and attrs[name] end) ->
        {name, _} = group
        {:group, name, attrs[name], {"p", line_attrs(attrs, opts), body}}

      true ->
        render_line("paragraph", true, body, attrs, opts)
    end
  end

  defp render_line(name, value, body, attrs, opts) do
    paragraph = {"p", line_attrs(attrs, opts), body}

    # Read only registered keys. Updating the shared map can rehash unknown keys on every line.
    Enum.reduce(opts[:registry].block, paragraph, fn
      {^name, render}, node -> render.(value, node) || node
      {key, _}, node when key in ~w(list paragraph header blockquote) -> node
      {key, render}, node when is_map_key(attrs, key) -> render.(attrs[key], node) || node
      _, node -> node
    end)
  end

  defp line_attrs(attrs, opts, except \\ nil) do
    mode = if opts[:quill_css], do: :class, else: :style

    parts =
      for {name, fun} <- opts[:registry].attribute,
          name != except,
          Map.has_key?(attrs, name),
          part = fun.(attrs[name], mode),
          do: part

    if parts == [], do: [], else: [{Atom.to_string(mode), Enum.join(parts, " ")}]
  end

  defp render_blocks([], _, html), do: Enum.reverse(html)

  defp render_blocks([{:item, _, _, _, _} | _] = blocks, registry, html) do
    {nodes, rest} = lists(blocks, 0, [], registry)
    render_blocks(rest, registry, Enum.reverse(nodes, html))
  end

  defp render_blocks([{:group, name, value, _} | _] = blocks, registry, html) do
    {lines, rest} = Enum.split_while(blocks, &match?({:group, ^name, _, _}, &1))
    render = Registry.fetch!(registry, :group, name)
    node = render.(value, Enum.map(lines, &elem(&1, 3)))
    render_blocks(rest, registry, [node | html])
  end

  defp render_blocks([node | rest], registry, html), do: render_blocks(rest, registry, [node | html])

  # Consume this level and its descendants. On a depth jump, synthesize
  # an empty parent of the incoming kind without consuming the actual item.
  defp lists([{:item, depth, kind, attrs, body} | tail] = blocks, level, acc, registry) when depth >= level do
    {attrs, body, rest} = if depth == level, do: {attrs, body, tail}, else: {[], [], blocks}
    {nested, rest} = lists(rest, level + 1, [], registry)
    node = {"li", attrs, body ++ nested}
    item = if depth == level, do: Registry.fetch!(registry, :block, "list").(kind, node) || node, else: node

    # Keep the kind until the level closes: three kinds render as ul.
    acc =
      case acc do
        [{^kind, items} | prev] -> [{kind, [item | items]} | prev]
        _ -> [{kind, [item]} | acc]
      end

    lists(rest, level, acc, registry)
  end

  defp lists(rest, _, acc, registry) do
    render = Registry.fetch!(registry, :group, "list")

    nodes =
      Enum.reduce(acc, [], fn {kind, items}, nodes ->
        [render.(kind, Enum.reverse(items)) | nodes]
      end)

    {nodes, rest}
  end

  defp inline({:embed, node, attrs}, opts), do: inline({node, attrs}, opts)
  defp inline({node, attrs}, _) when map_size(attrs) == 0, do: node

  defp inline({node, attrs}, opts) do
    for {name, fun} <- opts[:registry].inline, Map.has_key?(attrs, name), reduce: node do
      current ->
        result = if is_function(fun, 3), do: fun.(attrs[name], current, opts), else: fun.(attrs[name], current)
        result || current
    end
  end

  defp maybe_preserve_whitespace(html, true), do: [{"div", [{"style", "white-space: pre-wrap;"}], html}]
  defp maybe_preserve_whitespace(html, _), do: html
end
