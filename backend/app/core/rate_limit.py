"""Basit, süreç içi kayan pencere rate limit (NFR-06).

Tek API süreci için yeterlidir; birden fazla worker çalıştırılırsa Redis gibi paylaşılan
bir depoya taşınmalıdır.
"""

import math
import time
from collections import defaultdict, deque

from app.core.errors import AppError


class RateLimiter:
    def __init__(self) -> None:
        self._hits: dict[str, deque[float]] = defaultdict(deque)

    def _recent(self, key: str, window_seconds: float, now: float) -> deque[float]:
        hits = self._hits[key]
        while hits and hits[0] <= now - window_seconds:
            hits.popleft()
        return hits

    def check(self, key: str, limit: int, window_seconds: float) -> None:
        """Limit dolduysa RATE_LIMITED (429) fırlatır; saymaz."""
        now = time.monotonic()
        hits = self._recent(key, window_seconds, now)
        if len(hits) >= limit:
            retry_after = math.ceil(hits[0] + window_seconds - now)
            raise AppError(
                429,
                "RATE_LIMITED",
                "Çok fazla deneme. Biraz bekleyip tekrar dene.",
                {"retry_after": retry_after},
            )

    def record(self, key: str) -> None:
        self._hits[key].append(time.monotonic())

    def hit(self, key: str, limit: int, window_seconds: float) -> None:
        """Kontrol et ve say (her isteğin sayıldığı uçlar için, ör. okutma)."""
        self.check(key, limit, window_seconds)
        self.record(key)

    def reset(self) -> None:
        self._hits.clear()


limiter = RateLimiter()
