# The visual library

Illustrated subjects and scene layouts that a strong model builds offline, with no time limit, so the fast tutor model only has to search, pick, place and fill in data within the 30 second budget.

- `entries/<id>.json`: one entry per file. The app reads these through `LibraryEntry.fromJson` (`packages/visual_kit/lib/src/library/entry.dart`).
- `renders/<id>-day.png`, `renders/<id>-night.png`: the entry's example scene, small. Not in git: they are derived from the entries, so `flutter test eval/library_render_test.dart` makes them on demand, and the checker writes them when an entry joins. In the product the backend renders and stores them next to the entries (object storage), keyed by id and version.
- `candidates/`: entries the builder made that have not passed the checks yet (not committed).
- `plan.json`: what the builder was asked to make.

The tutor finds entries with the `search_library` tool (`lib/src/search.dart`, served by `bin/library_mcp.dart` in the eval).

## Entry

```json
{
  "id": "hot-air-balloon",
  "version": 1,
  "kind": "subject",
  "title": "Hot air balloon",
  "description": "One or two sentences: what it shows and which lessons it serves.",
  "tags": ["balloon", "buoyancy", "density", "flight"],
  "kinds": ["mechanisms and motion"],
  "origin": {"by": "builder", "model": "...", "seed": "kind: mechanisms and motion"},
  "history": [{"version": 1, "change": "first version"}],
  "usage": "Subject('b', 'hot-air-balloon', size: 3, spots: [Spot('burner', label: 'Burner')])",
  "example": "a complete visual (Dart) that shows the entry in a scene",
  "art": { ... },
  "slots": [ ... ],
  "renders": {"day": "renders/hot-air-balloon-day.png", "night": "renders/hot-air-balloon-night.png"},
  "checks": {"look": 75, "scores": {}, "note": "", "layout": "pass", "date": "2026-12-13"}
}
```

- `id`: lower case words joined by `-`; unique; never reused for something else.
- `version`: goes up by one whenever the entry changes; `history` says what changed.
- `kind`: `subject` (one drawn thing, with `art`) or `layout` (an arrangement, with `slots`).
- `tags`, `title`, `description`: what search matches. Name the thing, its field and the lessons it serves.
- `kinds`: the kinds of topic it covers (see Coverage).
- `usage`: the few lines a tutor copies. Short.
- `example`: a complete visual in the tutor's language (`package:visual/visual.dart`) that uses the entry well. It must pass the self check and the layout check; its last step is rendered for `renders`.
- `renders`, `checks`: written by the checker (`eval/library_check_test.dart`), not by hand.

### Subject art

A drawing in its own box, painted back to front from SVG paths.

```json
"art": {
  "box": [200, 260],
  "ground": false,
  "palette": {"cloth": ["#FF8A6B", "#E8665A"], "rope": "#6B4E3A"},
  "parts": {"burner": {"label": "Burner", "at": [100, 214]}},
  "anchors": {"top": [100, 10]},
  "params": {"heat": {"min": 0, "max": 1, "value": 0.5, "about": "flame size"}},
  "shapes": [
    {"d": "M100 10 C160 10 ... Z", "fill": {"radial": [70, 60, 170], "stops": ["cloth", "clothDark"]}, "part": "envelope"},
    {"d": "M78 205 L84 226", "stroke": "rope", "width": 2.2},
    {"d": "...", "fill": "flame/0.55", "blur": 12, "change": {"param": "heat", "opacity": [0, 1], "scale": [0.4, 1.2], "origin": [100, 214]}},
    {"d": "...", "fill": "flame", "motion": {"kind": "flicker", "amount": 0.25, "period": 0.6}}
  ]
}
```

- `box`: width and height of the drawing's own coordinates. Shapes use these units; the kit scales the drawing to the size asked for.
- `ground`: true when it stands on the ground; it gets a contact shadow.
- `palette`: named colours, each `"#rrggbb"` or `["#day", "#night"]`. The night colour sits on a deep indigo sky, the day colour on a pale sky.
- Colours in shapes: a palette name, `#rrggbb`, or a stage colour: `@tone` (the tone the tutor gives the subject), `@ink`, `@paper`, `@glow`. Add `/0.5` for alpha.
- `fill`, `stroke`: a colour, `{"linear": [x1, y1, x2, y2], "stops": [...]}` or `{"radial": [cx, cy, r], "stops": [...]}`. Stops are colours, or `[colour, t]` pairs.
- `width`: stroke width in box units. `opacity`: 0 to 1. `blur`: a soft glow or shadow, in box units.
- `part`: the shape belongs to that part; pointing the part out with a `Spot` lights all its shapes.
- `parts`: what can be pointed out; `at` is where its label line ends.
- `anchors`: named points where links attach (`Link('h.aorta', 'body')`). Parts are anchors too.
- `params`: numbers the tutor sets with `Param(name, value)`; a shape's `change` maps the param's range onto `rotate` (degrees), `translate` ([[x, y], [x, y]]), `scale` and `opacity`, each `[at min, at max]`, around `origin`.
- `motion`: a gentle loop: `pulse` (scale by `amount`), `sway` (rotate by `amount` degrees), `spin`, `bob` (move `amount` up and down), `flicker` (opacity); `period` in seconds; around `origin`.
- At most 600 shapes.

### Layout

An arrangement of slots for a kind of scene (a cycle around a centre, a journey across a map, a cutaway with call outs). The tutor copies its `usage` code and puts its own things in the slots.

```json
"slots": [
  {"name": "hero", "about": "the main subject", "at": [0, 0], "size": 3},
  {"name": "in", "about": "what goes in", "at": [-3, 0], "size": 1.2}
]
```

`at` is in diagram units and `size` is the size to give the thing in that slot; the `usage` code uses the same numbers.

## Curating

Entries are files, so a curator can work on them with plain edits:

- **Add**: a new file with version 1.
- **Expand**: more parts, params or tags; bump `version`, add to `history`.
- **Merge**: keep one id, fold the other's tags and parts into it, and leave the other as `{"id": ..., "version": n + 1, "merged_into": "kept-id"}` until no stored visual uses it.
- **Prune**: drop entries nobody picks or that score low; same `merged_into` or a removal.

Every change goes through the checker before it joins.

## Coverage

The kinds of topic the library aims at: cycles and processes, anatomy and structure, mechanisms and motion, networks and flows, charts and distributions, timelines and journeys, maps, molecules, algorithms, language structure, sound.
