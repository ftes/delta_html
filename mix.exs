defmodule DeltaHtml.MixProject do
  use Mix.Project

  @version "0.5.0"
  @source_url "https://github.com/ftes/delta_html"
  @description """
  Convert Quill (Slab) Delta document format to HTML.
  """

  def project do
    [
      app: :delta_html,
      version: @version,
      description: @description,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      package: package(),
      deps: deps(),
      dialyzer: dialyzer(),
      name: "DeltaHtml",
      source_url: @source_url,
      docs: docs(),
      aliases: aliases()
    ]
  end

  def cli do
    [
      preferred_envs: [
        setup: :test,
        format: :test,
        lint: :test,
        check: :test,
        precommit: :test,
        credo: :test,
        dialyzer: :test
      ]
    ]
  end

  defp elixirc_paths(:dev), do: ["lib", "dev"]
  defp elixirc_paths(:test), do: ["lib", "dev", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      {:lazy_html, "~> 0.1.13"},
      {:nodejs, "~> 3.2", only: :test},
      {:stream_data, "~> 1.0", only: :test},
      {:ex_doc, "~> 0.34", only: [:dev, :test], runtime: false},
      {:styler, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end

  defp dialyzer do
    [
      plt_add_apps: [:mix, :ex_unit],
      plt_file: {:no_warn, "priv/plts/project.plt"}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url, "Changelog" => "https://hexdocs.pm/delta_html/#{@version}/changelog.html"},
      files: ~w(lib mix.exs README.md CHANGELOG.md LICENSE.md)
    ]
  end

  defp docs do
    [
      main: "readme",
      source_ref: "v#{@version}",
      source_url: @source_url,
      extra_section: "GUIDES",
      extras: [
        "README.md": [title: "Overview"],
        "docs/getting-started.md": [title: "Getting Started"],
        "docs/rendering-options.md": [title: "Rendering Options"],
        "docs/security-policy.md": [title: "Security Policy"],
        "docs/quill-parity.md": [title: "Quill Parity Notes"],
        "CHANGELOG.md": [title: "Changelog"]
      ],
      groups_for_extras: [
        "Getting Started": ["docs/getting-started.md"],
        Guides: [
          "docs/rendering-options.md",
          "docs/security-policy.md",
          "docs/quill-parity.md"
        ],
        Reference: ["CHANGELOG.md"]
      ]
    ]
  end

  defp aliases do
    [
      setup: ["deps.get", "quill.setup"],
      lint: [
        "format --check-formatted",
        "compile --warnings-as-errors",
        "credo --strict",
        "deps.unlock --check-unused",
        "docs --warnings-as-errors",
        # Compile only what Hex ships, using the already fetched, locked dependencies.
        "cmd rm -rf tmp/hex-package",
        "cmd mix hex.build --unpack --output tmp/hex-package",
        "cmd cp mix.lock tmp/hex-package/",
        "cmd --cd tmp/hex-package env MIX_ENV=prod MIX_DEPS_PATH=../../deps mix compile --warnings-as-errors",
        "dialyzer"
      ],
      check: ["lint", "test --warnings-as-errors"],
      precommit: ["check"]
    ]
  end
end
