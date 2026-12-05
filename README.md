# Ollixir

<p align="center">
  <img src="assets/ollixir.svg" alt="Ollixir" width="200" />
</p>

[![Hex.pm](https://img.shields.io/hexpm/v/ollixir?color=informational)](https://hex.pm/packages/ollixir)
[![License](https://img.shields.io/badge/license-MIT-informational)](https://github.com/nshkrdotcom/ollixir/blob/main/LICENSE)
[![Build Status](https://img.shields.io/github/actions/workflow/status/nshkrdotcom/ollixir/elixir.yml?branch=main)](https://github.com/nshkrdotcom/ollixir/actions)

[Ollama](https://ollama.com) runs large language models locally or on your infrastructure.
Ollixir provides an Elixir client for native Ollama operations and Ollama's
OpenAI- and Anthropic-compatible HTTP routes. Version 0.2.1 targets Ollama
v0.40.21. Supported features vary by server and model. The compatibility routes
cover the provider API subset implemented by Ollama.

## Features

- Chat, generate, embeddings, and model management
- Streaming to an `Enumerable` or directly to any process
- Tool use (function calling) + function-to-tool helpers
- Structured outputs (JSON or JSON Schema)
- Multimodal image support and text/image/audio embedding inputs
- System One decision-model questions and typed responses
- Server status, version, account, endpoint locality inspection, and experimental server operations
- OpenAI-compatible chat, completions, embeddings, models, Responses, audio
- Anthropic-compatible messages and SSE streaming
- Typed responses (`response_format: :struct`) and typed options (`Ollixir.Options`)
- HuggingFace Hub integration: discover GGUF files and select quantizations ([optional dep](guides/huggingface.md#installation))
- Cloud API: web search and web fetch

## Prerequisites

1. Install Ollama: https://ollama.com/download
2. Start the server (if needed): `ollama serve`
3. Pull a model: `ollama pull llama3.2`

For examples, also pull:

- `ollama pull nomic-embed-text` (embeddings)
- `ollama pull llava` (multimodal)
- `ollama pull deepseek-r1:1.5b` (thinking)
- `ollama pull codellama:7b-code` (fill-in-middle)

Or pull everything at once:

```bash
bash examples/install_models.sh
```

Thinking examples use `deepseek-r1:1.5b`, which supports `think`.

For full setup details (including cloud usage and Linux manual install), see
[Ollama Server Setup](guides/ollama-setup.md).

## Installation

Requires Elixir 1.15+.

```elixir
def deps do
  [
    {:ollixir, "~> 0.2.1"}
  ]
end
```

## New in 0.2.1

- Target the Ollama v0.40.21 wire contract (`ShowResponse` retains `licenses` and
  `serving_context_length`).
- Endpoint inspection helpers: `Ollixir.base_url/1`, `Ollixir.local?/1`, and
  `Ollixir.locality/1` (`:local` for loopback hosts `127.0.0.0/8`, `localhost`,
  and `::1`; `:remote` otherwise).
- Updated dependencies to latest Hex releases with full Elixir 1.20 / OTP 29
  compatibility.

## New in 0.2.0

Native chat and generation accept `runner`, `truncate`, `shift`,
`_debug_render_only` (also `debug_render_only`), and explicit thinking controls.
Omitting `think` leaves the server/model default intact. Native messages retain
thinking and tool-call IDs; typed responses expose cached prompt counts and
remote model metadata. Model operations accept `model:` as well as legacy
`name:`. For manifest lists, use `Ollixir.show_manifests/2`.

```elixir
# First run: ollama pull nimble
client = Ollixir.init()
{:ok, version} = Ollixir.version(client)
{:ok, status} = Ollixir.status(client)

{:ok, response} = Ollixir.system_one(client,
  model: "nimble",
  state: "The parcel arrived yesterday.",
  questions: [{"delivered", %{type: "noul", instructions: "Was it delivered?"}}]
)
```

For compatible embedding models, `Ollixir.embed/2` accepts a string, a list of
strings, a multimodal map, or a mixed list. Media inputs may be tagged as
`{:file, path}`, `{:binary, bytes}`, or `{:base64, encoded}`.

Use the separate clients when you need provider-shaped payloads:

```elixir
openai = Ollixir.OpenAI.init()
{:ok, response} = Ollixir.OpenAI.chat(openai,
  model: "llama3.2",
  messages: [%{role: "user", content: "Hello"}]
)

anthropic = Ollixir.Anthropic.init()
{:ok, response} = Ollixir.Anthropic.messages(anthropic,
  model: "llama3.2", max_tokens: 128,
  messages: [%{role: "user", content: "Hello"}]
)
```

These clients return raw provider JSON maps, not native response structs.
Native streaming is NDJSON; compatibility streaming is SSE (speech streams
bytes). Both support `stream: true` for enumeration or `stream: pid` for a
worker task. See the protocol guides for endpoint and completion semantics.

## Quickstart

### 1. Chat

```elixir
client = Ollixir.init()

{:ok, response} = Ollixir.chat(client,
  model: "llama3.2",
  messages: [%{role: "user", content: "Why is the sky blue?"}]
)

IO.puts(response["message"]["content"])
```

### 2. Completion

```elixir
{:ok, response} = Ollixir.completion(client,
  model: "llama3.2",
  prompt: "The capital of France is"
)

IO.puts(response["response"])
```

### 3. Structured output

```elixir
schema = %{
  type: "object",
  properties: %{
    name: %{type: "string"},
    capital: %{type: "string"},
    languages: %{type: "array", items: %{type: "string"}}
  },
  required: ["name", "capital", "languages"]
}

{:ok, response} = Ollixir.chat(client,
  model: "llama3.2",
  messages: [%{role: "user", content: "Tell me about Canada."}],
  format: schema
)

{:ok, data} = Jason.decode(response["message"]["content"])
IO.inspect(data)
```

## Typed responses

Return response structs instead of maps by setting `response_format: :struct`:

```elixir
{:ok, response} = Ollixir.chat(client,
  model: "llama3.2",
  messages: [%{role: "user", content: "Summarize Elixir."}],
  response_format: :struct
)

IO.puts(response.message.content)
```

You can also set a default:

```elixir
Application.put_env(:ollixir, :response_format, :struct)
```

## Streaming

### Enumerable mode

```elixir
{:ok, stream} = Ollixir.chat(client,
  model: "llama3.2",
  messages: [%{role: "user", content: "Tell me a short story."}],
  stream: true
)

stream
|> Stream.each(fn chunk ->
  if content = get_in(chunk, ["message", "content"]) do
    IO.write(content)
  end
end)
|> Stream.run()
```

### Process mode

Use this pattern in a short-lived script to read the final response. For a
long-lived receiver that handles every chunk, see the [streaming guide](guides/streaming.md).

```elixir
{:ok, task} = Ollixir.chat(client,
  model: "llama3.2",
  messages: [%{role: "user", content: "Stream to my process"}],
  stream: self()
)

# Handle each {task.pid, {:data, chunk}} message in the receiver.
# Task.await/2 returns the aggregated native response.
case Task.await(task, 120_000) do
  {:ok, final} -> IO.puts(final["message"]["content"])
  {:error, error} -> IO.puts(Exception.message(error))
end
```

## Multimodal images

You can pass image paths, binary data, or pre-encoded Base64. The client will
encode automatically:

```elixir
image_path = "/path/to/photo.jpg"

{:ok, response} = Ollixir.chat(client,
  model: "llava",
  messages: [%{role: "user", content: "Describe this image.", images: [image_path]}]
)

IO.puts(response["message"]["content"])
```

Use `Ollixir.Image.encode/1` to pre-encode images if you prefer.

## Tools (function calling)

Define tools manually or use helpers:

```elixir
calculator = Ollixir.Tool.define(:calculator,
  description: "Evaluate a math expression",
  parameters: [expression: [type: :string, required: true]]
)

{:ok, response} = Ollixir.chat(client,
  model: "llama3.2",
  messages: [%{role: "user", content: "What is 9 * 9?"}],
  tools: [calculator]
)
```

You can also pass functions directly and let Ollixir convert them to tools:

```elixir
defmodule MathTools do
  @doc "Add two integers together."
  @spec add(integer(), integer()) :: integer()
  def add(a, b), do: a + b
end

{:ok, response} = Ollixir.chat(client,
  model: "llama3.2",
  messages: [%{role: "user", content: "Add 4 and 7"}],
  tools: [&MathTools.add/2]
)
```

## Options

Use the `Ollixir.Options` struct or presets:

```elixir
opts =
  Ollixir.Options.Presets.creative()
  |> Ollixir.Options.temperature(0.9)
  |> Ollixir.Options.top_p(0.95)

{:ok, response} = Ollixir.chat(client,
  model: "llama3.2",
  messages: [%{role: "user", content: "Write a playful haiku."}],
  options: opts
)
```

## Embeddings

```elixir
{:ok, response} = Ollixir.embed(client,
  model: "nomic-embed-text",
  input: ["The sky is blue", "The grass is green"]
)

IO.inspect(response["embeddings"])
```

## Web search and fetch (cloud API)

These calls require an Ollama API key (`OLLAMA_API_KEY`):

```elixir
{:ok, results} = Ollixir.web_search(client, query: "Elixir language")
{:ok, page} = Ollixir.web_fetch(client, url: "https://elixir-lang.org")
```

### Cloud API key setup

1) Create an Ollama account: https://ollama.com
2) Generate a key: https://ollama.com/settings/keys
3) Export it:

```bash
export OLLAMA_API_KEY="your_api_key_here"
```

If the key is missing, web examples will skip with a helpful message. If the
key is invalid, you will see a 401/403 response from the API.

When passing headers explicitly, the `authorization` value must start with
`Bearer `.

## Cloud Models and Hosted API

### Use cloud models via local Ollama

1) Sign in (one-time):

```bash
ollama signin
```

2) Pull a cloud model:

```bash
ollama pull gpt-oss:120b-cloud
```

3) Make a request:

```elixir
{:ok, stream} = Ollixir.chat(client,
  model: "gpt-oss:120b-cloud",
  messages: [%{role: "user", content: "Why is the sky blue?"}],
  stream: true
)

Stream.each(stream, fn chunk ->
  IO.write(get_in(chunk, ["message", "content"]) || "")
end)
|> Stream.run()
```

Browse the [Ollama Cloud model catalog](https://ollama.com/search?c=cloud)
for available tags and supported features.

### Call the hosted API (ollama.com)

1) Create an API key: https://ollama.com/settings/keys

2) Export the key:

```bash
export OLLAMA_API_KEY="your_api_key_here"
```

3) (Optional) List models:

```bash
curl -H "Authorization: Bearer $OLLAMA_API_KEY" https://ollama.com/api/tags
```

4) Point the client at the hosted API:

