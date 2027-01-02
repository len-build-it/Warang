# FEAT-005: Directions to a place

Created: 2026-11-29T18:20:00+08:00
Updated: 2026-11-29T18:20:00+08:00
Revision: 1
Status: Approved - Len, project-thread decision card "Approve as written", 2026-11-29 18:07 (Asia/Manila)

## Purpose and success

Len asked for "a simple pathing feature" on 2026-11-29.
After finding a place with map search (FEAT-004 F1), the user wants to see how to get there from where they stand.
Success: from the place marker, one tap draws a road route from the user's current location to the place, with the distance and a rough travel time, for walking or driving.
When the phone is offline or no road route exists, the user still sees a clearly labelled straight line with the straight-line distance, never an error screen.

## Relationship to existing documents

This feature narrows the network rule in `docs/IMPLEMENTATION_PLAN.md` section 2 and its Part II amendment, which allow only the OSM tile fetch and say "no place lookup is ever sent over the network".
Len chose online routing over a bundled road map to keep the app small.
Actual chat reference: 2026-11-29 18:02 (Asia/Manila), project thread: "road directions on the phone to save space can we only implement this as an online feature?"
On approval of this revision, the narrowing is exactly this and nothing wider:

1. A route request may be sent to the routing service named in D-1, only when the user taps Directions or changes the travel mode.
2. The request carries the start coordinate, the end coordinate, and the travel mode, plus the User-Agent header the service requires.
   It carries no moment, photo, trip, place name, account, or device identifier.
3. Every other part of section 2 stands: no geocoding, no place search over the network, no analytics, no sync, and the app stays fully usable with the radio off.

Place search, the place book, and the FEAT-004 ranking are unchanged.
The FEAT-004 F1 marker gains one control; its other behaviour is unchanged.

## Scope and non-goals

In scope:

- A Directions control on the FEAT-004 place marker.
- One road route from the current location to the marked place, for Walk or Drive.
- The route line on the map, a summary card with distance, time, and mode, and the camera fitted to the route.
- A straight-line fallback when offline, when the service fails, or when no road route exists.
- Source attribution and a plain disclosure of what is sent.

Non-goals:

- Turn-by-turn instructions, voice guidance, rerouting, or live tracking while moving.
  The location is read once per request, as capture already does.
- Directions to moments or between two arbitrary points.
- Public transport, jeepney, ferry, or bike routing.
- Storing routes in the database, or caching them across launches.
- A bundled or downloadable offline road map.
- Drawing the path the user travelled on a trip.
- Any change to place search, its ranking, or the search field.

## User flows

### F1. Get directions to a marked place

1. The user finds a place with map search, so the FEAT-004 stamp marker shows above it.
2. The marker shows a Directions control next to the close control.
3. The user taps Directions.
4. The app reads the current location once.
   While it works, a summary card rises from the bottom with "Finding a route" and a calm spinner.
5. The route line draws from the user's position to the place, and the camera fits the whole route with the FEAT-003 map spring (a jump under reduced motion).
6. The summary card shows the mode toggle (Walk, Drive), the distance, the rough time, and a source line: "Route © OpenStreetMap (OSRM)".
7. Switching mode requests that mode's route and replaces the line.
8. Closing the card, closing the place marker, or tapping the map elsewhere removes the line and the card.

### States

- **Location off or denied:** no request is sent.
  The card says "Turn on location to get directions" with a button that opens the app's location settings, as capture does today.
- **Location fix times out:** the card says "Could not find where you are" with Try again.
- **Offline or service error or timeout:** the app draws a dashed straight line instead.
  The card says "Straight line, not a road route" with the straight-line distance, no time, and Try again.
- **No road route found** (for example, across water): dashed straight line and "No road route found. Straight line shown."
- **Very short trip** (under 50 m straight line): no request; the card says "You are already here".
- **Rate limited** (HTTP 429): treated as a service error; the line falls back and Try again stays available.

## Requirements and acceptance criteria

| ID | Required behavior | Observable pass/fail criterion |
| --- | --- | --- |
| REQ-001 | The place marker offers Directions. | With a marked place, a control with tooltip "Directions" is visible and has at least a 48 dp touch target. |
| REQ-002 | A route request happens only on a user action. | A test with a fake route source counts zero requests after marking a place, panning, and zooming; one request after tapping Directions; one more after switching mode. |
| REQ-003 | The request carries only two coordinates and the mode. | A test captures the outgoing URL and headers: the path holds exactly two `lon,lat` pairs and the mode profile; the query holds only the fixed route options in D-1; headers hold only the User-Agent and standard HTTP headers. |
| REQ-004 | A road route draws as a solid line and the camera fits it. | With a fake route of known geometry, the map shows a polyline with those points and the camera bounds contain every point. |
| REQ-005 | The summary shows distance, time, mode, and source. | For a 2,430 m, 1,860 s route the card shows "2.4 km" and "31 min" and "Route © OpenStreetMap (OSRM)". |
| REQ-006 | Walk and Drive both work. | Each mode sends its own profile path from D-1 and shows the returned route. |
| REQ-007 | Offline or failure falls back to a labelled straight line. | With the fake source throwing a socket error, a 429, a 5xx, or timing out after 10 s, the map shows a dashed two-point line and the card shows "Straight line, not a road route" with the haversine distance and Try again. |
| REQ-008 | No road route falls back with its own message. | With the service answering `NoRoute`, the card shows "No road route found. Straight line shown." |
| REQ-009 | Denied location sends nothing. | With the location reader returning null, zero requests are sent and the card shows "Turn on location to get directions". |
| REQ-010 | Closing removes the route. | After closing the card, the marker, or tapping the map, no route polyline remains and no request is in flight. |
| REQ-011 | Only one request is in flight. | Tapping Directions twice quickly, or switching mode during a request, cancels or ignores the older result so only the newest route draws. |
| REQ-012 | Attribution and disclosure. | The card's source line is always visible with a route, and the About screen's privacy text names the routing service and what it receives. |
| REQ-013 | Light and dark themes, large text. | Screenshots at text scale 1.0 and 2.0 in both themes show no clipped or overlapping text in the card or marker. |

