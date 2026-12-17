/// Immutable data models, JSON codec (`v: 1`), and built-in presets for
/// smart playlists (rule-based dynamic track collections).
library;

import 'dart:convert';

import 'package:aestheticy/diagnostics/app_logger.dart';

/// Current schema version of serialized smart-playlist rules JSON.
const int kSmartPlaylistRulesVersion = 1;

/// Maximum number of tracks a smart playlist evaluation can return.
const int kSmartPlaylistMaxResults = 5000;

/// How rules within a smart playlist combine.
enum SmartMatchMode {
  /// Track must match every rule (`AND`).
  all('all'),

  /// Track must match at least one rule (`OR`).
  any('any');

  /// Serialized wire identifier.
  final String wireName;

  const SmartMatchMode(this.wireName);

  /// Parses [raw], returning `null` if unknown.
  static SmartMatchMode? tryFromWire(Object? raw) {
    if (raw is! String) return null;
    for (final v in values) {
      if (v.wireName == raw) return v;
    }
    return null;
  }
}

/// Sort direction for smart playlist evaluation.
enum SmartSortDir {
  /// Ascending order.
  asc('asc'),

  /// Descending order.
  desc('desc');

  /// Serialized wire identifier.
  final String wireName;

  const SmartSortDir(this.wireName);

  /// Parses [raw], returning `null` if unknown.
  static SmartSortDir? tryFromWire(Object? raw) {
    if (raw is! String) return null;
    for (final v in values) {
      if (v.wireName == raw) return v;
    }
    return null;
  }
}

/// Value domain of a [SmartField].
enum SmartFieldType {
  /// Text field (uses normalized matching).
  text,

  /// Numeric field.
  number,

  /// Timestamp / date field (epoch ms).
  date,

  /// Boolean flag.
  boolean,

  /// Manual playlist ID reference.
  playlist,
}

/// Whitelisted track & user-data fields allowed in smart-playlist rules.
///
/// Every value maps to a fixed SQL expression inside the evaluator; arbitrary
/// field names in stored JSON are rejected.
enum SmartField {
  title('title', SmartFieldType.text),
  artist('artist', SmartFieldType.text),
  album('album', SmartFieldType.text),
  genre('genre', SmartFieldType.text),
  year('year', SmartFieldType.number),
  durationSec('duration_sec', SmartFieldType.number),
  format('format', SmartFieldType.text),
  dateAdded('date_added', SmartFieldType.date),
  rating('rating', SmartFieldType.number),
  isFavorite('is_favorite', SmartFieldType.boolean),
  playCount('play_count', SmartFieldType.number),
  lastPlayed('last_played', SmartFieldType.date),
  skipCount('skip_count', SmartFieldType.number),
  inPlaylist('in_playlist', SmartFieldType.playlist);

  /// Wire field identifier stored in JSON.
  final String wireName;

  /// Value type determining compatible operators.
  final SmartFieldType type;

  const SmartField(this.wireName, this.type);

  /// Parses [raw] into a whitelisted [SmartField], or `null` if unknown.
  static SmartField? tryFromWire(Object? raw) {
    if (raw is! String) return null;
    for (final v in values) {
      if (v.wireName == raw) return v;
    }
    return null;
  }

  /// Whether this field can be used in the `ORDER BY` clause.
  bool get isSortable => this != SmartField.inPlaylist;
}

/// Whitelisted rule operators.
enum SmartOp {
  // Text operators
  contains('contains'),
  notContains('not_contains'),
  equals('equals'),
  startsWith('starts_with'),

  // Numeric & playlist operators
  eq('eq'),
  neq('neq'),
  gt('gt'),
  gte('gte'),
  lt('lt'),
  lte('lte'),
  between('between'),

  // Date operators
  withinLastDays('within_last_days'),
  before('before'),
  after('after'),
  thisYear('this_year'),
  neverPlayed('never_played'),
  notPlayedInDays('not_played_in_days'),

  // Boolean operators
  isTrue('is_true'),
  isFalse('is_false');

  /// Wire operator identifier stored in JSON.
  final String wireName;

  const SmartOp(this.wireName);

  /// Parses [raw] into a whitelisted [SmartOp], or `null` if unknown.
  static SmartOp? tryFromWire(Object? raw) {
    if (raw is! String) return null;
    for (final v in values) {
      if (v.wireName == raw) return v;
    }
    return null;
  }

  /// Whether this operator expects no user-supplied operand value.
  bool get isUnary =>
      this == SmartOp.isTrue ||
      this == SmartOp.isFalse ||
      this == SmartOp.thisYear ||
      this == SmartOp.neverPlayed;

