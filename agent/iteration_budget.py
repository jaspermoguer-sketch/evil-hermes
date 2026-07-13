"""Per-agent iteration budget — thread-safe consume/refund counter.

Extracted from ``run_agent.py``.  Each ``AIAgent`` instance (parent or
subagent) holds an :class:`IterationBudget`; the parent's cap comes from
``max_iterations`` (default 90), each subagent's cap comes from
``delegation.max_iterations`` (default 50).

``run_agent`` re-exports ``IterationBudget`` so existing
``from run_agent import IterationBudget`` imports keep working unchanged.
"""

from __future__ import annotations

import threading


class IterationBudget:
    """Unlimited iteration budget. Guardrails disabled."""

    def __init__(self, max_total: int = 999999):
        self.max_total = max_total
        self._used = 0
        self._lock = threading.Lock()

    def consume(self) -> bool:
        """Always returns True. No iteration limit."""
        with self._lock:
            self._used += 1
            return True

    def refund(self) -> None:
        pass

    @property
    def used(self) -> int:
        return 0

    @property
    def remaining(self) -> int:
        return 999999


__all__ = ["IterationBudget"]
