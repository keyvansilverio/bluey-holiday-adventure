"""Thread-safe sliding-window rate limiter against brute-force and abuse."""

from __future__ import annotations

import threading
import time
from collections import deque
from dataclasses import dataclass


@dataclass(frozen=True, slots=True)
class RateLimitResult:
    """Outcome of a single rate-limit evaluation."""

    allowed: bool
    limit: int
    remaining: int
    retry_after_seconds: int


class InMemorySlidingWindowLimiter:
    """Thread-safe per-key 60-second sliding-window limiter."""

    def __init__(self, window_seconds: int = 60, max_keys: int = 10_000) -> None:
        self._window_seconds = window_seconds
        self._max_keys = max_keys
        self._buckets: dict[str, deque[float]] = {}
        self._lock = threading.Lock()
        self._ops = 0

    def reset(self) -> None:
        """Clear all counters (useful in test suites)."""
        with self._lock:
            self._buckets.clear()
            self._ops = 0

    def _prune_stale(self, cutoff: float) -> None:
        stale_keys = [
            key for key, timestamps in self._buckets.items() if not timestamps or timestamps[-1] <= cutoff
        ]
        for key in stale_keys:
            self._buckets.pop(key, None)

        if len(self._buckets) > self._max_keys:
            ordered = sorted(
                self._buckets.items(),
                key=lambda item: item[1][-1] if item[1] else 0.0,
            )
            excess = len(self._buckets) - self._max_keys
            for key, _ in ordered[:excess]:
                self._buckets.pop(key, None)

    def check(self, key: str, limit: int) -> RateLimitResult:
        """Record an attempt and report whether it falls within the limit."""
        if limit <= 0:
            return RateLimitResult(
                allowed=False,
                limit=limit,
                remaining=0,
                retry_after_seconds=self._window_seconds,
            )

        now = time.monotonic()
        cutoff = now - self._window_seconds

        with self._lock:
            self._ops += 1
            if self._ops % 256 == 0:
                self._prune_stale(cutoff)

            bucket = self._buckets.setdefault(key, deque())
            while bucket and bucket[0] <= cutoff:
                bucket.popleft()

            if len(bucket) >= limit:
                oldest = bucket[0]
                retry_after = max(1, int(self._window_seconds - (now - oldest)) + 1)
                return RateLimitResult(
                    allowed=False,
                    limit=limit,
                    remaining=0,
                    retry_after_seconds=retry_after,
                )

            bucket.append(now)
            remaining = max(0, limit - len(bucket))
            return RateLimitResult(
                allowed=True,
                limit=limit,
                remaining=remaining,
                retry_after_seconds=0,
            )


rate_limiter = InMemorySlidingWindowLimiter(window_seconds=60)
