defmodule Mix.Tasks.Quill.Setup do
  @shortdoc "Install or verify Quill harness dependencies"

  @moduledoc """
  Installs or verifies Node dependencies used by the Quill parity harness.

      mix quill.setup
      mix quill.setup --check

  `--check` validates that harness dependencies are present without installing.
  """

  use Mix.Task

  @impl Mix.Task
  def run([]), do: Mix.Task.run("cmd", ~w(--cd quill_harness npm ci))
  def run(["--check"]), do: Mix.Task.run("cmd", ~w(--cd quill_harness npm ls --depth=0))
  def run(_), do: Mix.raise("Usage: mix quill.setup [--check]")
end
