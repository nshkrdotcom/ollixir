# Ollixir Examples

Examples demonstrating Ollixir features, designed to run against a real Ollama server.

## Quick Preflight (Linux, macOS, and Windows)

Verify server reachability, locality, installed models, live chat, streaming,
and structured JSON output against your running Ollama server:

```bash
mix run examples/preflight.exs
# or override model/host:
OLLAMA_MODEL=qwen3:4b elixir examples/preflight.exs
```

## Run everything

```bash
bash examples/run_all.sh
```

The runner will:

- Verify the Ollama server is reachable (default: `http://localhost:11434`).
- Pull required models if the `ollama` CLI is available (`llama3.2`, `nomic-embed-text`, `llava`, `deepseek-r1:1.5b`, `codellama:7b-code`).
- Run the bundled example list, including the chat-history and LiveView demos.
- Run the Hugging Face demos, which may download model weights. Run the live
  validation profiles and the MCP stdio server separately.
- Skip cloud/web examples if `OLLAMA_API_KEY` is not set (invalid keys report 401/403).
- Multimodal examples require a compatible model (`llava`). If not installed, they print a prompt.
- Thinking examples use `deepseek-r1:1.5b` (supports `think`).
- Skip custom model creation unless `RUN_CREATE_MODEL=1` (it writes a new local model).

Run `bash examples/run_all.sh --help` to see optional skips.

## Run a single example

```bash
elixir examples/basic/chat.exs
```

## Example map

### Basic operations
- [preflight.exs](preflight.exs) - Cross-platform server check, locality, live chat, streaming, and JSON schema smoke test
- [chat.exs](basic/chat.exs) - Simple chat request
- [completion.exs](basic/completion.exs) - Text completion
- [list_models.exs](basic/list_models.exs) - List available models
- [show_model.exs](basic/show_model.exs) - Model details