```elixir
client = Ollixir.init("https://ollama.com")

{:ok, response} = Ollixir.chat(client,
  model: "gpt-oss:120b",
  messages: [%{role: "user", content: "Why is the sky blue?"}]
)
```

`OLLAMA_API_KEY` is used automatically if it is set. To override headers:

```elixir
client = Ollixir.init(host: "https://ollama.com",
  headers: [{"authorization", "Bearer your_api_key_here"}]
)
```

## Client configuration

```elixir
client = Ollixir.init("http://localhost:11434")
client = Ollixir.init("localhost:11434")
client = Ollixir.init(":11434")
client = Ollixir.init(host: "ollama.internal:11434")
client = Ollixir.init(headers: [{"x-some-header", "some-value"}])
client = Ollixir.init(receive_timeout: 120_000)
client = Ollixir.init(host: "http://localhost:11434", api_key: nil)

req = Req.new(base_url: "http://localhost:11434/api", headers: [{"x-env", "dev"}])
client = Ollixir.init(req)
```

Environment variables:

- `OLLAMA_HOST` sets the default host (e.g. `http://localhost:11434`)
- `OLLAMA_API_KEY` supplies the default bearer token when initializing a client.
  Pass `api_key: nil` for a local client that should omit the environment token.

## Error handling

