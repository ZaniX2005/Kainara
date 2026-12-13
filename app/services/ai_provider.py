"""Provider selection and a narrow, structured-response interface."""

import base64
import os
from typing import Any

from app.services.gemini_service import (
    GeminiService,
    GeminiUnavailable,
    gemini_features_enabled,
    scan_model,
)
from app.services.openai_service import (
    OpenAIService,
    OpenAIUnavailable,
    openai_features_enabled,
)


class AIProviderUnavailable(RuntimeError):
    pass


class AIProviderService:
    def __init__(self, provider: str | None = None):
        self.provider = (provider or os.getenv("AI_PROVIDER", "gemini")).strip().casefold()
        if self.provider == "gemini":
            if not gemini_features_enabled():
                raise AIProviderUnavailable("Gemini is disabled or not configured.")
            try:
                self._client = GeminiService()
            except GeminiUnavailable as error:
                raise AIProviderUnavailable("Gemini is unavailable.") from error
        elif self.provider == "openai":
            if not openai_features_enabled():
                raise AIProviderUnavailable("Optional OpenAI provider is disabled.")
            try:
                self._client = OpenAIService()
            except OpenAIUnavailable as error:
                raise AIProviderUnavailable("OpenAI is unavailable.") from error
        else:
            raise AIProviderUnavailable("Configured AI provider is unsupported.")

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
        if self.provider == "gemini":
            return self._client.structured_response(
                feature=feature,
                instructions=instructions,
                prompt=prompt,
                schema=schema,
                schema_name=schema_name,
                max_output_tokens=max_output_tokens,
                image_bytes=image_bytes,
                mime_type=mime_type,
            )

        content = [{"type": "input_text", "text": prompt}]
        if image_bytes is not None:
            if not mime_type:
                raise AIProviderUnavailable("Image MIME type is required.")
            data_url = f"data:{mime_type};base64,{base64.b64encode(image_bytes).decode('ascii')}"
            content.append({"type": "input_image", "image_url": data_url, "detail": "high"})
        return self._client.structured_response(
            feature=feature,
            instructions=instructions,
            input=[{"role": "user", "content": content}],
            schema=schema,
            schema_name=schema_name,
            max_output_tokens=max_output_tokens,
        )


def active_ai_provider_status() -> dict[str, Any]:
    provider = os.getenv("AI_PROVIDER", "gemini").strip().casefold()
    if provider == "gemini":
        return {
            "provider": "gemini",
            "enabled": gemini_features_enabled(),
            "scan_model": scan_model(),
            "model": os.getenv("GEMINI_MODEL", "gemini-3.8-flash").strip(),
        }
    if provider == "openai":
        return {
            "provider": "openai",
            "enabled": openai_features_enabled(),
            "model": os.getenv("OPENAI_MODEL", "").strip() or None,
        }
    return {"provider": "unavailable", "enabled": False, "model": None}
