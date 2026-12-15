defmodule DeltaHtml.URLPolicy do
  @moduledoc false

  @defaults [image: false, video: true, link: true]
  @max_url_bytes 8192

  def validate!(opts) do
    if Keyword.has_key?(opts, :link_sanitization) do
      raise ArgumentError, "replace :link_sanitization with :urls"
    end

    case Keyword.get(opts, :urls, []) do
      rules when is_list(rules) ->
        rules |> Keyword.validate!(@defaults) |> Enum.each(fn {_, rule} -> validate_rule!(rule) end)

      rule ->
        validate_rule!(rule)
    end
  end

  defp validate_rule!(rule) when is_boolean(rule) or is_function(rule, 1) or is_struct(rule, Regex), do: :ok
  defp validate_rule!(_), do: raise(ArgumentError, "expected a boolean, regex or unary URI predicate")

  def allowed?(url, type, rules) when is_list(rules), do: allowed?(url, type, Keyword.get(rules, type, @defaults[type]))

  def allowed?(_, _, false), do: false

  def allowed?(url, type, rule) when is_binary(url) and byte_size(url) <= @max_url_bytes do
    with {:ok, uri} <- URI.new(url),
         true <- supported?(uri, type) do
      case rule do
        true -> true
        %Regex{} -> Regex.match?(rule, url)
        predicate -> predicate.(uri) == true
      end
    else
      _ -> false
    end
  end

  def allowed?(_, _, _), do: false

  defp supported?(%URI{scheme: scheme, host: host, port: port, userinfo: nil}, _) when scheme in ~w(http https),
    do: host not in [nil, ""] and port in 1..65_535

  defp supported?(%URI{scheme: scheme, host: nil, path: path}, :link) when scheme in ~w(mailto tel sms),
    do: path not in [nil, ""]

  defp supported?(_, _), do: false
end
