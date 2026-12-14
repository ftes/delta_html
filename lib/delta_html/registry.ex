defmodule DeltaHtml.Registry do
  @moduledoc """
  A reusable, immutable set of renderers. Like Quill's registry, it associates
  names in the Delta with formats and embeds. Registration returns a new
  registry; it never changes another editor's output.

      iex> alias DeltaHtml.Registry
      iex> bold = fn true, node -> {"b", [], [node]} end
      iex> registry = Registry.register(Registry.new(), {:inline, "bold", bold})
      iex> ops = [%{"insert" => "Hi", "attributes" => %{"bold" => true}}]
      iex> DeltaHtml.to_html(ops, registry: registry)
      "<p><b>Hi</b></p>"
      iex> DeltaHtml.to_html(ops)
      "<p><strong>Hi</strong></p>"

  Use `fetch!/3` to delegate to the previous renderer when extending a format.
  See `DeltaHtml.Plugins` for callback signatures.
  """

  alias DeltaHtml.Formats
  alias DeltaHtml.Plugins

  defstruct inline: [], block: [], group: [], attribute: [], embeds: %{}
  @typep formats :: [{String.t(), function()}]
  @type t :: %__MODULE__{
          inline: formats(),
          block: formats(),
          group: formats(),
          attribute: formats(),
          embeds: %{String.t() => {:embed | :block_embed, function()}}
        }

  @doc "Returns the built-in renderers."
  @spec new() :: t()
  def new, do: register(%__MODULE__{}, Formats.defaults())

  @doc """
  Registers a single renderer or a list. The last registration for a scope
  and name wins, retaining its position. Both embed scopes share one namespace.
  """
  @spec register(t(), Plugins.registration() | [Plugins.registration()]) :: t()
  def register(registry, registrations) when is_list(registrations) do
    Enum.reduce(registrations, registry, &register(&2, &1))
  end

  def register(registry, {scope, name, fun})
      when scope in [:embed, :block_embed] and is_binary(name) and is_function(fun, 2) do
    put_in(registry.embeds[name], {scope, fun})
  end

  def register(registry, {scope, name, fun})
      when scope in [:inline, :block, :group, :attribute] and is_binary(name) and
             (is_function(fun, 2) or (scope == :inline and is_function(fun, 3))) do
    Map.update!(registry, scope, &List.keystore(&1, name, 0, {name, fun}))
  end

  def register(_, _), do: raise(ArgumentError, "expected a renderer {scope, name, callback}")

  @doc "Returns the registered callback, or raises `KeyError` if absent."
  @spec fetch!(t(), atom(), String.t()) :: function()
  def fetch!(registry, scope, name) when scope in [:embed, :block_embed] do
    case registry.embeds[name] do
      {^scope, fun} -> fun
      _ -> raise KeyError, key: {scope, name}, term: registry
    end
  end

  def fetch!(registry, scope, name) do
    case List.keyfind(Map.fetch!(registry, scope), name, 0) do
      {^name, fun} -> fun
      _ -> raise KeyError, key: {scope, name}, term: registry
    end
  end
end
