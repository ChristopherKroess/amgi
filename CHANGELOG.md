# Changelog

Notable changes per release. For everything else, see the
[commit log](https://github.com/antigluten/amgi/commits/main).

Versions are `0.MINOR.PATCH` until 1.0: a minor release carries features, a
patch release carries fixes only.

## Unreleased

### Engine

- Chore: the Anki engine moves from 26.05 to 26.11. Collections and sync are
  unchanged (schema 18, sync protocol 11). The engine's media service gained
  methods that shifted Media Check, trash, empty-trash and restore to new
  indices; the dispatch table follows them.
- Fix: Find & Replace no longer escapes `$` itself — the engine now does, and
  doing both would have saved "$$5" for a replacement of "$5".

AnkiMobile parity: the study tools that were missing, each backed by the
engine's own RPC and probed against a live collection.

### Studying

- Feat: Card Info — scheduling summary (FSRS difficulty, stability and
  retrievability, or SM-2 ease) and the full review history, from the reviewer
  and from Browse.
- Feat: a whiteboard over the card for working out answers by finger or Pencil,
  with pen, eraser, undo and clear; cleared on every new card.
- Feat: the full Custom Study dialog — raise today's new or review limit, review
  forgotten cards, review ahead, preview new cards, or study by card state and
  tag. The two "Increase … Limit" menu items fold into it.

### Reviewer controls

- Feat (#35, #94): swipes and game-controller buttons can show the answer,
  grade, undo or replay audio, with separate choices for the question and the
  answer (Settings › Review › Gestures & Controllers). Swipes start unbound, so
  nothing changes until you opt in; a controller gets a ready layout — A shows
  the answer then grades Good, B/X/Y are Again/Hard/Easy, the D-pad runs
  Again→Easy, the shoulders undo and replay. Swipes never take links, buttons,
  selected text or scrolling from the card, and a grade only lands on a shown
  answer, so a fast double press can't rate the next card.

### Feel

- Polish: revealing an answer gives a light tick, distinct from a grade's
  firmer impact; creating or renaming a deck confirms with a success haptic,
  deleting one with a firm tap, and a failed delete with an error buzz.
- Polish: the last card hands over to the session recap with the same
  settle-in reveal an answer uses, instead of a hard cut (a cross-fade under
  Reduce Motion).

### Performance

- Perf: WebKit's helper processes are started in the background shortly
  after launch, so the first card of the first review doesn't pay for them.
- Perf: a card goes up without waiting for the engine's answer-button
  labels; they are computed alongside and swapped in before the reveal.

### Reviewer

- Fix: cloze and Image Occlusion cards past the first lost their template
  name in the reviewer's chip row, edited the wrong template from the card
  menu, and kept a per-template renderer choice for one cloze only. All cards
  of a cloze note now resolve to its one template.

### Sync

- Feat (#37): sync to a self-hosted server over plain `http://` outside your
  local network, after a warning that says what travels unencrypted. LAN,
  loopback and VPN addresses keep working without one. A server's redirect may
  stay on the same unencrypted host, but can never move sync to another one or
  downgrade an https server. Settings flags an unencrypted public server.
- Note (#24): the rating popup after each answer was removed in 0.2.0, so there
  is no setting to add.

### Decks

- Feat: create a filtered deck from the Library, edit an existing one's search,
  limit, order, second filter and rescheduling, or build one from a Browse
  search.
- Feat: move a deck under another, or to the top level.
- Feat: unbury a deck's buried cards.

### Notes

- Feat: Change Deck and Reposition New Cards for a Browse selection.

### Fixes

- Fix: the Library failed with "Couldn't Load Decks" on Xcode 27 builds. The
  static linker dropped the objects holding `DeckClient`'s and `StatsClient`'s
  live dependency conformances, so the app and the watch silently used the
  unimplemented test clients. Both composition roots now bind them. The
  widgets read their snapshot through the same client, so they fill again too.
- Fix (#52): long MathJax no longer runs off the card. Display equations wider
  than the card scroll sideways inside their own box, wide inline math is
  contained the same way, and the answer bar no longer covers the last line
  when a card's CSS zeroes the body padding. The field editor grows with its
  text instead of capping at 160 points, so a long equation stays editable to
  its end.
- Fix (#25): the answer buttons show the engine's own interval labels
  (`describe_next_states`), so a 30-second relearning step reads "<1m" rather
  than "0m", and hours, months and years round the way desktop rounds them.
- Fix (#23): sideloaded builds whose App Group AltStore or SideStore renamed
  find it through `ALTAppGroups`, so the widgets and the app share their data
  again.
- Fix (#49): decks in the grid layout each own their long-press menu. The grid
  shared one list row, so a long press could open the neighbouring card's menu,
  and its Delete confirmation could fail to appear.
- Fix (#2): the Reviews, Cards Added and Future Due charts span the whole
  selected period with ticks labelled "Today", "-7d", "3mo" and so on, instead
  of shrinking the axis to the days that happen to have bars and clipping the
  bar at its edge.

## 0.2.0 — 2026-09-19

Two things that were quietly broken got fixed: media sync now waits for the
engine to report completion instead of firing and forgetting, and collection
maintenance is addressed through the service the FFI actually dispatches. The
rest is reach and polish — Shortcuts and Siri actions, a streak card, duplicate
detection in the browser, decks as a grid, keyboard control in the reviewer, and
a Human Interface Guidelines pass over the deck, settings and review screens.

No collection format change — the engine is still Anki `26.05`, the same as
0.1.0, so a collection opened in 0.2.0 stays readable by 0.1.0.

### Studying

- Feat: rate, reveal and undo a card from a hardware keyboard, with the
  typed-answer field surviving the reveal.
- Feat: deck import shows progress while it runs instead of an alert once it is
  over.
- Fix: undo no longer borrows the deck-finished haptic.
- Fix: the reviewer releases its audio session when it closes.
- Fix: a deck counts as empty by its card total, not by today's queue, so an
  all-suspended deck no longer claims to be finished.

### Decks

- Feat: the library lists decks as rows or as a grid.
- Feat: HIG pass on deck detail and deck options — semantic toolbar placements,
  real alert titles, confirmations separated from plain alerts.
- Feat: the library toolbar is Sync, New Deck and a More menu, instead of four
  unlabelled icons.

### Notes

- Feat: find duplicate notes that share a first field, through an app-only RPC
  (service 200) rather than Anki's `dupe:` operator, which only answers "who
  else has *this* value".
- Feat: clear unused tags from the tag manager.
- Feat: the image-occlusion editor stores the fitted image rather than the
  camera original.
- Fix: a warning before discarding an unsaved note.
- Fix: a failed browse load offers a retry instead of asking for a pull that
  does nothing.

### Reader

- Feat: both web views share one tap-to-lookup extractor, so a lookup in the
  reviewer behaves exactly like a lookup in the reader.
- Feat: redesigned continue-reading ribbon and cover placeholder.
- Fix: lookups start at the tapped character and honour the configured scan
  length; ruby annotations are no longer tokenized.

### Sync

- Feat: media sync polls the engine for completion instead of firing and
  forgetting, and shows the engine's own progress text. The proto progress
  fields are localized display lines with no numbers to parse, so the previous
  code showed "Syncing media 0/0" for an entire download
  (PR #27, thanks to [@myaumura](https://github.com/myaumura)).
- Fix: a profile switch waits for cancellation before swapping the collection.
- Fix: a failed reopen after a `.colpkg` export is surfaced rather than
  swallowed.

### Statistics

- Feat: a streak card at the top of the dashboard — current streak against the
  same point last month.
- Feat: every chart carries a VoiceOver summary instead of being an unlabelled
  image.

### Beyond the phone

- Feat: Shortcuts and Siri actions — study a deck, sync the collection, ask how
  many cards are due. Available from Shortcuts, Spotlight and voice.

### Appearance

- Feat: a four-step welcome tour on first run, skippable at any point.
- Fix: every bundled palette meets WCAG AA contrast, with a test that fails if a
  future palette does not.

### Under the hood

- Change: package targets dropped the `Amgi` prefix — `AmgiTheme` is `Theme`,
  `AmgiCharts` is `StatsCharts`, `AmgiAppCore` is `AppCore`. Module names only;
  no API behaviour changed.
- Change: `AmgiApp.xcodeproj` is no longer tracked. It is generated from
  `AmgiApp/project.yml`, so run `xcodegen generate` after cloning.
- Change: the guides are split by domain under `Documentation/`, and each
  package carries an `AGENTS.md` describing the rules it enforces.
- Fix: collection maintenance ops are addressed through the backend service;
  `CollectionService` (2) is never dispatched over the FFI.
- Fix: findings from an audit of the staged tree — a reload race in the
  duplicates view, an unguarded `postMessage`, temp `.apkg` cleanup, and
  collection open-path ordering.

## 0.1.0 — 2026-09-02

Adopted `0.MINOR.PATCH` versioning and pinned the engine to Anki `26.05`
(from `25.09.2`). A long correctness and performance pass: blocking engine calls
moved off the main thread, reviews and writes stopped being lost silently,
startup became recoverable, and sync endpoints, card navigation and occlusion
mask serialization were hardened. Adds suspend/bury, per-deck limit extension,
and honest loading states across review, sync and stats.

## 0.0.5 and earlier — 2026-07-27 and before

Foundation: the Rust engine bridge, sync (including self-hosted servers), FSRS
scheduling, the EPUB reader with offline dictionary lookup, image occlusion, the
card template editor, multi-theme support, widgets and the watchOS app. See the
[release history](https://github.com/antigluten/amgi/releases).
