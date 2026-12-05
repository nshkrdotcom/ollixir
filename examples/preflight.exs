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
    Could not reach Ollama at #{host}: #{Exception.message(error)}

    Install & start Ollama:
      Linux / WSL : curl -fsSL https://ollama.com/install.sh | sh && ollama serve
      Windows     : winget install Ollama.Ollama  (or https://ollama.com/download)
      Pull model  : ollama pull qwen3:4b
    """)

    System.halt(1)
end

{:ok, list} = Ollixir.list_models(client, response_format: :struct)
models = Enum.map(list.models, & &1.name)
IO.puts("Models   : #{length(models)} installed (#{Enum.join(Enum.take(models, 5), ", ")})")

model = System.get_env("OLLAMA_MODEL") || List.first(models)

if is_nil(model) do
  IO.puts(:stderr, "No models installed yet. Pull one first, e.g.: ollama pull qwen3:4b")
  System.halt(1)
end

IO.puts("\n== Live Chat (#{model}) ==")

{:ok, chat_resp} =
  Ollixir.chat(client,
    model: model,
    messages: [%{role: "user", content: "Reply with the single word OK."}],
    options: [temperature: 0, num_predict: 16]
  )

IO.puts("Chat reply: #{String.trim(get_in(chat_resp, ["message", "content"]) || "")}")

IO.puts("\n== Live Streaming (#{model}) ==")

{:ok, stream} =
  Ollixir.chat(client,
    model: model,
    messages: [%{role: "user", content: "Count: 1, 2, 3."}],
    stream: true,
    options: [temperature: 0, num_predict: 24]
  )

streamed =
  Enum.map_join(stream, fn chunk ->
    get_in(chunk, ["message", "content"]) || ""
  end)

IO.puts("Streamed  : #{String.trim(streamed)}")

IO.puts("\n== Live Structured JSON Schema (#{model}) ==")

schema = %{
  "type" => "object",
  "properties" => %{"status" => %{"type" => "string"}},
  "required" => ["status"]
}

{:ok, json_resp} =
  Ollixir.chat(client,
    model: model,
    messages: [%{role: "user", content: "Return JSON with status set to ok."}],
    format: schema,
    options: [temperature: 0, num_predict: 32]
  )

raw_json = get_in(json_resp, ["message", "content"]) || ""
IO.puts("JSON reply: #{String.trim(raw_json)}")
IO.puts("\nPreflight passed.")
