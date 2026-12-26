"""Portable station files. No network access or paths supplied by the UI."""
import configparser
import json
import re
from urllib.parse import quote, unquote, urlsplit

LIMIT = 512 * 1024
FIELDS = {"name", "url", "country", "favorite", "rank"}


def validate(data):
    if (not isinstance(data, dict) or set(data) != {"version", "stations"}
            or type(data["version"]) is not int or data["version"] != 1
            or not isinstance(data["stations"], list) or len(data["stations"]) > 500):
        raise ValueError
    rows = data["stations"]
    for row in rows:
        if (not isinstance(row, dict) or set(row) != FIELDS or type(row["favorite"]) is not bool
                or type(row["rank"]) is not int or row["country"] not in ("France", "Austria", "Greece", "Other")
                or not isinstance(row["name"], str) or not 1 <= len(row["name"].strip()) <= 80
                or not isinstance(row["url"], str) or len(row["url"]) > 2048
                or re.search(r'[\x00-\x1f\x7f]', row["name"] + row["url"])):
            raise ValueError
        url = row["url"]
        parts = urlsplit(url)
        if (parts.scheme not in ("http", "https") or not parts.hostname or parts.port == 0
                or parts.username is not None or re.search(r'[\s\\#"<>{}]', url)
                or parts.netloc.endswith(":") or len(parts.hostname) > 253
                or (":" not in parts.hostname and not all(
                    re.fullmatch(r"[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?", label, re.I)
                    for label in parts.hostname.split(".")))):
            raise ValueError
    if sorted(row["rank"] for row in rows) != list(range(len(rows))):
        raise ValueError
    return rows


def transfer(folder, action, rows):
    if action == "import":
        path = folder / "stations-import.json"
        if path.is_symlink() or not path.is_file():
            return {"message": "Place stations-import.json in the configuration folder."}
        with path.open("rb") as file:
            raw = file.read(LIMIT + 1)
        if len(raw) > LIMIT:
            raise ValueError
        return {"rows": validate(json.loads(raw.decode("utf8")))}
    if action != "export":
        raise ValueError
    data = {"version": 1, "stations": rows}
    for row in validate(data):
        parts = urlsplit(row["url"])
        if (parts.query not in ("", "id=openapi") or
                re.search(r"token|password|secret|api[-_]?key|signature|auth=|@", unquote(parts.path), re.I)):
            return {"message": "Export cancelled. Remove private links or custom queries first."}
    raw = json.dumps(data, ensure_ascii=False, indent=2).encode()
    if len(raw) > LIMIT:
        raise ValueError
    name = "stations-export.json"
    try:
        with (folder / name).open("xb") as file:
            file.write(raw)
    except FileExistsError:
        return {"message": "Move the existing stations-export.json before exporting again."}
    return {"message": f"Saved {len(rows)} stations to {name}."}


def respond(folder, request, atomic):
    parser = configparser.ConfigParser(interpolation=None)
    parser.read(request)
    raw = parser.get("General", "request", fallback="")
    if not raw:
        return
    request.unlink(missing_ok=True)
    tag = ""
    try:
        tag, action, rows = json.loads(unquote(raw.strip('"')))
        result = transfer(folder, action, rows)
        payload = quote(json.dumps([tag, result], ensure_ascii=False))
    except (ValueError, TypeError, RecursionError, OSError):
        payload = quote(json.dumps([tag, {"message": "Cannot read or save this library. Check format and size."}]))
    atomic(request.with_name("result.ini"), "[General]\nresult=" + payload + "\n")


def logos(folder):
    cache = folder / "pocket-dashboard-logos"
    if not cache.is_dir():
        return {}
    result = {}
    for path in cache.glob("*.png"):
        try:
            if path.is_file() and path.stat().st_size <= 65536:
                result[path.stem] = path.as_uri()
            if len(result) >= 64:
                break
        except OSError:
            continue
    return result
