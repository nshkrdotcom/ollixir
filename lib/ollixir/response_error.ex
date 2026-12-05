defmodule Ollixir.ResponseError do
  @moduledoc """
  Exception raised for API response errors.

  This error is raised when the Ollama API returns an error response.
  It includes both the HTTP status code and the API error message.
  """

  alias Plug.Conn.Status

  defexception [:status, :message, :error, :body]

  @type t :: %__MODULE__{
          status: integer(),
          message: String.t(),
          error: String.t() | nil,
          body: map() | String.t() | nil
        }

  @impl true
  def exception(opts) when is_list(opts) do
    status = Keyword.fetch!(opts, :status)
    body = Keyword.get(opts, :body)
    error = extract_error(body)

    message = error || Keyword.get(opts, :message) || status_message(status)

    %__MODULE__{
      status: status,
      message: message,
      error: error,
      body: body
    }
  end

  def exception(status) when is_integer(status) do
    exception(status: status, message: status_message(status))
  end

  @impl true
  def message(%__MODULE__{status: status, message: msg}) do
    "HTTP #{status}: #{msg}"
  end

  @doc """
  Create from HTTP response.
  """
  @spec from_response(Req.Response.t() | map()) :: t()
  def from_response(%{status: status, body: body}) do
    exception(status: status, body: body)
  end

  @doc """
  Check if error is a client error (4xx).
  """
  @spec client_error?(t()) :: boolean()
  def client_error?(%__MODULE__{status: status}), do: status >= 400 and status < 500

  @doc """
  Check if error is a server error (5xx).
  """
  @spec server_error?(t()) :: boolean()
  def server_error?(%__MODULE__{status: status}), do: status >= 500

  @doc """
  Check if error indicates model not found.
  """
  @spec not_found?(t()) :: boolean()
  def not_found?(%__MODULE__{status: 404}), do: true
  def not_found?(_), do: false

  @doc """
  Check if error indicates unauthorized.
  """
  @spec unauthorized?(t()) :: boolean()
  def unauthorized?(%__MODULE__{status: status}) when status in [401, 403], do: true
  def unauthorized?(_), do: false

  @doc """
  Check if error is retryable.
  """
  @spec retryable?(t()) :: boolean()
  def retryable?(%__MODULE__{status: status}) when status in [429, 500, 502, 503, 504], do: true
  def retryable?(_), do: false

  defp extract_error(body) when is_map(body) do
    body
    |> raw_error_field()
    |> format_error_field()
  end

  defp extract_error(""), do: nil

  defp extract_error(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, data} when is_map(data) -> extract_error(data) || body
      _ -> body
    end
  end

  defp extract_error(_), do: nil

  defp raw_error_field(body) do
    body["error"] || body[:error] || body["message"] || body[:message] || response_error(body)
  end

  defp format_error_field(nil), do: nil
  defp format_error_field(error) when is_binary(error), do: error

  defp format_error_field(error) when is_map(error) do
    case error["message"] || error[:message] do
      message when is_binary(message) -> message
      _ -> inspect(error)
    end
  end

  defp format_error_field(error), do: inspect(error)

  defp response_error(%{"type" => "response.failed", "response" => %{"error" => error}}),
    do: error

  defp response_error(_), do: nil

  defp status_message(status) do
    Status.reason_phrase(status)
  rescue
    _ -> "Unknown error"
  end
end
