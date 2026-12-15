defmodule DeltaHtml.LinkPolicyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import DeltaHtml.Generators

  test "oversized URLs are omitted without truncating their destinations" do
    url = String.pad_trailing("https://example.org/", 8192, "a")

    for policy <- [:quill, :strict] do
      assert link(url, policy) == url
      assert link(url <> "a", policy) == nil
    end

    for type <- ~w(image video) do
      assert DeltaHtml.to_html([%{"insert" => %{type => url}}]) =~ url
      assert DeltaHtml.to_html([%{"insert" => %{type => url <> "a"}}]) == ""
    end
  end

  test "the repetition budget includes its boundary and counts URL bytes before escaping" do
    # Two copies share 8,192 + 32 * 4 bytes.
    url = String.pad_trailing("https://example.org/", 4160, "&")
    op = fn href -> [%{"insert" => "x\ny\n", "attributes" => %{"link" => href}}] end
    html = DeltaHtml.to_html(op.(url))
    assert length(:binary.matches(html, "<a ")) == 2
    assert html =~ "&amp;"
    assert DeltaHtml.to_html(op.(url <> "a")) == "<p>x</p><p>y</p>"
  end

  test "a repeated destination cannot overwhelm short lines, but text and formatting survive" do
    url = String.pad_trailing("https://example.org/", 1024, "a")
    attrs = %{"link" => url, "bold" => true}

    for separator <- ["\n", "\r", "\r\n"] do
      op = %{"insert" => String.duplicate("x" <> separator, 100), "attributes" => attrs}
      assert DeltaHtml.to_html([op]) == String.duplicate("<p><strong>x</strong></p>", 100)

      plugin = {:inline, "link", fn ^url, _ -> "custom" end}
      assert DeltaHtml.to_html([op], plugins: [plugin]) =~ "<strong>custom</strong>"
    end

    # Blank lines don't generate anchors.
    sparse = "a" <> String.duplicate("\n", 100) <> "b"
    html = DeltaHtml.to_html([%{"insert" => sparse, "attributes" => attrs}])
    assert length(:binary.matches(html, url)) == 2
  end

  property "allowed links survive serialization as one attribute under both policies" do
    check all(
            prefix <- member_of(["HTTP://example.org/", "https://example.org/?q=", "mailto:a@example.org?body="]),
            value <- text()
          ) do
      url = prefix <> value
      assert link(url, :strict) == url
      assert link(url, :quill) == url
    end
  end

  property "only Quill mode keeps telephone and SMS links" do
    check all(scheme <- member_of(~w(tel sms TEL SMS)), number <- integer(1..9_999_999)) do
      url = "#{scheme}:+#{number}"
      assert link(url, :quill) == url
      assert link(url, :strict) == nil
    end
  end

  property "unrecognized, encoded and malformed schemes fall back or lose their wrapper" do
    check all(
            prefix <-
              member_of(["data:", "FTP:", "unknown:", "http%3A", "ℎttps:", "/relative/", "//", " https:", "h\ttps:"]),
            value <- text()
          ) do
      assert link(prefix <> value, :quill) == "about:blank"
      assert link(prefix <> value, :strict) == nil
    end
  end

  test "blocked schemes, missing destinations and non-string values follow the configured policy" do
    for url <- ["javascript:alert(1)", "not-a-url", "https://", "http:", "mailto:", "tel:", "sms:", %{}, []] do
      assert link(url, :quill) == "about:blank"
      assert link(url, :strict) == nil
    end
  end

  test "appending defaults cannot override strict link sanitization" do
    ops = [%{"insert" => "Call", "attributes" => %{"link" => "tel:123"}}]
    assert DeltaHtml.to_html(ops, link_sanitization: :strict, link_sanitization: :quill) == "<p>Call</p>"
  end

  test "strict mode preserves other formatting when dropping a link" do
    ops = [%{"insert" => "Call", "attributes" => %{"link" => "tel:123", "bold" => true}}]
    assert DeltaHtml.to_html(ops, link_sanitization: :strict) == "<p><strong>Call</strong></p>"
  end

  defp link(url, policy) do
    [%{"insert" => "text", "attributes" => %{"link" => url}}]
    |> DeltaHtml.to_html(link_sanitization: policy)
    |> LazyHTML.from_fragment()
    |> LazyHTML.to_tree(sort_attributes: true)
    |> case do
      [{"p", [], ["text"]}] -> nil
      [{"p", [], [{"a", [{"href", href}, {"rel", "noopener noreferrer"}, {"target", "_blank"}], ["text"]}]}] -> href
    end
  end
end
