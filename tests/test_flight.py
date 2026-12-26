"""Run with: python3 tests/test_flight.py"""
import json
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).parent.parent))
import flight  # noqa: E402

DAY = 86400
START = 1798314660  # 2026-12-26 13:51 in Puerto Vallarta


def leg(start, **extra):
    return {
        "origin": {"iata": "PVR", "TZ": ":America/Mexico_City", "gate": "7", "terminal": None},
        "destination": {"iata": "ORD", "TZ": ":America/Chicago", "gate": "M32", "terminal": "5"},
        "gateDepartureTimes": {"scheduled": start, "estimated": start + 600, "actual": None},
        "gateArrivalTimes": {"scheduled": start + 16320}, **extra}


def page(current, *log):
    current = {**current, "activityLog": {"flights": list(log)}}
    return "<script>var " + flight.MARKER + json.dumps({"flights": {"x": current}}) + ";</script>"


class FlightTest(unittest.TestCase):
    def test_current(self):
        got = flight.parse(page(leg(START)), "")
        self.assertEqual(got["departure"]["time"], [2026, 12, 26, 14, 1])
        self.assertEqual(got["departure"]["scheduled"], [2026, 12, 26, 13, 51])
        self.assertIsNone(got["departure"]["terminal"])
        self.assertEqual((got["arrival"]["terminal"], got["arrival"]["gate"]), ("5", "M32"))

    def test_date_picks_that_day(self):
        got = flight.parse(page(leg(START + DAY), leg(START)), "2026-12-26")
        self.assertEqual(got["departure"]["time"][:3], [2026, 12, 26])
        self.assertEqual(flight.parse(page(leg(START)), "2020-01-01"), {"error": "notFound"})

    def test_status(self):
        self.assertEqual(flight.status(leg(START)), "scheduled")
        self.assertEqual(flight.status(leg(START, takeoffTimes={"actual": START})), "airborne")
        self.assertEqual(flight.status(leg(START, cancelled=True)), "cancelled")

    def test_distance_is_in_statute_miles(self):
        got = flight.parse(page(leg(START, distance={"elapsed": 1000, "remaining": 383, "actual": None})), "")
        self.assertEqual((got["flown"], got["toGo"]), (1151, 441))
        got = flight.parse(page(leg(START)), "")
        self.assertEqual((got["flown"], got["toGo"]), (None, None))
        for value in ("12", True, -1, 10 ** 9):
            self.assertIsNone(flight.miles(value))

    def test_link_uses_the_airline_code_even_when_offline(self):
        with mock.patch.object(flight, "look_up", return_value={"error": "failed"}) as look_up:
            got = flight.main(["", "aa 2503", "2026-12-26"])
        look_up.assert_called_once_with("AAL2503", "2026-12-26")
        self.assertEqual(got, {"error": "failed", "url": "https://www.flightaware.com/live/flight/AAL2503"})

    def test_bad_input(self):
        self.assertIsNone(flight.text({"a": 1}))
        self.assertEqual(len(flight.text("<b>" * 100)), 60)
        self.assertIsNone(flight.epoch("soon"))
        self.assertIsNone(flight.epoch(10 ** 15))
        for number in ("", "../../etc", "AA2503/x", "AA"):
            self.assertEqual(flight.main(["", number]), {"error": "notFound"})
        with self.assertRaises(ValueError):
            flight.parse("<html></html>", "")


class PlainTextTest(unittest.TestCase):
    def test_every_text_is_plain(self):
        for name in ("ui/FlightCard.qml", "ui/FlightEnd.qml"):
            qml = (Path(flight.__file__).parent / name).read_text()
            self.assertEqual(qml.count(": Text {"), qml.count("textFormat: Text.PlainText"), name)


if __name__ == "__main__":
    unittest.main()