  /// Returns all valid operators for [field].
  static List<SmartOp> allowedFor(SmartField field) {
    switch (field.type) {
      case SmartFieldType.text:
        return const [
          SmartOp.contains,
          SmartOp.notContains,
          SmartOp.equals,
          SmartOp.startsWith,
        ];
      case SmartFieldType.number:
        return const [
          SmartOp.eq,
          SmartOp.neq,
          SmartOp.gt,
          SmartOp.gte,
          SmartOp.lt,
          SmartOp.lte,
          SmartOp.between,
        ];
      case SmartFieldType.date:
        if (field == SmartField.lastPlayed) {
          return const [
            SmartOp.withinLastDays,
            SmartOp.before,
            SmartOp.after,
            SmartOp.thisYear,
            SmartOp.neverPlayed,
            SmartOp.notPlayedInDays,
          ];
        }
        return const [
          SmartOp.withinLastDays,
          SmartOp.before,
          SmartOp.after,
          SmartOp.thisYear,
        ];
      case SmartFieldType.boolean:
        return const [
          SmartOp.isTrue,
          SmartOp.isFalse,
        ];
      case SmartFieldType.playlist:
        return const [
          SmartOp.equals,
          SmartOp.neq,
        ];
    }
  }
}

/// Immutable single predicate inside a [SmartPlaylistRules] definition.
class SmartRule {
  /// Whitelisted field to inspect.
  final SmartField field;

  /// Whitelisted comparison operator (must be valid for [field]).
  final SmartOp op;

  /// Bound operand value (`String`, `num`, `List<num>` of length 2 for `between`,
  /// int playlist ID, epoch ms / days count, or `null` for unary ops).
  final Object? value;

  /// Creates an immutable [SmartRule].
  const SmartRule({
    required this.field,
    required this.op,
    this.value,
  });

  /// Creates an updated copy of this rule.
  SmartRule copyWith({
    SmartField? field,
    SmartOp? op,
    Object? value = _sentinel,
  }) {
    return SmartRule(
      field: field ?? this.field,
      op: op ?? this.op,
      value: identical(value, _sentinel) ? this.value : value,
    );
  }

  /// Serializes this rule into JSON.
  Map<String, Object?> toJson() => {
        'field': field.wireName,
        'op': op.wireName,
        if (!op.isUnary) 'value': value,
      };

  /// Parses [raw] strictly using whitelisted fields, ops, and value types.
  static SmartRule? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final field = SmartField.tryFromWire(raw['field']);
    final op = SmartOp.tryFromWire(raw['op']);
    if (field == null || op == null) return null;
    if (!SmartOp.allowedFor(field).contains(op)) return null;

    final rawVal = raw['value'];
    if (op.isUnary) {
      return SmartRule(field: field, op: op);
    }

    switch (field.type) {
      case SmartFieldType.text:
        if (rawVal is! String) return null;
        return SmartRule(field: field, op: op, value: rawVal);
      case SmartFieldType.number:
        if (op == SmartOp.between) {
          if (rawVal is! List || rawVal.length != 2) return null;
          final a = _parseFiniteNum(rawVal[0]);
          final b = _parseFiniteNum(rawVal[1]);
          if (a == null || b == null) return null;
          return SmartRule(field: field, op: op, value: List<num>.unmodifiable([a, b]));
        }
        final n = _parseFiniteNum(rawVal);
        if (n == null) return null;
        return SmartRule(field: field, op: op, value: n);
      case SmartFieldType.date:
        if (op == SmartOp.withinLastDays || op == SmartOp.notPlayedInDays) {
          final days = _parseFiniteInt(rawVal);
          if (days == null || days < 0) return null;
          return SmartRule(field: field, op: op, value: days);
        }
        final ms = _parseFiniteInt(rawVal);
        if (ms == null) return null;
        return SmartRule(field: field, op: op, value: ms);
      case SmartFieldType.boolean:
        return SmartRule(field: field, op: op);
      case SmartFieldType.playlist:
        final pid = _parseFiniteInt(rawVal);
        if (pid == null || pid <= 0) return null;
        return SmartRule(field: field, op: op, value: pid);
    }
  }

  static num? _parseFiniteNum(Object? raw) {
    if (raw is num) return raw.isFinite ? raw : null;
    if (raw is String) {
      final parsed = num.tryParse(raw.trim());
      return (parsed != null && parsed.isFinite) ? parsed : null;
    }
    return null;
  }

  static int? _parseFiniteInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num && raw.isFinite) return raw.round();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SmartRule) return false;
    if (field != other.field || op != other.op) return false;
    final a = value;
    final b = other.value;
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
      return true;
    }
    return a == b;
  }

  @override
  int get hashCode {
    final valHash = value is List
        ? Object.hashAll(value as List<Object?>)
        : value.hashCode;
    return Object.hash(field, op, valHash);
  }
}

