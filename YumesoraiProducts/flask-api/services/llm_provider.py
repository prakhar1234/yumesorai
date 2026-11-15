"""Abstract LLM provider and factory function."""

from abc import ABC, abstractmethod


class LLMProvider(ABC):
    """Abstract base class for LLM providers."""

    @abstractmethod
    def analyze(self, system_prompt: str, user_prompt: str) -> dict:
        """Send prompts to the LLM and return a structured analysis result.

        Args:
            system_prompt: The system-level instruction prompt.
            user_prompt: The user-level prompt with specific repo details.

        Returns:
            A dict containing nodes, edges, domains, and metadata.
        """


def get_provider(config, model_override=None) -> LLMProvider:
    """Return the appropriate LLM provider based on configuration.

    Args:
        config: Application config object with LLM_PROVIDER attribute.
        model_override: Optional model name to use instead of the configured default.

    Returns:
        An instance of LLMProvider.

    Raises:
        ValueError: If the configured provider is not supported.
    """
    provider_name = getattr(config, "LLM_PROVIDER", "anthropic").lower()

    if provider_name == "anthropic":
        from services.anthropic_provider import AnthropicProvider
        provider = AnthropicProvider(config)
    elif provider_name == "openai":
        from services.openai_provider import OpenAIProvider
        provider = OpenAIProvider(config)
    else:
        raise ValueError(f"Unsupported LLM provider: {provider_name}")

    if model_override:
        provider.model = model_override
    return provider


def get_model_from_request():
    """Extract model override from the current Flask request if testing_mode is set.

    Returns:
        The testing model name if testing_mode is truthy, else None.
    """
    from flask import request
    from config import Config

    data = request.get_json(silent=True)
    if data and data.get("testing_mode"):
        return getattr(Config, "ANTHROPIC_TESTING_MODEL", "claude-haiku-4-5-20241022")
    return None
