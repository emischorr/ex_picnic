defmodule Picnic.Fixtures do
  @moduledoc """
  Loads the sanitised API responses under `test/support/fixtures/`. The
  fixtures double as documentation of the payload shapes this library
  expects.
  """

  @fixtures_dir Path.expand("fixtures", __DIR__)

  def load_fixture(name) do
    @fixtures_dir |> Path.join(name) |> File.read!() |> Jason.decode!()
  end
end
