# Challenge pack format

Challenge content lives in bundled JSON. Adding, renaming, or rebalancing a
box does **not** require a Dart change. The app validates every file at startup
and shows owner-facing issues for anything it has to skip.

## Where files live

```
assets/challenges/
  level_1/level_1.json
  level_2/level_2.json
  ...
  level_6/level_6.json
```

- The game has exactly six levels.
- Each `level_N` folder must contain **exactly one** `*.json` file. The file
  name does not matter, but `level_N.json` is the convention.
- The `level` field inside the file must match the folder number.
- A missing folder is allowed while content is being authored: the level is
  shown as “Awaiting content”.
- Declare new JSON files under the matching directory in `pubspec.yaml`; the
  directories are already listed.

## Level object

```json
{
  "schemaVersion": 1,
  "level": 1,
  "title": "Color Code",
  "subtitle": "Wake the three mystery tiles by mastering CSS colors.",
  "passingScore": 70,
  "cornerRadius": 20,
  "boxes": []
}
```

| Field | Required | Rules |
|---|---|---|
| `schemaVersion` | yes | Must be `1` for this build. |
| `level` | yes | Integer `1`–`6`, matching the folder. |
| `title` | yes | 1–80 characters. |
| `subtitle` | no | Short description shown on the level card. |
| `passingScore` | no | `0`–`100`; defaults to `70`. Can be overridden per box. |
| `cornerRadius` | no | Corner rounding in pixels, `0`–`64`; defaults to `20`. Also accepted as `borderRadius`. Used by the level screen, its tile field and its tiles. |
| `boxes` | yes | 1–8 boxes. Order is the order shown in the level. |

## Box object

```json
{
  "id": "mbox1",
  "title": "Font Color",
  "teaser": "The words are disappearing. Give them a coral glow.",
  "brief": "Style the main paragraph with coral red (#E63946).",
  "instructions": [
    "Find the #mystery-copy rule.",
    "Change its color to #E63946."
  ],
  "starterHtml": "<p id=\"mystery-copy\">Hello</p>",
  "starterCss": "#mystery-copy { color: #2B2D42; }",
  "passingScore": 70,
  "checks": []
}
```

| Field | Required | Rules |
|---|---|---|
| `id` | yes | 1–32 chars: lowercase letters, digits, `-`, `_`. Unique inside the level. Stable across edits once students have progress. |
| `title` | yes | 1–80 characters. |
| `teaser` | yes | 1–160 characters, shown after the block is revealed. |
| `brief` | yes | 1–400 characters, the mission statement. |
| `instructions` | no | Array of steps. A step is a non-empty string, or an object with `text` and an optional `role`. |
| `starterHtml` | yes | HTML fragment inserted into the preview body. Do not include `<html>`, `<head>`, or `<script>`. |
| `starterCss` | no | CSS inserted into the preview's stylesheet. |
| `passingScore` | no | `0`–`100`; falls back to the level value. |
| `checks` | yes | Non-empty array; points must total exactly `100`. |

### Instructions and subtitles

A "How to solve" section can group its steps under a subtitle. Subtitles are
kept exactly as written, shown as a heading, and are never numbered as steps.

```json
"instructions": [
  "Use Internal CSS.",
  { "role": "sub-title", "text": "Both headings, one color" },
  "Target #main-title.",
  "Make the text yellow.",
  "Do the same for #sub-title."
]
```

A subtitle is recognised by its role, not by one literal word. Any of these
work:

- an object with `role` (or `type`) set to `subtitle`, `sub-title`, `subheader`,
  `sub-header`, `subheading` or `sub-heading`;
- an object with a `subtitle` field instead of `text`;
- a string written as a heading marker: `#sub-title Both headings`,
  `#subheader Colors`, `## Spacing`.

Everything else is a numbered step. Keep CSS ids such as `#sub-title` inside a
sentence (for example `Do the same for #sub-title.`), not at the start of the
line, so they are not read as headings.

The six starter files and future editor drafts are per student; they never
modify the bundled JSON.

## Check object

```json
{
  "id": "font-color-main",
  "label": "Main paragraph is coral red",
  "selector": "#mystery-copy",
  "property": "color",
  "expected": "rgb(230, 57, 70)",
  "points": 70
}
```

| Field | Required | Rules |
|---|---|---|
| `id` | yes | 1–40 characters, unique inside the box. |
| `label` | yes | Student-facing description, 1–120 characters. |
| `selector` | yes | CSS selector resolved in the sandboxed preview. |
| `property` | yes | One of the supported CSS properties below. |
| `expected` | yes | Expected **computed** value, 1–120 characters. |
| `points` | yes | `1`–`100`; all checks in a box must total `100`. |

The evaluator reads `getComputedStyle(element)` and compares normalized values.
Browsers normalize colors to `rgb(r, g, b)` (or `rgba(...)` when translucent),
so write expectations in that form:

| Author intent | Expected value |
|---|---|
| `#E63946` | `rgb(230, 57, 70)` |
| `#1D3557` | `rgb(29, 53, 87)` |
| `#FFB703` | `rgb(255, 183, 3)` |
| `red` | `rgb(255, 0, 0)` |

Lengths such as `padding: 16px` compute to `16px`. Percentages and keywords
usually survive as written. Normalization ignores extra whitespace around
commas and collapses spaces.

### Supported CSS properties

```
color                 background-color      font-size
font-weight           font-style            font-family
text-align            text-transform        text-decoration
letter-spacing        line-height           margin / margin-*
padding / padding-*   border / border-*     border-radius
display               width                 height
opacity               box-shadow
```

A property not in this list fails validation. Add it to
`ChallengeContentLoader.allowedProperties` in the same commit as evaluator
support so content can never pass validation without being checkable.

## Validation rules

A file is skipped (with a message in the dashboard and startup warning) when:

- it is not valid JSON, or `schemaVersion` is not `1`;
- `level` is outside `1`–`6` or does not match the folder;
- a folder contains zero or more than one JSON file;
- a box or check id is duplicated;
- a required string is missing, empty, or too long;
- a check uses an unsupported CSS property;
- a box's checks do not total exactly `100`;
- there are more than eight boxes.

Healthy levels still load. The issue card names the file and field so the owner
can fix the JSON without rebuilding logic.

## Level 1 — Color Code (installed)

| Box | Topic | Checks | Points |
|---|---|---|---|
| `mbox1` | Font color | `#mystery-copy`, `#note-copy` | 70 / 30 |
| `mbox2` | Background color | `#stage`, `body` | 70 / 30 |
| `mbox3` | Heading color | `#main-title`, `#sub-title` | 60 / 40 |

All three boxes pass at 70 points. Solving **3** tiles in a level unlocks the
next level; each bundled level currently has six tiles, so three of the six are
enough. Completed levels stay open, and revisiting a solved tile never pays XP
again.

## Adding boxes without touching Dart

1. Append a box object to the level's `boxes` array.
2. Give it a unique, stable `id`.
3. Make its checks total 100.
4. Run `./tool/check.sh` and the content test
   (`test/unit/challenge_content_test.dart`) catches structural mistakes before
   a device build.
