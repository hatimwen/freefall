"""One user-selected endpoint, independent of the built-in OpenAI services."""

import os
from urllib.parse import urlsplit

from .base import ProviderError
from .openai_compatible import OpenAICompatibleProvider
from .openai_responses import OpenAIResponses


def create(model, config):
    base = config.base_url("custom")
    if not base or urlsplit(base).query or urlsplit(base).fragment:
        raise ProviderError("Set a Custom API base URL without a query or fragment")
    key = config.api_key("custom")
    if not key or not key.strip():
        raise ProviderError("Save a Custom API key for this base URL")
    wire = os.environ.get("FREEFALL_CUSTOM_WIRE_API", "responses")
    if wire == "responses":
        provider = OpenAIResponses(model, api_key=key, base_url=base)
        provider.name = f"custom:{model}"
        return provider
    if wire == "chat":
        return OpenAICompatibleProvider(model, key, base, vendor="custom", reasoning_effort=config.reasoning_effort)
    raise ProviderError("Choose Responses or Chat Completions for the Custom API")
