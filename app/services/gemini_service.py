"""Gemini Developer API adapter. It has no database or tool access."""

import importlib.util
import json
import logging
import math
import re
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError
import os
from typing import Any


logger = logging.getLogger(__name__)


class GeminiUnavailable(RuntimeError):
    pass


def scan_model():
    return os.getenv("GEMINI_SCAN_MODEL", "").strip() or "gemini-3.5-flash-lite"


def quota_wait(error):
    """Read only structured quota IDs and delays. Never forward provider text."""
    details = getattr(error, "details", None)
    if isinstance(details, dict):
        body = details.get("error", details)
        details = body.get("details") if isinstance(body, dict) else None
    delay = None
    daily = False
    for item in details if isinstance(details, list) else []:
        if not isinstance(item, dict):
            continue
        violations = item.get("violations")
        for v in violations if isinstance(violations, list) else []:
            if isinstance(v, dict):
                label = str(v.get("quotaId", "")) + str(v.get("quotaMetric", ""))
                daily |= "perday" in label.lower().replace("_", "")
        value = str(item.get("retryDelay", ""))
        if re.fullmatch(r"[0-9]{1,5}(?:[.][0-9]{1,9})?s", value):
            delay = max(1, min(86400, math.ceil(float(value[:-1]))))
    if daily:
        try:
            now = datetime.now(timezone.utc)
            local = now.astimezone(ZoneInfo("America/Los_Angeles"))
            midnight = (local + timedelta(days=1)).replace(hour=0, minute=0, second=0, microsecond=0)
            delay = math.ceil((midnight - now).total_seconds())
        except ZoneInfoNotFoundError:
            delay = None
    return daily, delay


class GeminiProviderError(RuntimeError):
    def __init__(self, status_code: int | None, *, invalid_response: bool = False):
        super().__init__("Gemini request failed.")
        self.status_code = status_code
        self.invalid_response = invalid_response
        self.daily = False
        self.retry_after = None


def gemini_features_enabled() -> bool:
    # Fail closed until the owner has reviewed provider data retention and
    # explicitly approved Gemini usage/billing for this deployment. The legacy
    # AI_ENABLED flag cannot authorize external image processing.
    enabled = (
        os.getenv("GEMINI_FEATURES_ENABLED", "false").strip().casefold()
        in {"1", "true", "yes", "on"}
        and os.getenv("GEMINI_USAGE_APPROVED", "false").strip().casefold()
        in {"1", "true", "yes", "on"}
    )
    if not enabled or not os.getenv("GEMINI_API_KEY", "").strip():
        return False
    try:
        return importlib.util.find_spec("google.genai") is not None
    except (ImportError, ModuleNotFoundError, ValueError):
        return False


def _bounded_int(name: str, default: int, minimum: int, maximum: int) -> int:
    try:
        value = int(os.getenv(name, str(default)))
    except ValueError as error:
        raise GeminiUnavailable("Invalid Gemini service configuration.") from error
    if not minimum <= value <= maximum:
        raise GeminiUnavailable("Gemini service configuration is outside limits.")
    return value


def _gemini_compatible_schema(value: Any) -> Any:
    """Remove JSON Schema keywords unsupported by Gemini's response schema.

    Flask routes still validate provider fields and enums before returning them
    to clients, so omitting this unsupported keyword does not trust extra keys.
    """
    if isinstance(value, dict):
        return {
            key: _gemini_compatible_schema(item)
            for key, item in value.items()
            if key != "additionalProperties"
        }
    if isinstance(value, list):
        return [_gemini_compatible_schema(item) for item in value]
    return value


