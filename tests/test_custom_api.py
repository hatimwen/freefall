"""Custom API never borrows the built-in OpenAI key or its endpoint."""

import asyncio
import json

import httpx
import pytest

from freefall.config import Config
from freefall.providers import Frame, Message, ProviderError, get_provider
from freefall.providers import _http


@pytest.mark.parametrize("wire,path", [("responses", "/responses"), ("chat", "/chat/completions")])
def test_custom_stream(monkeypatch, wire, path):
    monkeypatch.setenv("OPENAI_API_KEY", "other-provider")
    monkeypatch.setenv("FREEFALL_CUSTOM_API_KEY", "test-only")
    monkeypatch.setenv("FREEFALL_CUSTOM_BASE_URL", "https://gateway.example/proxy/v1/")
    monkeypatch.setenv("FREEFALL_CUSTOM_WIRE_API", wire)
    cfg = Config()
    provider = get_provider("custom:vision", cfg)
    assert cfg.base_url("openai") == "https://api.openai.com/v1"
    assert cfg.api_key("openai") == "other-provider"

    def receive(request):
        assert str(request.url) == "https://gateway.example/proxy/v1" + path
        assert request.headers["Authorization"] == "Bearer test-only"
        data = json.loads(request.content)
        assert data["stream"] and data["model"] == "vision"
        items = data["input" if wire == "responses" else "messages"]
        assert "data:image/jpeg;base64," in json.dumps(items)
        event = (
            {"type": "response.output_text.delta", "delta": "OK"}
            if wire == "responses"
            else {"choices": [{"delta": {"content": "OK"}}]}
        )
        return httpx.Response(200, text=f"data: {json.dumps(event)}\n\ndata: [DONE]\n\n")

    client = httpx.AsyncClient
    monkeypatch.setattr(httpx, "AsyncClient", lambda **kw: client(transport=httpx.MockTransport(receive), **kw))

    async def run():
        try:
            stream = provider.stream([Message("user", "Describe")], images=[Frame(b"fixture", 1, 1, 0)])
            assert [s async for s in stream] == ["OK"]
        finally:
            await _http.aclose_all()

    asyncio.run(run())


def test_custom_fails_closed(monkeypatch):
    monkeypatch.setenv("OPENAI_API_KEY", "other-provider")
    monkeypatch.delenv("FREEFALL_CUSTOM_API_KEY", raising=False)
    monkeypatch.delenv("FREEFALL_CUSTOM_BASE_URL", raising=False)
    with pytest.raises(ProviderError, match="base URL"):
        get_provider("custom:vision")
    monkeypatch.setenv("FREEFALL_CUSTOM_BASE_URL", "https://gateway.example/v1")
    with pytest.raises(ProviderError, match="key"):
        get_provider("custom:vision")
    monkeypatch.setenv("FREEFALL_CUSTOM_API_KEY", "test-only")
    monkeypatch.setenv("FREEFALL_CUSTOM_WIRE_API", "unknown")
    with pytest.raises(ProviderError, match="Responses"):
        get_provider("custom:vision")
