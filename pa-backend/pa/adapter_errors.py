class AdapterError(RuntimeError):
    """A sanitized error suitable for a PA job result."""


class AdapterConfigurationError(AdapterError):
    """An approved endpoint or valid configuration is missing."""


class AdapterTransportError(AdapterError):
    """The integration request did not return a usable response."""

    def __init__(self, operation: str, status: int | None = None):
        self.status = status
        super().__init__(f"{operation} HTTP {status}" if status else f"{operation} unavailable")


class MarketUnavailable(AdapterError):
    """The requested instrument has insufficient, stale, or invalid market data."""


class MarketOutage(AdapterError):
    """The OHLCV integration itself is unavailable."""


class PendingDelivery(AdapterError):
    """An external send may have occurred and requires reconciliation."""
