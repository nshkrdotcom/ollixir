# Cross-platform Preflight & Live Smoke Check (Linux, macOS, Windows)
# Run with:
#   mix run examples/preflight.exs
#   # or standalone:
#   elixir examples/preflight.exs
#
# Optional environment variables:
#   OLLAMA_HOST  - Ollama server URL (default: http://127.0.0.1:11434)
#   OLLAMA_MODEL - Model name to exercise (defaults to first installed local model)

root = Path.expand("..", __DIR__)

ollixir_dep =
  if File.exists?(Path.join(root, "mix.exs")) do
    {:ollixir, path: root}
  else
    {:ollixir, "~> 0.2.1"}
  end

if Code.ensure_loaded?(Mix.Project) &&
     function_exported?(Mix.Project, :get, 0) &&
     Process.whereis(Mix.ProjectStack) &&
     Mix.Project.get() do
  :ok
else
  Mix.install([ollixir_dep])
end

defmodule OllixirPreflight do
  @moduledoc false

  def fail!(stage, message) do
    IO.puts(:stderr, "[FAIL] #{stage}: #{message}")
    System.halt(1)
  end

  def format_error(%{__exception__: true} = error), do: Exception.message(error)
  def format_error(other), do: inspect(other)

  def chat(client, opts, think_opts) do
    Ollixir.chat(client, opts ++ think_opts)
  end

  def chat_detect_think(client, opts) do
    case Ollixir.chat(client, opts ++ [think: false]) do
      {:error, %Ollixir.ResponseError{status: 400} = error} ->
        if think_unsupported_error?(error) do
          {Ollixir.chat(client, opts), []}
        else
          {{:error, error}, [think: false]}
        end

      result ->
        {result, [think: false]}
    end
  end

  defp think_unsupported_error?(error) do
    error
    |> Exception.message()
    |> String.downcase()
    |> String.contains?("think")
  end
end

host = System.get_env("OLLAMA_HOST") || "http://127.0.0.1:11434"
client = Ollixir.init(host)

IO.puts("== Ollixir Preflight ==")
IO.puts("Base URL : #{Ollixir.base_url(client)}")
IO.puts("Locality : #{Ollixir.locality(client)} (local?: #{Ollixir.local?(client)})")

case Ollixir.version(client, response_format: :struct) do
  {:ok, version} ->
    IO.puts("Server   : Ollama #{version.version}")

  {:error, error} ->
    IO.puts(:stderr, """
    [FAIL] version: Could not reach Ollama at #{host}: #{OllixirPreflight.format_error(error)}

    Install & start Ollama:
      Linux / WSL : curl -fsSL https://ollama.com/install.sh | sh && ollama serve
      Windows     : winget install Ollama.Ollama  (or https://ollama.com/download)
      Pull model  : ollama pull qwen3:4b
    """)

    System.halt(1)
end

models =
  case Ollixir.list_models(client, response_format: :struct) do
    {:ok, list} ->
      Enum.map(list.models, & &1.name)

    {:error, error} ->
      OllixirPreflight.fail!("list_models", OllixirPreflight.format_error(error))
  end

IO.puts("Models   : #{length(models)} installed (#{Enum.join(Enum.take(models, 5), ", ")})")

model = System.get_env("OLLAMA_MODEL") || List.first(models)

if is_nil(model) do
  OllixirPreflight.fail!(
    "model_selection",
    "No models installed yet. Pull one first, e.g.: ollama pull qwen3:4b"
  )
end

IO.puts("\n== Live Chat (#{model}) ==")

{chat_result, think_opts} =
  OllixirPreflight.chat_detect_think(client,
    model: model,
    messages: [%{role: "user", content: "Reply with the single word OK."}],
    options: [temperature: 0, num_predict: 128]
  )

chat_reply =
  case chat_result do
    {:ok, chat_resp} ->
      chat_resp |> get_in(["message", "content"]) |> to_string() |> String.trim()

    {:error, error} ->
      OllixirPreflight.fail!("chat", OllixirPreflight.format_error(error))
  end

if chat_reply == "" do
  OllixirPreflight.fail!("chat", "Model returned empty chat content")
end

IO.puts("Chat reply: #{chat_reply}")

IO.puts("\n== Live Streaming (#{model}) ==")

streamed =
  case OllixirPreflight.chat(
         client,
         [
           model: model,
           messages: [%{role: "user", content: "Count: 1, 2, 3."}],
           stream: true,
           options: [temperature: 0, num_predict: 128]
         ],
         think_opts
       ) do
    {:ok, stream} ->
      try do
        stream
        |> Enum.map_join(fn chunk ->
          get_in(chunk, ["message", "content"]) || ""
        end)
        |> String.trim()
      rescue
        error ->
          OllixirPreflight.fail!("stream", OllixirPreflight.format_error(error))
      end

    {:error, error} ->
      OllixirPreflight.fail!("stream", OllixirPreflight.format_error(error))
  end

if streamed == "" do
  OllixirPreflight.fail!("stream", "Model returned empty streamed content")
end

IO.puts("Streamed  : #{streamed}")

IO.puts("\n== Live Structured JSON Schema (#{model}) ==")

schema = %{
  "type" => "object",
  "properties" => %{"status" => %{"type" => "string"}},
  "required" => ["status"]
}

raw_json =
  case OllixirPreflight.chat(
         client,
         [
           model: model,
           messages: [%{role: "user", content: "Return JSON with status set to ok."}],
           format: schema,
           options: [temperature: 0, num_predict: 128]
         ],
         think_opts
       ) do
    {:ok, json_resp} ->
      json_resp |> get_in(["message", "content"]) |> to_string() |> String.trim()

    {:error, error} ->
      OllixirPreflight.fail!("structured_json", OllixirPreflight.format_error(error))
  end

if raw_json == "" do
  OllixirPreflight.fail!("structured_json", "Model returned empty structured JSON content")
end

case Jason.decode(raw_json) do
  {:ok, %{"status" => "ok"}} ->
    IO.puts("JSON reply: #{raw_json}")

  {:ok, decoded} ->
    OllixirPreflight.fail!(
      "structured_json",
      "Expected JSON object with \"status\" => \"ok\", got: #{inspect(decoded)}"
    )

  {:error, error} ->
    OllixirPreflight.fail!(
      "structured_json",
      "Invalid JSON (#{OllixirPreflight.format_error(error)}): #{inspect(raw_json)}"
    )
end

IO.puts("\nPreflight passed.")
