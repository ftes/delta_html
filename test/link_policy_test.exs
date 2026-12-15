defmodule DeltaHtml.LinkPolicyTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  import DeltaHtml.Generators

  alias DeltaHtml.Document

  test "oversized URLs are omitted without truncating their destinations" do
    url = String.pad_trailing("https://example.org/", 8192, "a")

    for policy <- [true, &(&1.scheme == "https")] do
      assert link(url, policy) == url
      assert link(url <> "a", policy) == nil
    end

    for type <- ~w(image video) do
      assert DeltaHtml.to_html([%{"insert" => %{type => url}}], urls: true) =~ url
      assert DeltaHtml.to_html([%{"insert" => %{type => url <> "a"}}], urls: true) == ""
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
      url = prefix <> URI.encode_www_form(value)
      assert link(url, true) == url
      assert link(url, &(&1.scheme in ~w(http https mailto))) == url
    end
  end

  test "a URI predicate can exclude telephone and SMS links" do
    for scheme <- ~w(tel sms TEL SMS) do
      url = "#{scheme}:+1234567"
      assert link(url, true) == url
      assert link(url, link: &(&1.scheme in ~w(http https mailto))) == nil
    end
  end

  property "unrecognized, encoded and malformed schemes lose their wrapper" do
    check all(
            prefix <-
              member_of(["data:", "FTP:", "unknown:", "http%3A", "ℎttps:", "/relative/", "//", " https:", "h\ttps:"]),
            value <- text()
          ) do
      assert link(prefix <> value, true) == nil
    end
  end

  test "blocked schemes, missing destinations and non-string values follow the configured policy" do
    for url <- ["javascript:alert(1)", "not-a-url", "https://", "http:", "mailto:", "tel:", "sms:", %{}, []] do
      assert link(url, fn _ -> flunk("invalid URL reached predicate") end) == nil
    end
  end

  test "non-web schemes cannot include an authority" do
    for scheme <- ~w(mailto tel sms), host <- ["example.org", ""] do
      assert link("#{scheme}://#{host}/123", fn _ -> flunk("unexpected authority") end) == nil
    end
  end

  test "appending defaults cannot override a URL policy" do
    ops = [%{"insert" => "Call", "attributes" => %{"link" => "tel:123"}}]
    assert DeltaHtml.to_html(ops, urls: false, urls: true) == "<p>Call</p>"
  end

  test "a delegated link renderer honors the options passed by the plugin" do
    default = DeltaHtml.Registry.fetch!(DeltaHtml.Registry.new(), :inline, "link")
    plugin = {:inline, "link", fn url, node, opts -> default.(url, node, Keyword.put(opts, :urls, false)) end}
    ops = [%{"insert" => "x", "attributes" => %{"link" => "https://example.org"}}]
    assert DeltaHtml.to_html(ops, plugins: [plugin], urls: true) == "<p>x</p>"
  end

  test "disabling links preserves other formatting" do
    ops = [%{"insert" => "Call", "attributes" => %{"link" => "tel:123", "bold" => true}}]
    assert DeltaHtml.to_html(ops, urls: [link: false]) == "<p><strong>Call</strong></p>"
  end

  test "images stay disabled by default even when reusing a registry across renders" do
    registry = DeltaHtml.Registry.new()
    ops = Document.line(Document.embed(:image, "https://example.org/a"))

    assert DeltaHtml.to_html(ops, registry: registry, urls: [image: true]) =~ "<img"
    assert DeltaHtml.to_html(ops, registry: registry) == "<p></p>"
    assert DeltaHtml.to_html(ops) == "<p></p>"
  end

  property "global URL rules apply to links, images and videos alike" do
    check all(url <- url(), label <- text()) do
      for rule <- [true, ~r/example\.org/, &(&1.host == "example.org")] do
        assert_policy(url, label, rule, link: true, image: true, video: true)
      end

      for rule <- [false, ~r|^https://other|, &(&1.host == "other")] do
        assert_policy(url, label, rule, link: false, image: false, video: false)
      end
    end
  end

  property "per-type URL rules are independent and omitted rules keep their defaults" do
    check all(url <- url(), label <- text(), link <- boolean(), image <- boolean(), video <- boolean()) do
      rules = [link: link, image: if(image, do: ~r/example\.org/, else: false), video: fn _ -> video end]
      assert_policy(url, label, rules, link: link, image: image, video: video)
      assert_policy(url, label, [image: image], link: true, image: image, video: true)
      assert_policy(url, label, [], link: true, image: false, video: true)
    end
  end

  defp assert_policy(url, label, rules, link: link, image: image, video: video) do
    ops = [Document.text(label, bold: true, link: url), Document.embed(:image, url), Document.embed(:video, url)]
    anchor = {"a", [{"href", url}, {"rel", "noopener noreferrer"}, {"target", "_blank"}], [label]}
    strong = {"strong", [], [if(link, do: anchor, else: label)]}
    images = if image, do: [{"img", [{"src", url}], []}], else: []
    videos = if video, do: [{"a", [{"href", url}], [url]}], else: []

    tree = ops |> DeltaHtml.to_html(urls: rules) |> LazyHTML.from_fragment() |> LazyHTML.to_tree(sort_attributes: true)
    assert tree == [{"p", [], [strong | images]} | videos]
  end

  test "misconfigured rules fail before rendering" do
    for opts <- [[link_sanitization: :strict], [urls: :strict], [urls: [images: false]], [urls: [link: nil]]] do
      assert_raise ArgumentError, fn -> DeltaHtml.to_html([], opts) end
    end
  end

  defp link(url, policy) do
    [%{"insert" => "text", "attributes" => %{"link" => url}}]
    |> DeltaHtml.to_html(urls: policy)
    |> LazyHTML.from_fragment()
    |> LazyHTML.to_tree(sort_attributes: true)
    |> case do
      [{"p", [], ["text"]}] -> nil
      [{"p", [], [{"a", [{"href", href}, {"rel", "noopener noreferrer"}, {"target", "_blank"}], ["text"]}]}] -> href
    end
  end
end
