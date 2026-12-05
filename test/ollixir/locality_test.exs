defmodule Ollixir.LocalityTest do
  use ExUnit.Case, async: true

  describe "base_url/1" do
    test "returns normalized base URL for local and remote clients" do
      assert Ollixir.base_url(Ollixir.init("http://127.0.0.1:11434")) ==
               "http://127.0.0.1:11434/api"

      assert Ollixir.base_url(Ollixir.init("http://localhost:11434/proxy")) ==
               "http://localhost:11434/proxy/api"

      assert Ollixir.base_url(Ollixir.init("https://ollama.example.com")) ==
               "https://ollama.example.com/api"

      assert Ollixir.base_url(Ollixir.OpenAI.init("http://127.0.0.1:11434")) ==
               "http://127.0.0.1:11434/api"

      assert Ollixir.base_url(Ollixir.Anthropic.init("http://127.0.0.1:11434")) ==
               "http://127.0.0.1:11434/api"
    end

    test "returns nil when base URL is invalid" do
      client = Ollixir.init("ftp://127.0.0.1:11434")
      assert Ollixir.base_url(client) == nil
    end
  end

  describe "local?/1 and locality/1" do
    test "recognizes loopback IPv4, IPv6, and localhost clients" do
      for target <- [
            "http://127.0.0.1:11434",
            "http://127.0.0.2:11434",
            "http://localhost:11434",
            "http://LOCALHOST.:11434",
            "http://[::1]:11434",
            ":11434",
            "::1"
          ] do
        client = Ollixir.init(target)
        assert Ollixir.local?(client), "expected #{inspect(target)} to be local"
        assert Ollixir.locality(client) == :local
      end
    end

    test "recognizes loopback URL strings and URIs directly" do
      assert Ollixir.local?("http://127.0.0.1:11434/api")
      assert Ollixir.local?("http://localhost:11434")
      assert Ollixir.local?(URI.parse("http://[::1]:11434"))
      assert Ollixir.locality("http://127.0.0.1:11434") == :local
    end

    test "rejects remote hosts, wildcard bind addresses, and invalid inputs" do
      for target <- [
            "https://ollama.com",
            "http://192.168.1.50:11434",
            "http://0.0.0.0:11434",
            "http://[::]:11434",
            "http://localhost.example.com:11434"
          ] do
        client = Ollixir.init(target)
        refute Ollixir.local?(client), "expected #{inspect(target)} to be remote"
        assert Ollixir.locality(client) == :remote
        refute Ollixir.local?(target)
        assert Ollixir.locality(target) == :remote
      end

      invalid_client = Ollixir.init("ftp://127.0.0.1:11434")
      refute Ollixir.local?(invalid_client)
      assert Ollixir.locality(invalid_client) == :remote
      refute Ollixir.local?("not-a-url")
      refute Ollixir.local?(nil)
    end
  end
end
