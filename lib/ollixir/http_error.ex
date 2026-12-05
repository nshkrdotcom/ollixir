defmodule Ollixir.HTTPError do
  @moduledoc false
  alias Plug.Conn.Status

  defexception [:status, :message]

  @impl true
  def message(%__MODULE__{status: status, message: message}) do
    "HTTP #{status}: #{message}"
  end

  @impl true
  def exception(status) do
    struct(__MODULE__,
      status: status,
      message: Status.reason_phrase(status)
    )
  end
end