class GeminiService:
    """Stateless structured text and vision calls to Gemini."""

    def __init__(self, client: Any | None = None, types_module: Any | None = None):
        if not os.getenv("GEMINI_API_KEY", "").strip():
            raise GeminiUnavailable("Gemini is not configured.")
        self.model = os.getenv("GEMINI_MODEL", "gemini-3.8-flash").strip()
        if not self.model:
            raise GeminiUnavailable("Gemini model configuration is missing.")
        self.max_output_tokens = _bounded_int(
            "GEMINI_MAX_OUTPUT_TOKENS", 800, 100, 1500,
        )
        timeout_ms = _bounded_int("GEMINI_TIMEOUT_MS", 12000, 1000, 30000)

        if client is None or types_module is None:
            try:
                from google import genai
                from google.genai import types
            except ImportError as error:
                raise GeminiUnavailable("Google Gen AI SDK is not installed.") from error
            types_module = types
            if client is None:
                client = genai.Client(
                    api_key=os.environ["GEMINI_API_KEY"],
                    http_options=types.HttpOptions(
                        timeout=timeout_ms,
                        retry_options=types.HttpRetryOptions(
                            attempts=1,
                            initial_delay=0.25,
                            max_delay=1.0,
                            exp_base=2,
                            jitter=0.2,
                            http_status_codes=[408, 500, 502, 503, 504, 529],
                        ),
                    ),
                )
        self._client = client
        self._types = types_module

    def structured_response(
        self,
        *,
        feature: str,
        instructions: str,
        prompt: str,
        schema: dict[str, Any],
        schema_name: str,
        max_output_tokens: int = 800,
        image_bytes: bytes | None = None,
        mime_type: str | None = None,
    ) -> dict[str, Any]:
        try:
            contents: Any = prompt
            if image_bytes is not None:
                if self._types is None or not mime_type:
                    raise GeminiUnavailable("Gemini image input is unavailable.")
                contents = [
                    prompt,
                    self._types.Part.from_bytes(data=image_bytes, mime_type=mime_type),
                ]

            config_values = {
                "system_instruction": instructions,
                "response_mime_type": "application/json",
                "response_schema": _gemini_compatible_schema(schema),
                "max_output_tokens": min(max_output_tokens, self.max_output_tokens),
                "temperature": 0.2,
            }
            # Vision is a bounded classification task; low thinking avoids
            # spending the limited free-tier budget on long internal reasoning.
            thinking_config = getattr(self._types, "ThinkingConfig", None)
            thinking_level = getattr(self._types, "ThinkingLevel", None)
            if feature in {"scan_motif", "scan_skin_tone"} and thinking_config and thinking_level:
                config_values["thinking_config"] = thinking_config(
                    thinking_level=thinking_level.LOW,
                )
            config = self._types.GenerateContentConfig(
                **config_values,
            )
            model = scan_model() if feature in {"scan_motif", "scan_skin_tone"} else self.model
            response = self._client.models.generate_content(
                model=model,
                contents=contents,
                config=config,
            )
        except Exception as error:
            if isinstance(error, GeminiUnavailable):
                raise
            status = 504 if (
                isinstance(error, TimeoutError)
                or "timeout" in type(error).__name__.casefold()
            ) else getattr(error, "code", None)
            if not isinstance(status, int):
                response_info = getattr(error, "response", None)
                candidate = getattr(response_info, "status_code", None)
                status = candidate if isinstance(candidate, int) else None
            # Do not log provider error text: it may include request metadata.
            logger.warning(
                "Gemini request failed feature=%s status=%s error=%s",
                feature,
                status,
                type(error).__name__,
            )
            failure = GeminiProviderError(status)
            if status == 429:
                failure.daily, failure.retry_after = quota_wait(error)
            raise failure from error

        usage = getattr(response, "usage_metadata", None)
        if usage is not None:
            logger.info(
                "Gemini request completed feature=%s model=%s input_tokens=%s output_tokens=%s",
                feature,
                model,
                getattr(usage, "prompt_token_count", None),
                getattr(usage, "candidates_token_count", None),
            )
        output_text = getattr(response, "text", None)
        if not isinstance(output_text, str) or not output_text.strip():
            candidates = getattr(response, "candidates", None) or []
            finish_reason = getattr(candidates[0], "finish_reason", None) if candidates else None
            prompt_feedback = getattr(response, "prompt_feedback", None)
            block_reason = getattr(prompt_feedback, "block_reason", None)
            logger.warning(
                "Gemini returned no structured text feature=%s finish_reason=%s block_reason=%s",
                feature,
                getattr(finish_reason, "name", finish_reason),
                getattr(block_reason, "name", block_reason),
            )
            raise GeminiProviderError(None, invalid_response=True)
        try:
            result = json.loads(output_text)
        except json.JSONDecodeError as error:
            raise GeminiProviderError(None, invalid_response=True) from error
        if not isinstance(result, dict):
            raise GeminiProviderError(None, invalid_response=True)
        return result
