"""Validation and reproducible indicator calculations for the existing OHLCV input."""

import hashlib
import json
import math
from importlib.metadata import version

from .adapter_errors import MarketUnavailable
from .adapter_sources import iso_timestamp

BAR_FIELDS = ("open", "high", "low", "close", "volume")
MARKET_FIELDS = (
    "instrument_id", "exchange", "interval", "timezone", "currency", "adjustment_basis",
    "source", "observed_at",
)
INDICATOR_WINDOWS = {"sma": [20, 50], "rsi": 14, "atr": 14, "macd": [12, 26, 9], "volume_sma": 20}


def _price(value):
    if type(value) not in (int, float):
        raise ValueError("OHLCV value must be a number")
    if not math.isfinite(value):
        raise ValueError("OHLCV value must be finite")
    return value


def validate_market(data, instrument, as_of, lookback, max_age_hours):
    """Require completed, chronological, named bars with a reproducible price basis."""
    try:
        cutoff = iso_timestamp(as_of)
        if not isinstance(data, dict) or not all(
            isinstance(data.get(key), str) and data[key].strip() for key in MARKET_FIELDS
        ):
            raise ValueError("OHLCV metadata is incomplete")
        if data["instrument_id"] != instrument["instrument_id"] or data["exchange"] != instrument["exchange"]:
            raise ValueError("OHLCV instrument or exchange does not match the request")
        observed = iso_timestamp(data["observed_at"])
        raw_bars = data["bars"]
        if not isinstance(raw_bars, list) or len(raw_bars) > 5000:
            raise ValueError("OHLCV bars must be a bounded array")
        if len(raw_bars) < 50:
            raise ValueError("OHLCV input has fewer than 50 bars for the configured indicators")
        bars = []
        previous = None
        for raw_bar in raw_bars:
            if not isinstance(raw_bar, dict):
                raise ValueError("OHLCV bar must be an object")
            timestamp = iso_timestamp(raw_bar["timestamp"])
            if (previous is not None and timestamp <= previous) or timestamp > cutoff or timestamp > observed:
                raise ValueError("OHLCV bars are unordered, duplicated, future, or incompletely observed")
            previous = timestamp
            bar = {key: _price(raw_bar[key]) for key in BAR_FIELDS}
            if (
                bar["volume"] < 0
                or bar["low"] <= 0
                or bar["high"] < max(bar["open"], bar["close"], bar["low"])
                or bar["low"] > min(bar["open"], bar["close"])
            ):
                raise ValueError("OHLCV bar has inconsistent prices or volume")
            bars.append({"timestamp": timestamp.isoformat(), **bar})
        if (cutoff - previous).total_seconds() > max_age_hours * 3600:
            raise ValueError("OHLCV bars are stale for the requested cutoff")
        coverage = {}
        if data.get("coverage") is not None:
            first = iso_timestamp(data["coverage"]["complete_from"])
            last = iso_timestamp(data["coverage"]["complete_through"])
            if first > last or last > min(cutoff, observed):
                raise ValueError("OHLCV coverage window is invalid")
            coverage = {"coverage": {"complete_from": first.isoformat(), "complete_through": last.isoformat()}}
        retained = bars[-lookback:]
        if coverage and len(retained) < len(bars):
            first_retained = iso_timestamp(retained[0]["timestamp"])
            coverage["coverage"]["complete_from"] = max(first, first_retained).isoformat()
        return {**{key: data[key] for key in MARKET_FIELDS}, "observed_at": observed.isoformat(),
                "as_of": cutoff.isoformat(), "bars": retained, **coverage}
    except (KeyError, TypeError, ValueError, OverflowError) as error:
        raise MarketUnavailable(f"Invalid OHLCV input: {error}") from None


def calculate_indicators(market):
    """Compute indicators from validated inputs and retain the complete output series."""
    import pandas as pd
    from ta.momentum import RSIIndicator
    from ta.trend import MACD, SMAIndicator
    from ta.volatility import AverageTrueRange

    frame = pd.DataFrame(market["bars"])
    if len(frame) < 50:
        raise MarketUnavailable("Technical calculations require at least 50 bars")
    close = frame["close"]
    volume = frame["volume"]
    macd = MACD(close, window_fast=12, window_slow=26, window_sign=9, fillna=False)
    atr = AverageTrueRange(frame["high"], frame["low"], close, window=14, fillna=False).average_true_range()
    # ta seeds the ATR prefix with zero. These rows do not have a full window.
    atr = atr.mask(atr.index < 13)
    indicators = {
        "sma_20": SMAIndicator(close, window=20, fillna=False).sma_indicator(),
        "sma_50": SMAIndicator(close, window=50, fillna=False).sma_indicator(),
        "rsi_14": RSIIndicator(close, window=14, fillna=False).rsi(),
        "atr_14": atr,
        "macd": macd.macd(),
        "macd_signal": macd.macd_signal(),
        "macd_histogram": macd.macd_diff(),
        "volume_sma_20": SMAIndicator(volume, window=20, fillna=False).sma_indicator(),
    }
    series = []
    for position, timestamp in enumerate(frame["timestamp"]):
        values = {
            name: float(values.iat[position]) if math.isfinite(values.iat[position]) else None
            for name, values in indicators.items()
        }
        series.append({"timestamp": timestamp, **values})
    latest = {
        **series[-1],
        "close": float(close.iat[-1]),
        "volume": float(volume.iat[-1]),
    }
    if any(value is None for value in latest.values()):
        raise MarketUnavailable("Latest technical indicators are unavailable")
    canonical = json.dumps(market, sort_keys=True, separators=(",", ":"), allow_nan=False).encode()
    return {
        "instrument_id": market["instrument_id"],
        "as_of": market["as_of"],
        "market_sha256": hashlib.sha256(canonical).hexdigest(),
        "library": "ta",
        "library_version": version("ta"),
        "pandas_version": version("pandas"),
        "settings": {"windows": INDICATOR_WINDOWS, "fillna": False},
        "series": series,
        "latest": latest,
    }
