defmodule DeltaHtml.Plugins do
  @moduledoc """
  Register a renderer for a Quill embed or format by its Delta name. Registrations
  are local to one `DeltaHtml.to_html/2` call.

      iex> badge = fn label, _attrs -> if is_binary(label), do: {"span", [{"class", "badge"}], [label]} end
      iex> ops = [%{"insert" => %{"badge" => "A & B"}}]
      iex> DeltaHtml.to_html(ops, plugins: [{:embed, "badge", badge}])
      "<p><span class=\\"badge\\">A &amp; B</span></p>"

  * `:embed` receives the embed value and its attributes. Return text or a
    `LazyHTML.Tree` element. The usual inline formats apply to the result.
  * `:block_embed` has the same arguments but produces a standalone block.
    Either embed callback can return `nil` to skip the insert.
  * `:inline` receives the format value and the formatted text or embed node.
  * `:block` receives the format value and the paragraph node for a newline.
    Headers, quotes and lists take precedence over custom paragraph formats.

  Format callbacks run in registration order after built-in formatting. Return
  the updated node, or `nil` to leave it alone. For embeds, the last registration
  for a name wins, including over the default `"mention"` renderer.

  Plugins are trusted Elixir code. Strings are escaped as text, never inserted
  as raw HTML. Use fixed tag and attribute names and validate untrusted values,
  especially URLs and styles, before creating elements.
  """

  @type element :: LazyHTML.Tree.html_tag()
  @type node_value :: String.t() | element()
  @type registration ::
          {:embed, String.t(), (term(), map() -> node_value() | nil)}
          | {:block_embed, String.t(), (term(), map() -> element() | nil)}
          | {:inline, String.t(), (term(), node_value() -> node_value() | nil)}
          | {:block, String.t(), (term(), element() -> element() | nil)}

  @doc "Default quill-mention renderer. Returns the denotation character and ID as text."
  @spec mention(term(), map()) :: String.t() | nil
  def mention(%{"denotationChar" => prefix, "id" => id}, _attrs)
      when is_binary(prefix) and (is_integer(id) or (is_binary(id) and id != "")), do: "#{prefix}#{id}"

  def mention(_, _), do: nil

  @doc false
  def registry(plugins) do
    defaults = %{embeds: %{"mention" => {:embed, &mention/2}}, inline: [], block: []}

    Enum.reduce(plugins, defaults, fn
      {scope, name, fun}, registry when scope in [:embed, :block_embed] and is_binary(name) and is_function(fun, 2) ->
        put_in(registry, [:embeds, name], {scope, fun})

      {scope, name, fun}, registry when scope in [:inline, :block] and is_binary(name) and is_function(fun, 2) ->
        Map.update!(registry, scope, &(&1 ++ [{name, fun}]))

      _, _ ->
        raise ArgumentError, "expected a plugin {scope, name, function_of_arity_two}"
    end)
  end

  @doc false
  def format(node, attrs, formats) do
    for {name, fun} <- formats, Map.has_key?(attrs, name), reduce: node do
      current -> fun.(attrs[name], current) || current
    end
  end
end
