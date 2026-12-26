#!/usr/bin/env python3
"""Print one flight's details as a line of JSON: flight.py <number> [YYYY-MM-DD]

Reads the public flightaware.com page. The last good answer is cached, so it is
still there when the connection is not.
"""
import json
import os
import re
import sys
import time
import urllib.request
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

MAX_BYTES = 5_000_000
FRESH_SECONDS = 60
PAGE = "https://www.flightaware.com/live/flight/"
MARKER = "trackpollBootstrap = "

# FlightAware files flights under the airline's three-letter ICAO code, while
# tickets carry the two-letter IATA one. An airline missing here still works
# when the flight is given with its ICAO code.
AIRLINES = {
    "AA": "AAL", "AC": "ACA", "AF": "AFR", "AI": "AIC", "AM": "AMX", "AS": "ASA",
    "AV": "AVA", "AY": "FIN", "AZ": "ITY", "B6": "JBU", "BA": "BAW", "BR": "EVA",
    "CA": "CCA", "CI": "CAL", "CM": "CMP", "CX": "CPA", "CZ": "CSN", "DL": "DAL",
    "EI": "EIN", "EK": "UAE", "ET": "ETH", "EY": "ETD", "F9": "FFT", "G4": "AAY",
    "HA": "HAL", "IB": "IBE", "JL": "JAL", "KE": "KAL", "KL": "KLM", "LA": "LAN",
    "LH": "DLH", "LX": "SWR", "MU": "CES", "NH": "ANA", "NK": "NKS", "NZ": "ANZ",
    "OS": "AUA", "OZ": "AAR", "QF": "QFA", "QR": "QTR", "SK": "SAS", "SQ": "SIA",
    "SY": "SCX", "TK": "THY", "TP": "TAP", "U2": "EZY", "UA": "UAL", "VS": "VIR",
    "WN": "SWA", "WS": "WJA", "Y4": "VOI",
}


def text(value, limit=60):
    return value[:limit] if isinstance(value, str) and value else None


def epoch(value):
    ok = isinstance(value, (int, float)) and not isinstance(value, bool)
    return int(value) if ok and 0 < value < 4102444800 else None


def miles(value):
    """FlightAware counts in nautical miles."""
    ok = isinstance(value, (int, float)) and not isinstance(value, bool)
    return round(value * 1.150779) if ok and 0 <= value < 20000 else None


def zone(airport):
    try:
        return ZoneInfo(str(airport.get("TZ") or "").lstrip(":"))
    except Exception:
        return ZoneInfo("UTC")


def best(times):
    times = times or {}
    return next((t for t in (epoch(times.get(k)) for k in ("actual", "estimated", "scheduled")) if t), None)


def local(stamp, tz):
    """Wall-clock parts at the airport, so the widget needs no time zones."""
    if not stamp:
        return None
    d = datetime.fromtimestamp(stamp, tz)
    return [d.year, d.month, d.day, d.hour, d.minute]


def end(airport, times):
    airport, times = airport or {}, times or {}
    tz = zone(airport)
    return {
        "code": text(airport.get("iata") or airport.get("icao"), 8),
        "place": text(airport.get("friendlyLocation")),
        "terminal": text(airport.get("terminal"), 12),
        "gate": text(airport.get("gate"), 12),
        "time": local(best(times), tz),
        "scheduled": local(epoch(times.get("scheduled")), tz),
    }


def status(f):
    def actual(key):
        return epoch((f.get(key) or {}).get("actual"))

    if f.get("cancelled"):
        return "cancelled"
    if f.get("diverted"):
        return "diverted"
    for key, name in (("gateArrivalTimes", "arrived"), ("landingTimes", "landed"),
                      ("takeoffTimes", "airborne"), ("gateDepartureTimes", "taxiing")):
        if actual(key):
            return name
    return "scheduled"


def pick(page_data, date):
    """The page's current flight, or the one leaving on `date` (origin's date)."""
    flights = list((page_data.get("flights") or {}).values())
    current = flights[0] if flights and isinstance(flights[0], dict) else {}
    if not date:
        return current if current.get("origin") else None
    for f in [current] + ((current.get("activityLog") or {}).get("flights") or []):
        times = f.get("gateDepartureTimes") or {}
        stamp = epoch(times.get("scheduled")) or best(times)
        parts = local(stamp, zone(f.get("origin") or {}))
        if parts and "%04d-%02d-%02d" % tuple(parts[:3]) == date:
            return f
    return None


def parse(html, date):
    start = html.find(MARKER)
    if start < 0:
        raise ValueError("no flight data in page")
    data, _ = json.JSONDecoder().raw_decode(html[start + len(MARKER):])
    f = pick(data, date)
    if not f:
        return {"error": "notFound"}
    distance = f.get("distance") or {}
    return {
        "aircraft": text((f.get("aircraft") or {}).get("friendlyType")),
        "status": status(f),
        "departure": end(f.get("origin"), f.get("gateDepartureTimes")),
        "arrival": end(f.get("destination"), f.get("gateArrivalTimes")),
        "takeoff": best(f.get("takeoffTimes")),
        "landing": best(f.get("landingTimes")),
        "flown": miles(distance.get("elapsed")),
        "toGo": miles(distance.get("remaining")),
        "fetched": int(time.time()),
    }


def main(argv):
    number = re.sub(r"\s", "", argv[1]).upper() if len(argv) > 1 else ""
    date = argv[2] if len(argv) > 2 else ""
    if not re.fullmatch(r"([A-Z]{3}|[A-Z][A-Z0-9]|[0-9][A-Z])[0-9]{1,4}[A-Z]?", number):
        return {"error": "notFound"}
    if number[:2] in AIRLINES and number[2].isdigit():
        number = AIRLINES[number[:2]] + number[2:]
    if date and not re.fullmatch(r"\d{4}-\d{2}-\d{2}", date):
        return {"error": "notFound"}
    return {**look_up(number, date), "url": PAGE + number}


def look_up(number, date):
    base = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    cache = base / "omarchy-flight" / f"{number}-{date or 'current'}.json"
    try:
        cached = json.loads(cache.read_text())
        age = time.time() - cached["fetched"]
    except Exception:
        cached, age = None, None
    if cached and 0 <= age < FRESH_SECONDS:
        return cached

    try:
        request = urllib.request.Request(
            PAGE + number,
            headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) omarchy-flight/1.0"})
        with urllib.request.urlopen(request, timeout=20) as response:
            body = response.read(MAX_BYTES + 1)
        if len(body) > MAX_BYTES:
            raise ValueError("page too large")
        result = parse(body.decode("utf-8", "replace"), date)
    except Exception as error:
        print(f"flight: {error}", file=sys.stderr)
        return {**cached, "stale": True} if cached else {"error": "failed"}

    if "error" not in result:
        cache.parent.mkdir(parents=True, exist_ok=True)
        part = cache.with_suffix(f".{os.getpid()}")
        part.write_text(json.dumps(result))
        part.replace(cache)
    return result


if __name__ == "__main__":
    print(json.dumps(main(sys.argv)))
