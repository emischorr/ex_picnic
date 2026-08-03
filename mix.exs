defmodule Picnic.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/emischorr/ex_picnic"

  def project do
    [
      app: :ex_picnic,
      version: @version,
      elixir: "~> 1.19",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      name: "Picnic",
      description: description(),
      package: package(),
      docs: docs(),
      source_url: @source_url
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto]
    ]
  end

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp description do
    "An Elixir client for Picnic's unofficial supermarket API, built to tolerate drift."
  end

  defp package do
    [
      name: "ex_picnic",
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Changelog" => "#{@source_url}/blob/main/CHANGELOG.md"
      },
      files: ~w(lib .formatter.exs mix.exs README.md LICENSE CHANGELOG.md)
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md", "CHANGELOG.md", {:LICENSE, [title: "License"]}],
      source_url: @source_url,
      source_ref: "v#{@version}",
      groups_for_modules: [
        Core: [
          Picnic,
          Picnic.Client,
          Picnic.Config,
          Picnic.Auth,
          Picnic.Error,
          Picnic.HTTP,
          Picnic.Decode
        ],
        Resources: [~r/^Picnic\.Resources\./],
        Schemas: [~r/^Picnic\.Schema/],
        Session: [~r/^Picnic\.Session/]
      ]
    ]
  end

  defp deps do
    [
      {:req, "~> 0.7"},
      {:jason, "~> 1.4"},
      {:nimble_options, "~> 1.1"},
      {:telemetry, "~> 1.3"},
      {:plug, "~> 1.16", only: :test},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false}
    ]
  end
end
