"""Data collection for the explicitly configured, approved source registry."""

import base64
import json
import re
from datetime import UTC, datetime
from email.utils import parsedate_to_datetime
from urllib.parse import quote, urljoin, urlsplit
from xml.etree import ElementTree

from .adapter_errors import AdapterConfigurationError, AdapterError

_BROWSER_CARDS = """
const [selector, identity, title, link, limit] = arguments;
return Array.from(document.querySelectorAll(selector)).slice(0, limit + 1).map(node => {
  const heading = title ? node.querySelector(title) : null;
  const anchor = link ? node.querySelector(link) : null;
  return {id: node.getAttribute(identity), title: heading?.textContent?.trim() || null,
          url: anchor?.href || null, text: node.innerText.trim()};
});
"""


def checked_url(value, *, hosts=None, https=False):
    if not isinstance(value, str) or not value or re.search(r"[\s\\]", value):
        raise AdapterConfigurationError("Endpoint URL is missing or malformed")
    try:
        parsed = urlsplit(value)
        _ = parsed.port
    except ValueError:
        raise AdapterConfigurationError("Endpoint URL is malformed") from None
    if (
        parsed.scheme not in ({"https"} if https else {"http", "https"})
        or not parsed.hostname
        or parsed.username is not None
        or parsed.password is not None
        or parsed.fragment
    ):
        raise AdapterConfigurationError("Endpoint URL has unsupported components")
    if hosts is not None and parsed.hostname.lower() not in hosts:
        raise AdapterConfigurationError("Endpoint host is outside its configured allowlist")
    return value


def object_json(raw):
    def invalid_constant(value):
        raise ValueError(f"Invalid JSON constant {value}")

    return json.loads(raw, parse_constant=invalid_constant)


def iso_timestamp(value):
    if not isinstance(value, str) or "T" not in value:
        raise ValueError("Expected a timestamp with a timezone")
    timestamp = datetime.fromisoformat(value.replace("Z", "+00:00"))
    if timestamp.tzinfo is None:
        raise ValueError("Expected a timestamp with a timezone")
    return timestamp.astimezone(UTC)


def _published_at(value):
    if not value or not isinstance(value, str):
        return None
    try:
        return iso_timestamp(value).isoformat()
    except ValueError:
        try:
            stamp = parsedate_to_datetime(value)
            return stamp.astimezone(UTC).isoformat() if stamp.tzinfo is not None else None
        except (TypeError, ValueError, OverflowError):
            return None


def _string_id(value):
    if isinstance(value, str):
        return value.strip() or None
    if type(value) is int:
        return str(value)
    return None


def _xml_value(node, name):
    subnode = node.find(f"{{*}}{name}")
    return "".join(subnode.itertext()).strip() if subnode is not None else None


def _rss_items(raw, config):
    if re.search(br"<!\s*(DOCTYPE|ENTITY)\b", raw.replace(b"\x00", b""), re.IGNORECASE):
        raise ValueError("Unsupported XML declaration")
    root = ElementTree.fromstring(raw)
    family = root.tag.rsplit("}", 1)[-1].lower()
    if family not in {"rss", "feed", "rdf"}:
        raise ValueError("Unrecognized feed")
    entries = root.findall(".//{*}item" if family != "feed" else "{*}entry")
    for entry in entries:
        links = entry.findall("{*}link")
        link = next(
            (node for node in links if node.get("rel", "alternate") == "alternate"), None
        )
        url = (link.get("href") or link.text or "").strip() if link is not None else None
        native_id = _xml_value(entry, "guid") or _xml_value(entry, "id")
        if not native_id and config.get("allow_link_identity") is True:
            native_id = url
        yield native_id, url, _xml_value(entry, "published") or _xml_value(
            entry, "pubDate"
        ) or _xml_value(entry, "updated"), {
            "title": _xml_value(entry, "title"),
            "body": _xml_value(entry, "content") or _xml_value(entry, "description")
            or _xml_value(entry, "summary"),
            "author": _xml_value(entry, "author") or _xml_value(entry, "creator"),
            "xml": ElementTree.tostring(entry, encoding="unicode"),
        }


def _at_path(value, path):
    for segment in path.split(".") if path else []:
        value = value.get(segment) if isinstance(value, dict) else None
    return value


def _json_items(raw, config):
    path = config.get("items_path", "items")
    identity_fields = config.get("id_fields", ["id"])
    if not isinstance(path, str) or not isinstance(identity_fields, list) or not identity_fields or not all(
        isinstance(field, str) and field for field in identity_fields
    ):
        raise ValueError("Invalid JSON source configuration")
    items = _at_path(object_json(raw), path)
    if not isinstance(items, list):
        raise ValueError("JSON source items must be a list")
    for item in items:
        if not isinstance(item, dict):
            yield None, None, None, item
            continue
        key = [_string_id(_at_path(item, field)) for field in identity_fields]
        native_id = None
        if all(key):
            native_id = key[0] if len(key) == 1 else json.dumps(key, separators=(",", ":"))
        yield native_id, _at_path(item, config.get("url_field", "url")), _at_path(
            item, config.get("published_at_field", "published_at")
        ), item