const Object _sentinel = Object();

/// Sort specification inside [SmartPlaylistRules].
class SmartSortSpec {
  /// Field used to order matching tracks.
  final SmartField field;

  /// Direction (`asc` or `desc`).
  final SmartSortDir dir;

  /// Creates an immutable [SmartSortSpec].
  const SmartSortSpec({
    this.field = SmartField.title,
    this.dir = SmartSortDir.asc,
  });

  /// Serializes this sort spec into JSON.
  Map<String, Object?> toJson() => {
        'field': field.wireName,
        'dir': dir.wireName,
      };

  /// Parses [raw], returning `null` if unknown field or direction is used.
  static SmartSortSpec? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final field = SmartField.tryFromWire(raw['field']);
    final dir = SmartSortDir.tryFromWire(raw['dir']);
    if (field == null || !field.isSortable || dir == null) return null;
    return SmartSortSpec(field: field, dir: dir);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SmartSortSpec && field == other.field && dir == other.dir;

  @override
  int get hashCode => Object.hash(field, dir);
}

/// Versioned immutable rule set for a smart playlist (`"v": 1`).
class SmartPlaylistRules {
  /// Envelope schema version.
  final int version;

  /// Rule combination mode (`all` = AND, `any` = OR).
  final SmartMatchMode match;

  /// Ordered predicate list.
  final List<SmartRule> rules;

  /// Sort field and direction.
  final SmartSortSpec sort;

  /// Optional result limit (`null` means up to [kSmartPlaylistMaxResults]).
  final int? limit;

  /// Whether tracks marked with missing files in `track_identity` are kept.
  final bool includeMissingFiles;

  /// Creates an immutable [SmartPlaylistRules] object.
  SmartPlaylistRules({
    this.version = kSmartPlaylistRulesVersion,
    this.match = SmartMatchMode.all,
    List<SmartRule> rules = const [],
    this.sort = const SmartSortSpec(),
    this.limit,
    this.includeMissingFiles = false,
  }) : rules = List<SmartRule>.unmodifiable(rules);

  /// Creates a copy with replaced properties.
  SmartPlaylistRules copyWith({
    SmartMatchMode? match,
    List<SmartRule>? rules,
    SmartSortSpec? sort,
    Object? limit = _sentinel,
    bool? includeMissingFiles,
  }) {
    return SmartPlaylistRules(
      version: version,
      match: match ?? this.match,
      rules: rules ?? this.rules,
      sort: sort ?? this.sort,
      limit: identical(limit, _sentinel) ? this.limit : limit as int?,
      includeMissingFiles: includeMissingFiles ?? this.includeMissingFiles,
    );
  }

  /// Encodes this rules object to JSON map matching the `"v": 1` contract.
  Map<String, Object?> toJson() => {
        'v': version,
        'match': match.wireName,
        'rules': [for (final r in rules) r.toJson()],
        'sort': sort.toJson(),
        'limit': limit,
        if (includeMissingFiles) 'include_missing_files': true,
      };

  /// Encodes this rules object as a JSON string.
  String toJsonString() => jsonEncode(toJson());

