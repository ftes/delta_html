defmodule DeltaHtml.Document do
  @moduledoc """
  Builds and validates Quill documents using string-keyed maps.

  Attributes accept keywords or maps. Atom keys become strings; values are
  kept as supplied. Formats and embed names need not be registered.

      iex> import DeltaHtml.Document
      iex> document([line("Title", header: 1), text("Hello", bold: true)]) |> DeltaHtml.to_html()
      "<h1>Title</h1><p><strong>Hello</strong></p>"
  """

  @type attrs :: keyword() | %{optional(atom() | String.t()) => term()}
  @typedoc ~S|An `"insert"` (nonempty text or a single-key embed) and optional `"attributes"` map.|
  @type operation :: %{String.t() => term()}
  @type content :: String.t() | operation() | [content()]
  @type option :: {:block_embeds, [atom() | String.t()]}
  @typedoc ~S|A Quill document: `%{"ops" => [operation, ...]}`.|
  @type t :: %{String.t() => [operation()]}
  @type error :: :invalid_document | :missing_newline | {non_neg_integer(), :invalid_operation}

  @doc "Builds a nonempty text insert."
  @spec text(String.t(), attrs()) :: operation()
  def text(value, attrs \\ [])
  def text(value, attrs) when is_binary(value) and value != "", do: insert(value, attrs)
  def text(_, _), do: raise(ArgumentError, "expected nonempty text")

  @doc """
  Builds an embed insert. Atom and string names work for both built-in and
  custom embeds. Only the name and attribute keys are converted to strings.

      iex> DeltaHtml.Document.embed(:formula, "x^2")
      %{"insert" => %{"formula" => "x^2"}}
  """
  @spec embed(atom() | String.t(), term(), attrs()) :: operation()
  def embed(name, value, attrs \\ []), do: insert(%{key(name) => value}, attrs)

  @doc "Builds a newline insert with optional block formatting."
  @spec newline(attrs()) :: operation()
  def newline(attrs \\ []), do: text("\n", attrs)

  @doc """
  Appends a newline carrying the line's block formatting. Returns a flat
  list of inserts. Use `line("")` for a blank line.

      iex> import DeltaHtml.Document
      iex> line(["Hello ", text("world", bold: true)], header: 2)
      [
        %{"insert" => "Hello "},
        %{"insert" => "world", "attributes" => %{"bold" => true}},
        %{"insert" => "\\n", "attributes" => %{"header" => 2}}
      ]
  """
  @spec line(content(), attrs()) :: [operation()]
  def line(content, attrs \\ []), do: operations(content) ++ [newline(attrs)]

  @doc """
  Flattens text, inserts and lines into a document. Adds a newline unless
  the last insert ends in one or is a block embed. Use `block_embeds: [:divider]`
  to recognize additional block embeds alongside `"video"`.
  Raises `ArgumentError` for invalid operations.

      iex> DeltaHtml.Document.document("Hello")
      %{"ops" => [%{"insert" => "Hello"}, %{"insert" => "\\n"}]}
  """
  @spec document(content(), [option()]) :: t()
  def document(content, opts \\ []) do
    ops = operations(content)
    %{"ops" => if(terminated?(List.last(ops), opts), do: ops, else: ops ++ [newline()])}
  end

  @doc """
  Checks the structure and ending of a decoded document or operation list.
  Each operation must insert nonempty text or a single-key embed. Attribute
  keys must be strings. Format values and embed payloads are not checked.

  Reports the first invalid operation by zero-based index. Accepts the same
  `:block_embeds` option as `document/2`.

      iex> DeltaHtml.Document.validate([%{"insert" => "Hello"}])
      {:error, :missing_newline}
      iex> DeltaHtml.Document.validate([%{"retain" => 1}])
      {:error, {0, :invalid_operation}}
  """
  @spec validate(term(), [option()]) :: :ok | {:error, error()}
  def validate(input, opts \\ [])
  def validate(%{"ops" => ops}, opts) when is_list(ops), do: validate(ops, opts)

  def validate(ops, opts) when is_list(ops) do
    case Enum.find_index(ops, &(not operation?(&1))) do
      nil -> if terminated?(List.last(ops), opts), do: :ok, else: {:error, :missing_newline}
      index -> {:error, {index, :invalid_operation}}
    end
  end

  def validate(_, _), do: {:error, :invalid_document}

  defp insert(value, attrs) do
    if !((is_map(attrs) and not is_struct(attrs)) or Keyword.keyword?(attrs)) do
      raise ArgumentError, "expected attributes as a keyword list or map"
    end

    case Map.new(attrs, fn {name, value} -> {key(name), value} end) do
      attrs when map_size(attrs) == 0 -> %{"insert" => value}
      attrs -> %{"insert" => value, "attributes" => attrs}
    end
  end

  defp key(name) when is_atom(name), do: Atom.to_string(name)
  defp key(name) when is_binary(name), do: name
  defp key(_), do: raise(ArgumentError, "expected an atom or string key")

  defp operations(content) when is_list(content), do: Enum.flat_map(content, &operations/1)
  defp operations(""), do: []
  defp operations(value) when is_binary(value), do: [text(value)]

  defp operations(op) do
    if operation?(op), do: [op], else: raise(ArgumentError, "expected text or an insert operation")
  end

  defp operation?(%{"insert" => value} = op) when map_size(op) == 1, do: insert?(value)

  defp operation?(%{"insert" => value, "attributes" => attrs} = op) when map_size(op) == 2,
    do: insert?(value) and string_map?(attrs)

  defp operation?(_), do: false

  defp insert?(text) when is_binary(text), do: text != ""
  defp insert?(embed) when is_map(embed) and map_size(embed) == 1, do: string_map?(embed)
  defp insert?(_), do: false

  defp string_map?(map), do: is_map(map) and Enum.all?(Map.keys(map), &is_binary/1)

  defp terminated?(nil, _opts), do: false
  defp terminated?(%{"insert" => text}, _opts) when is_binary(text), do: String.ends_with?(text, "\n")

  defp terminated?(%{"insert" => embed}, opts) do
    [name] = Map.keys(embed)
    name == "video" or Enum.any?(Keyword.get(opts, :block_embeds, []), &(key(&1) == name))
  end
end