def _browser_page(request, browser_url, allowed_hosts, url, config, limit):
    endpoint = checked_url(browser_url).rstrip("/")
    selector = config.get("item_selector")
    attribute = config.get("id_attribute")
    title = config.get("title_selector")
    link = config.get("link_selector", "a[href]")
    if not isinstance(selector, str) or not selector or not isinstance(attribute, str) or not attribute:
        raise AdapterConfigurationError("Firefox collection requires an item selector and native ID attribute")
    if any(value is not None and not isinstance(value, str) for value in (title, link)):
        raise AdapterConfigurationError("Firefox selectors must be strings")

    def webdriver(method, path, **kwargs):
        value = object_json(request("firefox", method, endpoint + path, **kwargs).content)
        if not isinstance(value, dict) or "value" not in value:
            raise AdapterError("Firefox returned an invalid WebDriver envelope")
        return value["value"]

    session = webdriver(
        "POST", "/session", json={"capabilities": {"alwaysMatch": {
            "browserName": "firefox", "acceptInsecureCerts": False,
            "moz:firefoxOptions": {"args": ["-headless"]},
            "timeouts": {"pageLoad": 25000, "script": 10000, "implicit": 0},
        }}}, timeout=35,
    )
    session_id = session.get("sessionId") if isinstance(session, dict) else None
    if not isinstance(session_id, str) or not session_id:
        raise AdapterError("Firefox session ID is missing")
    path = f"/session/{quote(session_id, safe='')}"
    issues = []
    raw = None
    rows = []
    try:
        webdriver("POST", f"{path}/url", json={"url": url}, timeout=30)
        checked_url(webdriver("GET", f"{path}/url"), hosts=allowed_hosts, https=True)
        page = webdriver("GET", f"{path}/source")
        if not isinstance(page, str):
            raise AdapterError("Firefox page source is invalid")
        raw = page.encode("utf-8")
        data = webdriver("POST", f"{path}/execute/sync", json={
            "script": _BROWSER_CARDS, "args": [selector, attribute, title, link, limit],
        })
        if not isinstance(data, list):
            raise AdapterError("Firefox item result is invalid")
        rows = [
            (item.get("id"), item.get("url"), None, item)
            for item in data
            if isinstance(item, dict)
        ]
    except (AdapterError, ValueError, TypeError):
        if raw is None:
            raise
        issues.append({"code": "FIREFOX_EXTRACTION_FAILED"})
    finally:
        try:
            webdriver("DELETE", path, timeout=10)
        except (AdapterError, ValueError, TypeError):
            issues.append({"code": "FIREFOX_CLEANUP_FAILED"})
    return raw, rows, issues


def fetch_source(request, source, allowed_hosts, browser_url=None, credential_headers=None):
    parser = source.get("parser_key")
    if parser not in {"rss_generic", "json_items", "firefox_cards"}:
        raise AdapterConfigurationError("Source parser is unsupported")
    url = checked_url(source.get("source_url"), hosts=allowed_hosts, https=True)
    config = source.get("parser_options") or {}
    if not isinstance(config, dict):
        raise AdapterConfigurationError("Source parser options must be an object")
    limit = config.get("max_items", 100)
    if type(limit) is not int or not 1 <= limit <= 1000:
        raise AdapterConfigurationError("Source max_items must be between 1 and 1000")

    issues = []
    error = None
    if parser == "firefox_cards":
        if credential_headers:
            raise AdapterConfigurationError("Firefox source collection does not accept bearer credentials")
        raw, rows, issues = _browser_page(request, browser_url, allowed_hosts, url, config, limit)
        content_type = "text/html; charset=utf-8"
        if any(issue["code"] == "FIREFOX_EXTRACTION_FAILED" for issue in issues):
            error = "PARSER_FAILED"
    else:
        headers = {
            "Accept": "application/rss+xml, application/atom+xml, application/xml"
            if parser == "rss_generic" else "application/json",
            **(credential_headers or {}),
        }
        user_agent = config.get("user_agent")
        if user_agent is not None:
            if not isinstance(user_agent, str) or not user_agent.isascii() or re.search(r"[\x00-\x1f\x7f]", user_agent):
                raise AdapterConfigurationError("Source user agent is invalid")
            headers["User-Agent"] = user_agent
        response = request("source", "GET", url, headers=headers)
        raw = response.content
        content_type = response.headers.get("content-type", "application/octet-stream")
        parse = _rss_items if parser == "rss_generic" else _json_items
        try:
            rows = list(parse(raw, config))
        except (ValueError, ElementTree.ParseError, TypeError, AttributeError):
            rows = []
            error = "PARSER_FAILED"

    observed_at = datetime.now(UTC).isoformat()
    try:
        body = raw.decode("utf-8")
        encoding = "utf-8"
    except UnicodeDecodeError:
        body = base64.b64encode(raw).decode("ascii")
        encoding = "base64"

    if len(rows) > limit:
        issues.append({"code": "COLLECTION_LIMIT_REACHED", "limit": limit})
    items = []
    for index, (native_id, item_url, timestamp, payload) in enumerate(rows[:limit]):
        native_id = _string_id(native_id)
        if not native_id or len(native_id) > 1024:
            issues.append({"code": "MISSING_OR_INVALID_ITEM_ID", "index": index})
            continue
        if isinstance(item_url, str) and item_url:
            try:
                item_url = checked_url(urljoin(url, item_url))
            except AdapterConfigurationError:
                issues.append({"code": "INVALID_ITEM_URL", "index": index})
                item_url = url
        else:
            item_url = url
        items.append({"external_id": native_id, "source_url": item_url, "published_at": _published_at(timestamp),
                      "payload": payload})

    return {"body": body, "body_encoding": encoding, "content_type": content_type,
            "observed_at": observed_at, "items": items, "issues": issues, "error": error}
