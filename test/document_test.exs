defmodule DeltaHtml.DocumentTest do
  use ExUnit.Case, async: true

  import DeltaHtml.Document

  doctest DeltaHtml.Document

  test "builders reject malformed inputs while allowing custom format values" do
    assert_raise ArgumentError, fn -> text("") end
    assert_raise ArgumentError, fn -> text("Hi", "bold") end
    assert_raise ArgumentError, fn -> embed(1, "url") end
    assert :ok = validate(line(text("Hi", bold: "yes")))
  end

  test "builders normalize keys without interpreting formats or payloads" do
    assert text("Hi", %{}) == %{"insert" => "Hi"}
    assert text("Hi", bold: true) == %{"insert" => "Hi", "attributes" => %{"bold" => true}}

    payload = %{"id" => 42}
    op = embed(:mention, payload, %{"color" => "custom", size: 12})
    assert op == %{"insert" => %{"mention" => payload}, "attributes" => %{"color" => "custom", "size" => 12}}
    assert op == embed("mention", payload, color: "custom", size: 12)
    assert validate([op, newline(header: 99)]) == :ok
  end

  test "lines put block attributes only on the newline" do
    bold = text("world", bold: true)
    assert line(bold) == [bold, newline()]
    assert line(["Hello ", bold], header: 2) == [text("Hello "), bold, newline(header: 2)]
    assert line("") == [newline()]
  end

  test "documents flatten nested fragments and preserve existing line endings" do
    doc = document([line("one"), [], [["two", [text("!\n")]]]])
    assert doc == %{"ops" => [text("one"), newline(), text("two"), text("!\n")]}
    assert validate(doc) == :ok
    assert document([]) == %{"ops" => [newline()]}
  end

  test "only a final video can replace the terminating newline by default" do
    video = embed(:video, "url")
    image = embed(:image, "url")
    assert document(video) == %{"ops" => [video]}
    assert validate([video]) == :ok
    assert validate([video, image]) == {:error, :missing_newline}
    assert document([video, image]) == %{"ops" => [video, image, newline()]}
    assert validate([]) == {:error, :missing_newline}
  end

  test "custom block names extend the default for both building and validation" do
    divider = embed(:divider, true)
    assert validate([divider]) == {:error, :missing_newline}

    for names <- [[:divider], ["divider"]], op <- [divider, embed(:video, "url")] do
      assert document(op, block_embeds: names) == %{"ops" => [op]}
      assert validate(%{"ops" => [op]}, block_embeds: names) == :ok
    end
  end

  test "validation expects a decoded document or operation list" do
    for input <- [nil, ~s({"ops":[]}), %{}, %{ops: []}, %{"ops" => %{}}, text("hi")] do
      assert validate(input) == {:error, :invalid_document}
    end
  end

  test "invalid operations take precedence over a missing newline" do
    for op <- [
          nil,
          %{insert: "x"},
          %{"insert" => ""},
          %{"insert" => 1},
          %{"insert" => ["x"]},
          %{"insert" => "x", "extra" => 1},
          %{"insert" => %{}},
          %{"insert" => %{image: "url"}},
          %{"insert" => %{"image" => "url", "video" => "url"}},
          %{"insert" => "x", "attributes" => nil},
          %{"insert" => "x", "attributes" => []},
          %{"insert" => "x", "attributes" => %{bold: true}}
        ] do
      assert validate(%{"ops" => [text("ok"), op, %{}]}) == {:error, {1, :invalid_operation}}
      assert validate([text("ok"), op, newline()]) == {:error, {1, :invalid_operation}}
    end
  end

  test "change operations are rejected even alongside an insert" do
    for change <- ["retain", "delete"], op <- [%{change => 1}, %{change => 1, "insert" => "x"}] do
      assert validate([op, newline()]) == {:error, {0, :invalid_operation}}
      assert_raise ArgumentError, fn -> document([line("ok"), [op]]) end
    end
  end
end
