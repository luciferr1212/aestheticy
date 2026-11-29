# ADR 0013: Arabic-Aware Sort Keys, Normalized Search, BidiText, and Whitelisted Smart Playlists

- **Status:** Accepted
- **Date:** 2026-11-29
- **Task:** QW2b + 9D

## Context

Two major improvements were needed together:
1. **Multilingual Arabic/Latin sorting, search, and bidirectional rendering (QW2b):** Sorting in SQLite and Dart previously relied on `TextNormalizer.normalize` without natural numeric ordering, leading-article stripping, Arabic-Indic/Persian digit normalization, configurable mixed-script ordering, or `ي/ى` and `ة/ه` separation on sort keys, while UI labels used raw `Text(..., textDirection: textDirectionFor(...))` directly at every call site.
2. **Smart playlists (9D):** Users needed dynamic rule-based playlists combining track metadata (`library.db`) and user signals (`userdata.db` favorites, ratings, play/skip counts, and manual playlist membership) without introducing SQL injection risk, schema corruption during upgrades, or blocking the UI isolate.

## Decisions

### 1. Pure-Dart `SortKey` & Stored Indexed Columns (`library.db` v5)
- Added pure-Dart `SortKey` (`lib/library/sort_key.dart`) and `SortScriptOrder` (`latinFirst`, `arabicFirst`, `resolve`).
- `SortKey.compute` uses `TextNormalizer.normalizeForSort`: lowercases, strips Latin accents, strips Arabic tashkeel and tatweel, unifies Alef variants, normalizes Arabic-Indic (`٠-٩`) and Persian (`۰-۹`) digits to ASCII `0-9`, optionally strips leading articles (`"ال"`, `"the"`, `"a"`, `"an"` — controlled by `AppSettings.ignoreLeadingArticles`, default ON, without mutating stored/display text), encodes digit runs for natural numeric order (`"Track 2"` before `"Track 10"`), and prioritizes Arabic vs. Latin according to `SortScriptOrder` (defaulting to app language via `AppSettings.sortScriptOrder = 'followLanguage'`, migrated via `SettingsStore` v3 -> v4).
- **Why `ي/ى` and `ة/ه` are unified in search keys only:** Collapsing `ي`/`ى` and `ة`/`ه` during alphabetical sorting merges distinct lexical endings (e.g. `ليلي` vs `ليلى`, `مدينة` vs `مدينه`) into equal keys and produces unstable tie ordering; preserving them in `normalizeForSort` keeps alphabetical order exact while `normalizeForSearch` unifies them (plus symmetric optional `"ال"`) for forgiving query matching.
- **SQL benchmark decision:** Registering deterministic `sort_key` in SQLite was benchmarked on a generated 50,000-track in-memory table: `ORDER BY sort_key(title)` took **1,235 ms** (> 150 ms threshold), whereas `ORDER BY title_sort_key` on stored indexed columns took **141 ms**. Accordingly, `library.db` was bumped to `kLibrarySchemaVersion = 5` adding `genre`, `title_sort_key`, `artist_sort_key`, `album_sort_key`, B-tree indexes, and `main.library_meta` with batched backfill and automatic rebuild on sort preference changes (`syncSortPreferences`).
- **Bidirectional rendering:** Consolidated direction detection in `detectTextDirection` (`lib/ui/common/bidi_text.dart`, handling neutral punctuation, Arabic-Indic/Persian digits, directional formatting marks, harakat, and first strong script runes) with `textDirectionFor` delegating to it, and introduced `BidiText` (`TextAlign.start` default) across track/album/artist/playlist rows & cards, Home, Now Playing, Queue, and synced/plain lyrics lines independently while preserving symmetric chrome and LTR numerals/timestamps/transport controls.

### 2. Versioned Rule JSON (`"v": 1`) & Whitelisted Parameterized SQL Evaluator (`userdata.db` v4)
- **Schema (`userdata.db` v4):** Added `userdata.smart_playlists` (`id`, `name`, `rules_json`, `builtin_key UNIQUE`, `sort_field`, `sort_dir`, `limit_count`, `created_ms`, `updated_ms`, `position`, `is_hidden`) inside a `userdata`-only transaction (`UserDataMigrator._migrateToV4`, never modifying `library.db`). Upgrading from v3 requires a verified pre-migration backup (`UserDataBackupService`), otherwise the app aborts to `UserDataAccessMode.safeReadOnly` where writes are blocked (`UserDataReadOnlyException`), existing v4 smart playlists remain readable, and un-upgraded v3 instances keep smart playlists hidden/empty.
- **Rule JSON schema (`"v": 1`):**
  ```json
  {
    "v": 1,
    "match": "all" | "any",
    "rules": [{ "field": "...", "op": "...", "value": ... }],
    "sort": { "field": "...", "dir": "asc" | "desc" },
    "limit": 100
  }
  ```
- **Strict whitelist + fail-safe parsing:** `SmartField` (`title`, `artist`, `album`, `genre`, `year`, `duration_sec`, `format`, `date_added`, `rating`, `is_favorite`, `play_count`, `last_played`, `skip_count`, `in_playlist`) and `SmartOp` (per-field-type operator sets) reject unknown versions, unknown fields, unknown or mismatched operators, and malformed JSON via `SmartPlaylistRules.tryParseJsonString` without throwing or executing SQL. Unreadable rows surface `"Can't load rules"` and are skipped safely.
- **Single parameterized SQL query:** `SqliteSmartPlaylistsStore` compiles rules exclusively via enum switches into ONE schema-qualified SQL query (`main.tracks` + `$u.favorites`, `$u.ratings`, `$u.play_events`, `$u.playlist_items`, `$u.track_identity`), binding every operand via `?` parameters, escaping `%`/`_`/`\` in `LIKE ... ESCAPE '\'` clauses, normalizing text rules with `normalize_text`, sorting titles via `title_sort_key`/`sort_key`, excluding tracks marked missing in `track_identity` (`missing_since_ms IS NOT NULL`) unless `includeMissingFiles` is true, and enforcing a hard cap of `5,000` rows.
- **Built-ins & reactivity:** Seven built-ins (`recently_added`, `most_played`, `never_played`, `favorites`, `top_rated`, `not_played_90d`, `added_this_year`) are seeded idempotently by `builtin_key` with localized EN/AR names; deletion is blocked on built-ins while hiding (`is_hidden`) is permitted. Re-evaluation hooks into existing `UserCollections`, `LibraryDataCache`, and `PlayRecorder.onHistoryRecorded` notifications with zero polling.

## Consequences
- `library.db` schema is now v5 (rebuildable from folders + tags, now storing `genre` and sort columns).
- `userdata.db` schema is now v4 with automatic pre-migration backup gating to `SafeReadOnly`.
- Adding a future rule field/operator requires updating both the `SmartField`/`SmartOp` whitelists and `"v"` parser explicitly, preserving forward safety for downgraded versions (`"Can't load rules"`).