## Data and interfaces

New names: `RouteSource`, `OsrmRouteSource`, `RouteResult`, `RouteFailure`, `straightLine`
External names: OSRM `NoRoute` code, `url_launcher` package, `routing.openstreetmap.de`, `HttpClient`, `Distance`

### D-1. Routing service

Service: FOSSGIS OSRM at `routing.openstreetmap.de`, the routing server used by openstreetmap.org.
Request shape (to be verified in plan Phase 1):

`GET https://routing.openstreetmap.de/routed-{foot|car}/route/v1/driving/{fromLon},{fromLat};{toLon},{toLat}?overview=full&geometries=polyline6&alternatives=false&steps=false`

The `routed-foot` or `routed-car` path segment selects the profile.
Response fields used: `code`, `routes[0].distance` (metres), `routes[0].duration` (seconds), `routes[0].geometry` (polyline, precision 6).
The service's published usage rules: show attribution, send a valid User-Agent, at most one request per second, no heavy use.
It needs no API key and logs requests on its server.
User-Agent: `Warang/<app version> (ph.warang.app)`, the same identity the tile layer uses.

### D-2. Code interfaces

- `RouteSource`: one method that takes start, end, and mode, and returns a `RouteResult` or throws a typed `RouteFailure` (offline, timeout, rate limited, service error, no route).
  The map and card depend only on this interface, so the service can be swapped without UI changes.
- `OsrmRouteSource`: the D-1 implementation using `dart:io` `HttpClient`, with a 10 s timeout, like the tile provider.
- A small polyline6 decoder in plain Dart (no new dependency).
- `straightLine(start, end)`: the fallback, using `latlong2` `Distance`.
- Routes live only in widget state for the open marker.
  Nothing is written to Drift, the tile cache, or any file.

### D-3. Map layers

The route draws in a polyline layer above the tiles and below every marker, so pins and the place marker stay on top.
Road route: solid, 6 dp, in the amber keepsake tone with an ink outline for contrast on both map filters.
The summary card is a paper ticket (Len, 2027-01-01): the place, the modes, and the source on the left, and the time and distance on the stub.
It is at most 480 wide.
Above 140% text the ticket has no stub, and the time and distance are a line under the name.
While the card is open, the marker's label is hidden, because the card carries the name, and a pin in the category's colour marks the place.
Closing the card brings the label back.
Straight-line fallback: the same colour, dashed.
The current-location dot stays as it is.

## Quality constraints

- No new package dependency.
- No request without a user tap (REQ-002), and never more than one in flight (REQ-011).
- HTTPS only; the existing network security config stays as it is.
- The map never blocks or shows an error tile because of routing; every failure path ends in the fallback.
- Text and touch targets follow FEAT-003 (48 dp minimum, WCAG AA text contrast on the card).

## Decisions and assumptions

### Confirmed by Len

- L-1: Road directions are fetched online rather than computed on the phone, to save app size (2026-11-29 18:02 chat).

### Proposed decisions

- D-4: **Service = FOSSGIS OSRM.** It is OSM-based, has walk and car profiles, needs no key, and states no daily quota.
  Alternatives checked on 2026-11-29: openrouteservice moved to `api.heigit.org` in 2026 and needs a key, and its staff advise against shipping a shared key in an app; GraphHopper's free plan is 500 credits a day and non-commercial only.
  Because the service can withdraw access, everything goes through `RouteSource` (D-2) and the straight-line fallback always works.
- D-5: **No stored consent switch.** Tapping Directions is the consent, the card always names the service, and About explains what is sent.
  This avoids a schema change for a preference.
- D-6: **Two modes only, Walk and Drive.** Drive also stands in for tricycle and motorbike trips; the time is labelled as rough.
- D-7: **No "Open in Google Maps" handoff in this revision.** It would need the `url_launcher` package, which AGENTS.md says needs Len's approval as a new dependency.

### Observed facts

- The FEAT-004 marker is drawn by `_placeMarker` in `lib/features/map/warang_map.dart` and held as `_markedPlace` in `lib/features/travel_mode/travel_mode_screen.dart`.
- A one-shot location read already exists as `locationReaderProvider` in `lib/app/device_providers.dart`.
- The tile layer uses `dart:io` `HttpClient` with timeouts and the `ph.warang.app` package name.

### Assumptions

- The FOSSGIS service has road data for the Philippines that is good enough in Aklan and Metro Manila; Phase 1 checks this with real routes.
- Drive times from OSRM ignore traffic and will read short in cities; "about" in the label covers that.

## Open questions and readiness

- Q-1: Add an "Open in Google Maps" button for turn-by-turn? Recommended: not now (D-7); add later as its own small change if wanted.

Approval of this revision: not yet recorded.
