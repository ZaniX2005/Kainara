import os
import unittest
from types import SimpleNamespace
from unittest.mock import Mock, patch

from app.services.ai_runtime import ProcessQuota, StructuredCache
from app.services.gemini_service import (
    GeminiProviderError,
    GeminiService,
    gemini_features_enabled,
    quota_wait,
)


class FakeTypes:
    class ThinkingLevel:
        LOW = "LOW"

    class ThinkingConfig:
        def __init__(self, **kwargs):
            self.values = kwargs

    class GenerateContentConfig:
        def __init__(self, **kwargs):
            self.values = kwargs

    class Part:
        @staticmethod
        def from_bytes(*, data, mime_type):
            return {"data": data, "mime_type": mime_type}


class GeminiServiceTests(unittest.TestCase):
    def setUp(self):
        self.client = SimpleNamespace(
            models=SimpleNamespace(
                generate_content=Mock(
                    return_value=SimpleNamespace(
                        text='{"ok":true}',
                        usage_metadata=SimpleNamespace(
                            prompt_token_count=3,
                            candidates_token_count=2,
                        ),
                    )
                )
            )
        )
        self.env = patch.dict(os.environ, {
            "GEMINI_API_KEY": "unit-test-key",
            "GEMINI_MODEL": "gemini-3.8-flash",
            "GEMINI_MAX_OUTPUT_TOKENS": "500",
        })
        self.env.start()
        self.addCleanup(self.env.stop)

    def test_structured_text_uses_model_and_schema_without_printing_key(self):
        service = GeminiService(client=self.client, types_module=FakeTypes)
        result = service.structured_response(
            feature="chat",
            instructions="Only return schema JSON.",
            prompt="Explain motif data.",
            schema={"type": "object"},
            schema_name="test_schema",
            max_output_tokens=900,
        )

        self.assertEqual(result, {"ok": True})
        args = self.client.models.generate_content.call_args.kwargs
        self.assertEqual(args["model"], "gemini-3.8-flash")
        self.assertEqual(args["contents"], "Explain motif data.")
        self.assertEqual(args["config"].values["max_output_tokens"], 500)
        self.assertEqual(args["config"].values["response_mime_type"], "application/json")

    def test_structured_vision_sends_bytes_and_mime_type(self):
        service = GeminiService(client=self.client, types_module=FakeTypes)
        service.structured_response(
            feature="scan_motif",
            instructions="Inspect fabric only.",
            prompt="Compare with the listed motifs.",
            schema={"type": "object"},
            schema_name="test_schema",
            image_bytes=b"image-bytes",
            mime_type="image/png",
        )

        contents = self.client.models.generate_content.call_args.kwargs["contents"]
        self.assertEqual(contents[1], {"data": b"image-bytes", "mime_type": "image/png"})

    def test_gemini_schema_omits_unsupported_additional_properties_recursively(self):
        service = GeminiService(client=self.client, types_module=FakeTypes)
        original_schema = {
            "type": "object",
            "additionalProperties": False,
            "properties": {
                "nested": {
                    "type": "object",
                    "additionalProperties": False,
                    "properties": {"name": {"type": "string"}},
                },
            },
        }
        service.structured_response(
            feature="chat",
            instructions="instructions",
            prompt="prompt",
            schema=original_schema,
            schema_name="test_schema",
        )

        sent_schema = self.client.models.generate_content.call_args.kwargs[
            "config"
        ].values["response_schema"]
        self.assertNotIn("additionalProperties", sent_schema)
        self.assertNotIn("additionalProperties", sent_schema["properties"]["nested"])
        self.assertIn("additionalProperties", original_schema)

    def test_scan_model_is_independent_of_chat(self):
        with patch.dict(os.environ, {"GEMINI_SCAN_MODEL": ""}):
            service = GeminiService(client=self.client, types_module=FakeTypes)
            for feature in ("scan_motif", "scan_skin_tone"):
                service.structured_response(
                    feature=feature, instructions="test", prompt="test",
                    schema={"type": "object"}, schema_name="test",
                )
                self.assertEqual(self.client.models.generate_content.call_args.kwargs["model"],
                                 "gemini-3.5-flash-lite")
            self.assertEqual(self.client.models.generate_content.call_count, 2)

    def test_quota_delay_and_daily_scope(self):
        details = [{"retryDelay": "12.2s"}]
        error = SimpleNamespace(details={"error": {"details": details}})
        self.assertEqual(quota_wait(error), (False, 13))
        details.append({"violations": [{"quotaId": "GenerateRequestsPerDayPerProjectPerModel"}]})
        daily, delay = quota_wait(error)
        self.assertTrue(daily)
        if delay is not None:
            self.assertTrue(0 < delay <= 90000)
        self.assertEqual(quota_wait(RuntimeError()), (False, None))

    def test_simultaneous_limits_use_longer_wait(self):
        with patch.dict(os.environ, {"GEMINI_REQUESTS_PER_MINUTE": "1",
                                     "GEMINI_REQUESTS_PER_DAY": "1"}):
            quota = ProcessQuota()
            self.assertEqual(quota.consume("test", now=1), (True, 0))
            self.assertEqual(quota.consume("test", now=1.5), (False, 86400))

    def test_vision_classification_uses_low_thinking_budget(self):
        service = GeminiService(client=self.client, types_module=FakeTypes)
        service.structured_response(
            feature="scan_motif",
            instructions="instructions",
            prompt="prompt",
            schema={"type": "object"},
            schema_name="motif_scan",
        )

        config = self.client.models.generate_content.call_args.kwargs["config"]
        self.assertEqual(config.values["thinking_config"].values["thinking_level"], "LOW")

    def test_provider_error_status_is_retained_without_provider_message(self):
        upstream_error = RuntimeError("sensitive upstream details")
        upstream_error.code = 429
        self.client.models.generate_content.side_effect = upstream_error
        service = GeminiService(client=self.client, types_module=FakeTypes)

        with self.assertRaises(GeminiProviderError) as raised:
            service.structured_response(
                feature="chat",
                instructions="instructions",
                prompt="prompt",
                schema={"type": "object"},
                schema_name="test_schema",
            )

        self.assertEqual(raised.exception.status_code, 429)
        self.assertNotIn("unit-test-key", str(raised.exception))

    def test_legacy_ai_enabled_flag_cannot_enable_gemini(self):
        with patch.dict(os.environ, {
            "AI_ENABLED": "true",
            "GEMINI_FEATURES_ENABLED": "true",
            "GEMINI_API_KEY": "unit-test-key",
        }, clear=True), patch(
            "app.services.gemini_service.importlib.util.find_spec",
            return_value=object(),
        ):
            self.assertFalse(gemini_features_enabled())

    def test_gemini_requires_explicit_usage_approval_and_feature_flag(self):
        flags = {
            "GEMINI_FEATURES_ENABLED": "true",
            "GEMINI_USAGE_APPROVED": "true",
            "GEMINI_API_KEY": "unit-test-key",
        }
        with patch.dict(os.environ, flags, clear=True), patch(
            "app.services.gemini_service.importlib.util.find_spec",
            return_value=object(),
        ):
            self.assertTrue(gemini_features_enabled())
        with patch.dict(os.environ, {**flags, "GEMINI_USAGE_APPROVED": "false"}, clear=True), patch(
            "app.services.gemini_service.importlib.util.find_spec",
            return_value=object(),
        ):
            self.assertFalse(gemini_features_enabled())

    def test_gemini_specific_false_flag_overrides_legacy_true(self):
        with patch.dict(os.environ, {
            "AI_ENABLED": "true",
            "GEMINI_FEATURES_ENABLED": "false",
            "GEMINI_API_KEY": "unit-test-key",
        }, clear=True), patch(
            "app.services.gemini_service.importlib.util.find_spec",
            return_value=object(),
        ):
            self.assertFalse(gemini_features_enabled())

    def test_invalid_json_is_rejected(self):
        self.client.models.generate_content.return_value.text = "not json"
        service = GeminiService(client=self.client, types_module=FakeTypes)

        with self.assertRaises(GeminiProviderError):
            service.structured_response(
                feature="chat",
                instructions="instructions",
                prompt="prompt",
                schema={"type": "object"},
                schema_name="test_schema",
            )


