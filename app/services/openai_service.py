import json
import importlib.util
import logging
import os
from typing import Any


logger = logging.getLogger(__name__)


class OpenAIUnavailable(RuntimeError):
    pass


class OpenAIResponseError(RuntimeError):
    pass


def openai_features_enabled() -> bool:
    return (
        os.getenv("OPENAI_FEATURES_ENABLED", "false").strip().casefold()
        in {"1", "true", "yes", "on"}
        and bool(os.getenv("OPENAI_API_KEY", "").strip())
        and bool(os.getenv("OPENAI_MODEL", "").strip())
        and importlib.util.find_spec("openai") is not None
    )


class OpenAIService:
    """Small, stateless Responses API adapter. It exposes no tools or DB access."""

    def __init__(self, client: Any | None = None):
        if not openai_features_enabled():
            raise OpenAIUnavailable("OpenAI features are not enabled.")

        self.model = os.getenv("OPENAI_MODEL", "").strip()
        if not self.model:
            raise OpenAIUnavailable("OpenAI model configuration is missing.")

        if client is None:
            try:
                from openai import OpenAI
            except ImportError as error:
                raise OpenAIUnavailable("OpenAI SDK is not installed.") from error

            try:
                timeout = float(os.getenv("OPENAI_TIMEOUT_SECONDS", "25"))
            except ValueError as error:
                raise OpenAIUnavailable("OpenAI timeout configuration is invalid.") from error
            if not 1 <= timeout <= 60:
                raise OpenAIUnavailable("OpenAI timeout is outside the supported range.")

            client = OpenAI(
                api_key=os.environ["OPENAI_API_KEY"],
                timeout=timeout,
                max_retries=1,
            )
        self._client = client

    def structured_response(
        self,
        *,
        feature: str,
        instructions: str,
        input: Any,
        schema: dict[str, Any],
        schema_name: str,
        max_output_tokens: int = 800,
    ) -> dict[str, Any]:
        try:
            configured_limit = int(os.getenv("OPENAI_MAX_OUTPUT_TOKENS", "800"))
        except ValueError as error:
            raise OpenAIUnavailable("AI output limit configuration is invalid.") from error
        if not 100 <= configured_limit <= 1500:
            raise OpenAIUnavailable("AI output limit is outside the supported range.")
        max_output_tokens = min(max_output_tokens, configured_limit)

        try:
            response = self._client.responses.create(
                model=self.model,
                instructions=instructions,
                input=input,
                text={
                    "format": {
                        "type": "json_schema",
                        "name": schema_name,
                        "strict": True,
                        "schema": schema,
                    }
                },
                max_output_tokens=max_output_tokens,
                store=False,
            )
        except Exception as error:
            # Provider request content and response bodies can contain user data.
            logger.warning(
                "OpenAI request failed feature=%s error=%s",
                feature,
                type(error).__name__,
            )
            raise OpenAIResponseError("AI provider request failed.") from error

        usage = getattr(response, "usage", None)
        if usage is not None:
            logger.info(
                "OpenAI request completed feature=%s model=%s input_tokens=%s output_tokens=%s",
                feature,
                self.model,
                getattr(usage, "input_tokens", None),
                getattr(usage, "output_tokens", None),
            )

        output_text = getattr(response, "output_text", None)
        if not isinstance(output_text, str) or not output_text.strip():
            raise OpenAIResponseError("AI provider returned no structured output.")
        try:
            decoded = json.loads(output_text)
        except json.JSONDecodeError as error:
            raise OpenAIResponseError("AI provider output was not valid JSON.") from error
        if not isinstance(decoded, dict):
            raise OpenAIResponseError("AI provider output was not a JSON object.")
        return decoded