Buffered API requests return `{:ok, result}` or `{:error, reason}`. Lazy stream
errors are raised during enumeration. See the [streaming guide](guides/streaming.md).

```elixir
case Ollixir.chat(client, model: "not-found", messages: [%{role: "user", content: "Hi"}]) do
  {:ok, response} -> response
  {:error, %Ollixir.ConnectionError{} = error} -> IO.puts("Connection error: #{Exception.message(error)}")
  {:error, %Ollixir.RequestError{} = error} -> IO.puts("Request error: #{Exception.message(error)}")
  {:error, %Ollixir.ResponseError{} = error} -> IO.puts("Response error: #{Exception.message(error)}")
end
```

## API surface

The client mirrors the Ollama REST API, with Python-style aliases where helpful:

```elixir
Ollixir.chat(client, model: "llama3.2", messages: [%{role: "user", content: "Hello"}])
Ollixir.completion(client, model: "llama3.2", prompt: "Hello")
Ollixir.generate(client, model: "llama3.2", prompt: "Hello")
Ollixir.list_models(client)
Ollixir.list(client)
Ollixir.show_model(client, name: "llama3.2")
Ollixir.show(client, name: "llama3.2")
Ollixir.list_running(client)
Ollixir.ps(client)
Ollixir.create_model(client, name: "example", from: "llama3.2", system: "You are Mario.")
Ollixir.create(client, name: "example", from: "llama3.2")
Ollixir.copy_model(client, source: "llama3.2", destination: "user/llama3.2")
Ollixir.copy(client, source: "llama3.2", destination: "user/llama3.2")
Ollixir.delete_model(client, name: "llama3.2")
Ollixir.delete(client, name: "llama3.2")
Ollixir.pull_model(client, name: "llama3.2")
Ollixir.pull(client, name: "llama3.2")
Ollixir.push_model(client, name: "user/llama3.2")
Ollixir.push(client, name: "user/llama3.2")
Ollixir.embed(client, model: "nomic-embed-text", input: "The sky is blue.")
Ollixir.embeddings(client, model: "llama3.2", prompt: "Legacy embeddings")
Ollixir.web_search(client, query: "Elixir language")
Ollixir.web_fetch(client, url: "https://elixir-lang.org")
```

