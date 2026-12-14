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
  * `:inline` receives the format value and current text or element. A callback
    with three arguments also receives the render options (as used by `"link"`).
  * `:block` receives the format value and current line element. `"header"` and
    `"blockquote"` start with a paragraph. `"list"` receives an `<li>` with
    its nested lists already attached. `"paragraph"` receives `true` for plain lines.
  * `:group` receives the first value and consecutive line elements. Return a
    single enclosing element. `"code-block"` gets plain paragraphs, `"list"`
    gets the items for one list kind and depth. Other groups get formatted paragraphs.
  * `:attribute` receives the block attribute value and `:class` or `:style`.
    Return one class or CSS declaration, or `nil`. List depth is structural.

  The last registration replaces the previous renderer, including a built-in.
  Inline and block callbacks run in registration order and may return `nil`
  to leave the node alone. Unregistered embeds are skipped. For reusable
  configurations and delegating to a built-in, see `DeltaHtml.Registry`.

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
          | {:inline, String.t(), (term(), node_value(), keyword() -> node_value() | nil)}
          | {:block, String.t(), (term(), element() -> element() | nil)}
          | {:group, String.t(), (term(), [element()] -> element())}
          | {:attribute, String.t(), (term(), :class | :style -> String.t() | nil)}
end
