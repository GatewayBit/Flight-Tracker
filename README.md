# Flight

A plane icon for the [Omarchy](https://omarchy.org) bar. Click it to follow a flight.

<img src="docs/screenshot.png" width="410" alt="The flight card for DL1 from JFK to LHR, showing its progress, times, terminals and gates">

The card shows:

- Departure and arrival times, terminals and gates, in each airport's local time
- A progress line, with the time, percentage and miles left while in the air
- The flight's status and aircraft type
- A button that opens the flight on FlightAware

## Install

Put this folder at `~/.config/omarchy/plugins/gatewaybit.flight`, then add it to the bar:

```bash
omarchy bar put gatewaybit.flight --before omarchy.clock
```

It needs Python 3 and has no other dependencies.

## Use

Click the plane, type a flight number such as `AA2503`, and press Enter. **Change flight** switches to another one, and **Stop tracking** clears it.

Two-letter codes work for most major airlines. For any other airline, use its three-letter code, such as `AAL2503`.

Airlines reuse a flight number every day, and the card follows whichever one FlightAware lists as current. To keep it on one day's flight, set the date it departs, in the departure airport's local time:

```bash
omarchy bar set gatewaybit.flight date 2026-12-26
```

FlightAware only lists flights a couple of days ahead, so a later date shows "No flight found" until the flight gets closer. Set the date to `""` to follow the current flight again. Changing the flight number also clears it.

## Where the data comes from

`flight.py` reads the flight's public page on flightaware.com. No account or key is needed, but it can break if the page changes, and FlightAware's terms may restrict automated access.

It checks when the shell starts, when the card opens, and every two minutes while the card stays open. The last result is kept in `~/.cache/omarchy-flight`, so the card still works offline.

## Development

| Path | What it does |
|---|---|
| `flight.py` | Fetches, checks and caches the flight's details |
| `ui/BarWidget.qml` | The bar icon, settings and refresh timing |
| `ui/FlightCard.qml` | The card |
| `ui/FlightEnd.qml` | The departure and arrival columns |
| `i18n/en.json` | The text shown in the widget |

```bash
python3 tests/test_flight.py
omarchy plugin validate .
```

The running shell can keep showing old QML after an edit. Run `omarchy restart shell` to load the changes.