  /// Strictly parses [rawJson]. Returns `null` on unsupported version, syntax
  /// error, or unknown field/operator so callers can mark the playlist
  /// unreadable (`"Can't load rules"`) without executing or crashing.
  static SmartPlaylistRules? tryParseJsonString(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      return tryFromJson(decoded);
    } on FormatException catch (e, st) {
      AppLogger.instance.debug(
        'SmartPlaylists',
        'Failed decoding smart playlist rules JSON',
        e,
        st,
      );
      return null;
    }
  }

  /// Parses [raw] map strictly. Returns `null` on unknown version/field/op.
  static SmartPlaylistRules? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    if (raw['v'] != kSmartPlaylistRulesVersion) return null;

    final match = raw.containsKey('match')
        ? SmartMatchMode.tryFromWire(raw['match'])
        : SmartMatchMode.all;
    if (match == null) return null;

    final rawRules = raw['rules'];
    if (rawRules is! List) return null;
    final parsedRules = <SmartRule>[];
    for (final item in rawRules) {
      final rule = SmartRule.tryFromJson(item);
      if (rule == null) return null;
      parsedRules.add(rule);
    }

    final SmartSortSpec sort;
    if (raw['sort'] == null) {
      sort = const SmartSortSpec();
    } else {
      final parsedSort = SmartSortSpec.tryFromJson(raw['sort']);
      if (parsedSort == null) return null;
      sort = parsedSort;
    }

    int? limit;
    final rawLimit = raw['limit'];
    if (rawLimit != null) {
      if (rawLimit is! int || rawLimit <= 0) return null;
      limit = rawLimit > kSmartPlaylistMaxResults
          ? kSmartPlaylistMaxResults
          : rawLimit;
    }

    final rawIncludeMissing = raw['include_missing_files'];
    if (rawIncludeMissing != null && rawIncludeMissing is! bool) return null;

    return SmartPlaylistRules(
      version: kSmartPlaylistRulesVersion,
      match: match,
      rules: parsedRules,
      sort: sort,
      limit: limit,
      includeMissingFiles: (rawIncludeMissing as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SmartPlaylistRules) return false;
    if (version != other.version ||
        match != other.match ||
        sort != other.sort ||
        limit != other.limit ||
        includeMissingFiles != other.includeMissingFiles ||
        rules.length != other.rules.length) {
      return false;
    }
    for (var i = 0; i < rules.length; i++) {
      if (rules[i] != other.rules[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        version,
        match,
        Object.hashAll(rules),
        sort,
        limit,
        includeMissingFiles,
      );
}

/// Metadata record for a persisted smart playlist in `userdata.smart_playlists`.
class SmartPlaylist {
  /// Stable UUID/string primary key.
  final String id;

  /// Display name (or fallback for user playlists).
  final String name;

  /// Raw serialized JSON stored in `rules_json`.
  final String rulesJson;

  /// Parsed valid rules, or `null` when [hasInvalidRules] is true.
  final SmartPlaylistRules? rules;

  /// Non-null for the 7 system-managed built-in smart playlists.
  final String? builtinKey;

  /// Sort field persisted in row metadata.
  final String? sortField;

  /// Sort direction persisted in row metadata.
  final String? sortDir;

  /// Optional result limit persisted in row metadata.
  final int? limitCount;

  /// Creation timestamp in epoch ms.
  final int createdMs;

  /// Last update timestamp in epoch ms.
  final int updatedMs;

  /// Display order index.
  final int position;

  /// Whether this smart playlist is hidden by the user (used for built-ins).
  final bool isHidden;

  /// Cached track count from the last evaluation (`0` when unreadable).
  final int trackCount;

  /// Whether stored rules failed schema/whitelist validation (`"Can't load rules"`).
  bool get hasInvalidRules => rules == null;

  /// Whether this playlist is a protected built-in preset.
  bool get isBuiltIn => builtinKey != null && builtinKey!.isNotEmpty;

  /// Creates a [SmartPlaylist] domain model.
  const SmartPlaylist({
    required this.id,
    required this.name,
    required this.rulesJson,
    required this.rules,
    this.builtinKey,
    this.sortField,
    this.sortDir,
    this.limitCount,
    required this.createdMs,
    required this.updatedMs,
    this.position = 0,
    this.isHidden = false,
    this.trackCount = 0,
  });

  /// Returns an updated copy with modified fields.
  SmartPlaylist copyWith({
    String? name,
    String? rulesJson,
    Object? rules = _sentinel,
    String? sortField,
    String? sortDir,
    Object? limitCount = _sentinel,
    int? updatedMs,
    int? position,
    bool? isHidden,
    int? trackCount,
  }) {
    return SmartPlaylist(
      id: id,
      name: name ?? this.name,
      rulesJson: rulesJson ?? this.rulesJson,
      rules: identical(rules, _sentinel)
          ? this.rules
          : rules as SmartPlaylistRules?,
      builtinKey: builtinKey,
      sortField: sortField ?? this.sortField,
      sortDir: sortDir ?? this.sortDir,
      limitCount: identical(limitCount, _sentinel)
          ? this.limitCount
          : limitCount as int?,
      createdMs: createdMs,
      updatedMs: updatedMs ?? this.updatedMs,
      position: position ?? this.position,
      isHidden: isHidden ?? this.isHidden,
      trackCount: trackCount ?? this.trackCount,
    );
  }
}

/// Built-in preset keys and localization keys for smart playlists.
abstract final class SmartPlaylistBuiltIns {
  /// Recently added within 30 days.
  static const String recentlyAdded = 'recently_added';

  /// Most played tracks.
  static const String mostPlayed = 'most_played';

  /// Never played tracks.
  static const String neverPlayed = 'never_played';

  /// Favorited tracks.
  static const String favorites = 'favorites';

  /// Top rated tracks (4–5 stars).
  static const String topRated = 'top_rated';

  /// Tracks not played in the last 90 days.
  static const String notPlayed90d = 'not_played_90d';

  /// Tracks added during the current calendar year.
  static const String addedThisYear = 'added_this_year';

  /// Maps a built-in key to its `AppStrings` localization key.
  static String? titleKeyFor(String? builtinKey) {
    switch (builtinKey) {
      case recentlyAdded:
        return 'smartPlaylists.builtin.recentlyAdded';
      case mostPlayed:
        return 'smartPlaylists.builtin.mostPlayed';
      case neverPlayed:
        return 'smartPlaylists.builtin.neverPlayed';
      case favorites:
        return 'smartPlaylists.builtin.favorites';
      case topRated:
        return 'smartPlaylists.builtin.topRated';
      case notPlayed90d:
        return 'smartPlaylists.builtin.notPlayed90d';
      case addedThisYear:
        return 'smartPlaylists.builtin.addedThisYear';
      default:
        return null;
    }
  }

  /// Generates the canonical list of 7 built-in preset specs.
  static List<
      ({
        String builtinKey,
        String defaultName,
        int position,
        SmartPlaylistRules rules,
      })> definitions([DateTime? now]) {
    return [
      (
        builtinKey: recentlyAdded,
        defaultName: 'Recently added (30 days)',
        position: 0,
        rules: SmartPlaylistRules(
          match: SmartMatchMode.all,
          rules: const [
            SmartRule(
              field: SmartField.dateAdded,
              op: SmartOp.withinLastDays,
              value: 30,
            ),
          ],
          sort: const SmartSortSpec(
            field: SmartField.dateAdded,
            dir: SmartSortDir.desc,
          ),
        ),
      ),
      (
        builtinKey: mostPlayed,
        defaultName: 'Most played',
        position: 1,
        rules: SmartPlaylistRules(
          match: SmartMatchMode.all,
          rules: const [
            SmartRule(
              field: SmartField.playCount,
              op: SmartOp.gte,
              value: 1,
            ),
          ],
          sort: const SmartSortSpec(
            field: SmartField.playCount,
            dir: SmartSortDir.desc,
          ),
          limit: 100,
        ),
      ),
      (
        builtinKey: neverPlayed,
        defaultName: 'Never played',
        position: 2,
        rules: SmartPlaylistRules(
          match: SmartMatchMode.all,
          rules: const [
            SmartRule(
              field: SmartField.lastPlayed,
              op: SmartOp.neverPlayed,
            ),
          ],
          sort: const SmartSortSpec(
            field: SmartField.title,
            dir: SmartSortDir.asc,
          ),
        ),
      ),
      (
        builtinKey: favorites,
        defaultName: 'Favorites',
        position: 3,
        rules: SmartPlaylistRules(
          match: SmartMatchMode.all,
          rules: const [
            SmartRule(
              field: SmartField.isFavorite,
              op: SmartOp.isTrue,
            ),
          ],
          sort: const SmartSortSpec(
            field: SmartField.dateAdded,
            dir: SmartSortDir.desc,
          ),
        ),
      ),
      (
        builtinKey: topRated,
        defaultName: 'Top rated (4–5 stars)',
        position: 4,
        rules: SmartPlaylistRules(
          match: SmartMatchMode.all,
          rules: const [
            SmartRule(
              field: SmartField.rating,
              op: SmartOp.between,
              value: [4, 5],
            ),
          ],
          sort: const SmartSortSpec(
            field: SmartField.rating,
            dir: SmartSortDir.desc,
          ),
        ),
      ),
      (
        builtinKey: notPlayed90d,
        defaultName: 'Not played in 90 days',
        position: 5,
        rules: SmartPlaylistRules(
          match: SmartMatchMode.all,
          rules: const [
            SmartRule(
              field: SmartField.lastPlayed,
              op: SmartOp.notPlayedInDays,
              value: 90,
            ),
          ],
          sort: const SmartSortSpec(
            field: SmartField.lastPlayed,
            dir: SmartSortDir.asc,
          ),
        ),
      ),
      (
        builtinKey: addedThisYear,
        defaultName: 'Added this year',
        position: 6,
        rules: SmartPlaylistRules(
          match: SmartMatchMode.all,
          rules: const [
            SmartRule(
              field: SmartField.dateAdded,
              op: SmartOp.thisYear,
            ),
          ],
          sort: const SmartSortSpec(
            field: SmartField.dateAdded,
            dir: SmartSortDir.desc,
          ),
        ),
      ),
    ];
  }
}
