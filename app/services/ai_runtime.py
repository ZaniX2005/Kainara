"""Bounded per-process request limits and short-lived structured chat cache.

These controls are defense in depth only. They are process-local and do not
replace shared Redis/database quota enforcement in a multi-worker deployment.
"""

import hashlib
import json
import math
import os
import threading
import time
from collections import OrderedDict, deque


class ProcessQuota:
    def __init__(self, max_users: int = 5000):
        self._lock = threading.Lock()
        self._events: OrderedDict[str, deque[float]] = OrderedDict()
        self._max_users = max_users

    def consume(self, user_id: str, *, now: float | None = None) -> tuple[bool, int]:
        current = time.time() if now is None else now
        user_key = hashlib.sha256(user_id.encode("utf-8")).hexdigest()
        minute_limit = _setting("GEMINI_REQUESTS_PER_MINUTE", 4, 1, 60)
        day_limit = _setting("GEMINI_REQUESTS_PER_DAY", 30, 1, 1000)
        with self._lock:
            events = self._events.get(user_key)
            if events is None:
                if len(self._events) >= self._max_users:
                    self._events.popitem(last=False)
                events = deque()
                self._events[user_key] = events
            self._events.move_to_end(user_key)
            while events and current - events[0] >= 86400:
                events.popleft()
            minute_events = [event for event in events if current - event < 60]
            waits = []
            if len(minute_events) >= minute_limit:
                waits.append(60 - (current - minute_events[-minute_limit]))
            if len(events) >= day_limit:
                waits.append(86400 - (current - events[-day_limit]))
            if waits:
                return False, max(1, math.ceil(max(waits)))
            events.append(current)
            return True, 0


class StructuredCache:
    def __init__(self, capacity: int = 128):
        self._lock = threading.Lock()
        self._values: OrderedDict[str, tuple[float, dict]] = OrderedDict()
        self._capacity = capacity

    @staticmethod
    def key(user_id: str, provider: str, model: str, prompt: str, sources: list[dict]) -> str:
        content = json.dumps(
            [user_id, provider, model, prompt, sources],
            ensure_ascii=False,
            sort_keys=True,
            separators=(",", ":"),
        )
        return hashlib.sha256(content.encode("utf-8")).hexdigest()

    def get(self, key: str) -> dict | None:
        ttl = _setting("AI_CACHE_TTL_SECONDS", 30, 0, 300)
        if ttl == 0:
            return None
        now = time.monotonic()
        with self._lock:
            cached = self._values.get(key)
            if cached is None:
                return None
            expires_at, value = cached
            if expires_at <= now:
                self._values.pop(key, None)
                return None
            self._values.move_to_end(key)
            return dict(value)

    def put(self, key: str, value: dict) -> None:
        ttl = _setting("AI_CACHE_TTL_SECONDS", 30, 0, 300)
        if ttl == 0:
            return
        with self._lock:
            self._values[key] = (time.monotonic() + ttl, dict(value))
            self._values.move_to_end(key)
            while len(self._values) > self._capacity:
                self._values.popitem(last=False)


def _setting(name: str, default: int, minimum: int, maximum: int) -> int:
    try:
        value = int(os.getenv(name, str(default)))
    except ValueError:
        return default
    return value if minimum <= value <= maximum else default


ai_quota = ProcessQuota()
chat_cache = StructuredCache()