## Testing the repository

From the repository root:

```sh
mix deps.get
mix test
```

The default suite starts a mock HTTP server on port 4000. It can run without
an Ollama server or API key. For real model and service checks, follow the
[live validation guide](guides/live-validation.md).

## Examples and Guides

- [Examples](examples/README.md)
- [Live release validation](guides/live-validation.md)
- MCP Server (`examples/mcp/mcp_server.exs`) - Works with any MCP client that supports stdio (Cursor, Claude Desktop, Cline, Continue, Open WebUI)
- [Getting Started](guides/getting-started.md)
- [Streaming](guides/streaming.md)
- [Tools](guides/tools.md)
- [Structured Outputs](guides/structured-outputs.md)
- [Thinking Mode](guides/thinking.md)
- [Embeddings](guides/embeddings.md)
- [Multimodal](guides/multimodal.md)
- [HuggingFace Integration](guides/huggingface.md)
- [Cloud API](guides/cloud-api.md)
- [System One](guides/system-one.md)
- [Server and Account](guides/server-and-account.md)
- [OpenAI Compatibility](guides/openai-compatibility.md)
- [Anthropic Compatibility](guides/anthropic-compatibility.md)
- [Ollama Server Setup](guides/ollama-setup.md)
- [Cheatsheet](guides/cheatsheet.md)

## License

This package is open source and released under the [MIT License](LICENSE).

---

<sub>Ollixir is based on [ollama-ex](https://github.com/lebrunel/ollama-ex) by Push Code Ltd.</sub>