class RuntimeControlTests(unittest.TestCase):
    def test_quota_enforces_per_user_minute_and_day_windows(self):
        quota = ProcessQuota(max_users=2)
        with patch.dict(os.environ, {
            "GEMINI_REQUESTS_PER_MINUTE": "2",
            "GEMINI_REQUESTS_PER_DAY": "3",
        }):
            self.assertEqual(quota.consume("user-a", now=1000), (True, 0))
            self.assertEqual(quota.consume("user-a", now=1001), (True, 0))
            allowed, retry = quota.consume("user-a", now=1002)
            self.assertFalse(allowed)
            self.assertGreater(retry, 0)
            self.assertEqual(quota.consume("user-b", now=1002), (True, 0))

    def test_chat_cache_is_scoped_to_user_and_provider(self):
        cache = StructuredCache()
        key = cache.key("user-a", "gemini", "gemini-3.8-flash", "question", [])
        other_user = cache.key("user-b", "gemini", "gemini-3.8-flash", "question", [])
        with patch.dict(os.environ, {"AI_CACHE_TTL_SECONDS": "30"}):
            cache.put(key, {"answer": "cached"})
            self.assertEqual(cache.get(key), {"answer": "cached"})
            self.assertIsNone(cache.get(other_user))


if __name__ == "__main__":
    unittest.main()


class OptionalOpenAIConfigurationTests(unittest.TestCase):
    def test_openai_provider_requires_explicit_model(self):
        from unittest.mock import patch
        from app.services.openai_service import openai_features_enabled

        with patch.dict("os.environ", {
            "OPENAI_FEATURES_ENABLED": "true",
            "OPENAI_API_KEY": "test-key-not-real",
        }, clear=True):
            self.assertFalse(openai_features_enabled())