### Streaming
- [chat_stream.exs](streaming/chat_stream.exs) - Stream to enumerable
- [chat_stream_pid.exs](streaming/chat_stream_pid.exs) - Stream to process (PID)
- [completion_stream.exs](streaming/completion_stream.exs) - Stream completion output
- [liveview_chat.ex](streaming/liveview_chat.ex) - Phoenix LiveView module example (prints snippet if LiveView isn't available)

### Conversations
- [chat_history.exs](conversations/chat_history.exs) - Multi-turn chat (type `quit` to exit)
- [context_continuation.exs](conversations/context_continuation.exs) - Continue using context
- [system_prompts.exs](conversations/system_prompts.exs) - System role messages

### Tools / Function Calling
- [basic_tools.exs](tools/basic_tools.exs) - Simple tool use
- [multi_tool.exs](tools/multi_tool.exs) - Multiple tools
- [function_tools.exs](tools/function_tools.exs) - Function → tool conversion
- [tool_loop.exs](tools/tool_loop.exs) - Agentic tool loop

### Structured Output
- [json_format.exs](structured/json_format.exs) - `format: "json"`
- [json_schema.exs](structured/json_schema.exs) - Schema enforcement
- [with_ecto.exs](structured/with_ecto.exs) - Validate with Ecto changeset

### Multimodal
- [image_chat.exs](multimodal/image_chat.exs) - Image + chat
- [image_completion.exs](multimodal/image_completion.exs) - Image + completion
Sample image: `assets/ollixir.png` (PNG/JPEG recommended for maximum compatibility).

### Thinking Mode
- [basic_thinking.exs](thinking/basic_thinking.exs) - Enable thinking
- [thinking_stream.exs](thinking/thinking_stream.exs) - Stream thinking + response

### Embeddings
- [single_embed.exs](embeddings/single_embed.exs) - Single embedding
- [batch_embed.exs](embeddings/batch_embed.exs) - Batch embeddings
- [similarity.exs](embeddings/similarity.exs) - Cosine similarity

### Model Management
- [pull_progress.exs](model_management/pull_progress.exs) - Pull with progress
- [create_custom.exs](model_management/create_custom.exs) - Create a custom model
- [preload_unload.exs](model_management/preload_unload.exs) - Load/unload models

### Web (Cloud API)
- [web_search.exs](web/web_search.exs) - Web search (requires API key)
- [web_fetch.exs](web/web_fetch.exs) - Web fetch (requires API key)

### MCP (Model Context Protocol)
- [mcp_server.exs](mcp/mcp_server.exs) - MCP stdio server for web_search/web_fetch (requires API key)
  Works with any MCP client that supports stdio (Cursor, Claude Desktop, Cline, Continue, Open WebUI).

### HuggingFace Integration
- [hf_gguf_integration.exs](huggingface/hf_gguf_integration.exs) - **End-to-end demo**: discover GGUF files via `hf_hub`, auto-select quantization, pull from HuggingFace, and run inference (~0.1GB SmolLM2-135M)
- [hf_live_test.exs](huggingface/hf_live_test.exs) - Pull and chat with HF models (downloads ~0.7GB Llama-3.2-1B)
- Uses `Ollixir.HuggingFace` module for model discovery and auto-selection
- **Requires `{:hf_hub, "~> 0.3.1"}`** - See [HuggingFace Integration Guide](../guides/huggingface.md#installation)

### Advanced Patterns
- [chat_logprobs.exs](advanced/chat_logprobs.exs) - Chat log probabilities
- [completion_logprobs.exs](advanced/completion_logprobs.exs) - Completion log probabilities
- [fill_in_middle.exs](advanced/fill_in_middle.exs) - Fill-in-middle completion
- [concurrent_requests.exs](advanced/concurrent_requests.exs) - Task.async_stream
- [rate_limiting.exs](advanced/rate_limiting.exs) - Simple throttling
- [error_handling.exs](advanced/error_handling.exs) - Request/response errors
- [options_presets.exs](advanced/options_presets.exs) - Options presets
- [typed_responses.exs](advanced/typed_responses.exs) - Response structs
- [genserver_integration.exs](advanced/genserver_integration.exs) - GenServer wrapper

## Requirements

- Elixir 1.15+
- Ollama installed and running (`ollama serve`)
- Models pulled (`ollama pull llama3.2`, `ollama pull nomic-embed-text`, `ollama pull llava`, `ollama pull deepseek-r1:1.5b`, `ollama pull codellama:7b-code`)
- For web examples: create a key at https://ollama.com/settings/keys and set `OLLAMA_API_KEY`

To pull everything at once:

```bash
./examples/install_models.sh
```

### Live endpoint examples
For guided setup and checks against real models, see [Live Release Validation](../guides/live-validation.md).

Run [live/run.exs](live/run.exs) with
`mix run examples/live/run.exs -- COMMAND` from the project root.
Set `OLLAMA_HOST` to your server and use a model already installed for each
command. Model requests use `OLLIXIR_EXAMPLE_MODEL`.

| Command | Additional inputs |
| --- | --- |
| `system-one` or `system-one image` | Decision model supporting ordered choice, noul and score. Set `OLLIXIR_EXAMPLE_IMAGE` to a file for the media variant. |
| `embed` | Embedding model supporting mixed text, image and audio. Set `OLLIXIR_EXAMPLE_IMAGE` and `OLLIXIR_EXAMPLE_AUDIO` to files. |
| `manifests` | Optionally set `OLLIXIR_EXAMPLE_RUNNER` to inspect a specific runner. |
| `account` | Reads the server version, cloud status and account. |
| `local-web URL` | Local server signed in for the experimental proxy. |
| `hosted-web URL` | Hosted access using `OLLAMA_API_KEY`. |
| `responses`, `compact`, `openai-chat`, `anthropic` | Compatible text model. |
| `transcription` or `translation` | Set `OLLIXIR_EXAMPLE_AUDIO` to a readable audio file and select a capable model. |
| `speech OUTPUT.wav` | Speech synthesis model and an unused output path. |
