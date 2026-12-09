import 'dart:convert';
import 'dart:ui' show Color;

import 'package:http/http.dart' as http;

/// A value the trainer records in a measurement: stored name, label, unit,
/// the range the form accepts, and whether it is a girth (cm around a body
/// part) rather than a general body value.
typedef MeasureField = ({
  String key,
  String label,
  String unit,
  double min,
  double max,
  bool girth,
});

/// UI settings published from the supervisor panel: texts, theme, layout,
/// lists, content blocks and app switches. Everything is optional; anything
/// missing or malformed falls back to the app's built-in design, so a bad
/// publish can never break the app.
class RemoteUi {
  const RemoteUi._({
    required this.version,
    required this.texts,
    required this.light,
    required this.dark,
    required this.radiusScale,
    required this.layout,
    required this.lists,
    required this.blocks,
    required this.app,
    required this.features,
    this.measurements,
  });

  static const empty = RemoteUi._(
    version: 0,
    texts: {},
    light: RemotePalette.none,
    dark: RemotePalette.none,
    radiusScale: 1,
    layout: {},
    lists: {},
    blocks: [],
    app: RemoteAppSettings.none,
    features: {},
  );

  /// The published revision; 0 when nothing is published.
  final int version;
  final Map<String, String> texts;
  final RemotePalette light;
  final RemotePalette dark;
  final double radiusScale;

  /// Section and shortcut orders by name (`trainer_home`, ...).
  final Map<String, List<String>> layout;

  /// String lists by name (`exercise_suggestions`, ...).
  final Map<String, List<String>> lists;
  final List<RemoteBlock> blocks;
  final RemoteAppSettings app;
  final Map<String, bool> features;

  /// Measurement form fields in order, or null for the built-in ones.
  final List<MeasureField>? measurements;

  /// The published text for [key], or [fallback].
  String text(String key, String fallback) {
    final value = texts[key];
    return value == null || value.trim().isEmpty ? fallback : value;
  }

  /// Features are on unless switched off.
  bool feature(String key) => features[key] ?? true;

  /// The published order for [key], or [fallback]; unknown names are kept
  /// out so an older app ignores sections it does not have.
  List<String> order(String key, List<String> fallback) {
    final value = layout[key];
    if (value == null) return fallback;
    return [
      for (final item in value)
        if (fallback.contains(item)) item,
    ];
  }

  List<String> list(String key, List<String> fallback) {
    final value = lists[key];
    return value == null || value.isEmpty ? fallback : value;
  }

  /// Lesson types with colors, or null for the built-in ones.
  final List<({String name, Color color})>? lessonTypes = null;

  /// Blocks for [slot] that [role] (`trainer` or `member`) should see now.
  List<RemoteBlock> blocksFor(String slot, String role, DateTime now) => [
    for (final block in blocks)
      if (block.slot == slot &&
          (block.audience == 'all' || block.audience == role) &&
          (block.startsAt == null || !now.isBefore(block.startsAt!)) &&
          (block.endsAt == null || now.isBefore(block.endsAt!)))
        block,
  ];

  /// Parses `{version, config}` from `/v1/ui-config`. Never throws.
  static RemoteUi fromJson(Object? json) {
    try {
      if (json is! Map) return empty;
      final config = json['config'];
      if (config is! Map) return empty;
      final theme = _map(config['theme']);
      final layout = _map(config['layout']);
      final lists = _map(config['lists']);
      return _WithLessonTypes(
        RemoteUi._(
          version: (json['version'] as num?)?.toInt() ?? 0,
          texts: {
            for (final MapEntry(:key, :value) in _map(config['texts']).entries)
              if (value is String) key.toString(): value,
          },
          light: RemotePalette.fromJson(theme['light']),
          dark: RemotePalette.fromJson(theme['dark']),
          radiusScale: switch (theme['radius_scale']) {
            final num scale when scale >= 0 && scale <= 2 => scale.toDouble(),
            _ => 1,
          },
          layout: {
            for (final MapEntry(:key, :value) in layout.entries)
              if (value is List) key.toString(): _strings(value),
          },
          lists: {
            for (final MapEntry(:key, :value) in lists.entries)
              if (value is List && key != 'lesson_types')
                key.toString(): _strings(value),
          },
          blocks: [
            for (final block in _list(config['blocks']))
              ?RemoteBlock.fromJson(block),
          ],
          app: RemoteAppSettings.fromJson(config['app']),
          features: {
            for (final MapEntry(:key, :value) in _map(
              config['features'],
            ).entries)
              if (value is bool) key.toString(): value,
          },
          measurements: _measureFields(config['measurements']),
        ),
        [
          for (final item in _list(lists['lesson_types']))
            if (item is Map &&
                item['name'] is String &&
                parseHex(item['color']) != null)
              (name: item['name'] as String, color: parseHex(item['color'])!),
        ],
      );
    } on Object {
      return empty;
    }
  }

  /// The live settings from the server, or null when it cannot be asked.
  static Future<({RemoteUi ui, String raw})?> fetch({
    required String baseUrl,
    http.Client? client,
  }) async {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    try {
      final response = await (client ?? http.Client())
          .get(Uri.parse('$base/v1/ui-config'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final raw = utf8.decode(response.bodyBytes);
      return (ui: fromJson(jsonDecode(raw)), raw: raw);
    } on Object {
      return null;
    }
  }

  /// Reads what [fetch] returned as `raw` and was stored on the phone.
  static RemoteUi fromCache(String? raw) {
    if (raw == null) return empty;
    try {
      return fromJson(jsonDecode(raw));
    } on Object {
      return empty;
    }
  }
}

/// Carries the lesson types next to the rest (kept apart from the const
/// constructor because records with colors are not const).
class _WithLessonTypes extends RemoteUi {
  _WithLessonTypes(RemoteUi base, List<({String name, Color color})> types)
    : _types = types.isEmpty ? null : types,
      super._(
        version: base.version,
        texts: base.texts,
        light: base.light,
        dark: base.dark,
        radiusScale: base.radiusScale,
        layout: base.layout,
        lists: base.lists,
        blocks: base.blocks,
        app: base.app,
        features: base.features,
        measurements: base.measurements,
      );

  final List<({String name, Color color})>? _types;

  @override
  List<({String name, Color color})>? get lessonTypes => _types;
}

class RemotePalette {
  const RemotePalette({
    this.accent,
    this.ink,
    this.canvas,
    this.surface,
    this.muted,
    this.hero,
  });

  static const none = RemotePalette();

  final Color? accent;
  final Color? ink;
  final Color? canvas;
  final Color? surface;
  final Color? muted;
  final Color? hero;

  bool get isEmpty =>
      accent == null &&
      ink == null &&
      canvas == null &&
      surface == null &&
      muted == null &&
      hero == null;

  static RemotePalette fromJson(Object? json) {
    final map = _map(json);
    if (map.isEmpty) return none;
    return RemotePalette(
      accent: parseHex(map['accent']),
      ink: parseHex(map['ink']),
      canvas: parseHex(map['canvas']),
      surface: parseHex(map['surface']),
      muted: parseHex(map['muted']),
      hero: parseHex(map['hero']),
    );
  }
}

class RemoteAppSettings {
  const RemoteAppSettings({
    this.minBuild,
    this.updateMessage,
    this.storeUrl,
    this.maintenanceMessage,
  });

  static const none = RemoteAppSettings();

  /// Builds below this must update before going on.
  final int? minBuild;
  final String? updateMessage;
  final String? storeUrl;

  /// Shown over the app while set.
  final String? maintenanceMessage;

  static RemoteAppSettings fromJson(Object? json) {
    final map = _map(json);
    if (map.isEmpty) return none;
    final maintenance = _map(map['maintenance']);
    return RemoteAppSettings(
      minBuild: (map['min_build'] as num?)?.toInt(),
      updateMessage: map['update_message'] as String?,
      storeUrl: map['store_url'] as String?,
      maintenanceMessage: maintenance['enabled'] == true
          ? maintenance['message'] as String?
          : null,
    );
  }
}

/// What tapping a block does.
sealed class RemoteAction {
  const RemoteAction();

  static RemoteAction? fromJson(Object? json) {
    final map = _map(json);
    return switch (map['kind']) {
      'url'
          when map['url'] is String &&
              (map['url'] as String).startsWith('https://') =>
        RemoteUrlAction(Uri.parse(map['url'] as String)),
      'tab' when map['tab'] is String => RemoteTabAction(map['tab'] as String),
      'request_lesson' => const RemoteRequestLessonAction(),
      _ => null,
    };
  }
}

class RemoteUrlAction extends RemoteAction {
  const RemoteUrlAction(this.url);
  final Uri url;
}

class RemoteTabAction extends RemoteAction {
  const RemoteTabAction(this.tab);

  /// `home`, `schedule`, `members`, `profile`, `workout`, `diet` or
  /// `measurements`.
  final String tab;
}

class RemoteRequestLessonAction extends RemoteAction {
  const RemoteRequestLessonAction();
}

/// One component of a block.
sealed class RemoteItem {
  const RemoteItem();

  static RemoteItem? fromJson(Object? json) {
    final map = _map(json);
    String? str(String key) => map[key] is String ? map[key] as String : null;
    return switch (map['type']) {
      'text' when str('text') != null => RemoteText(
        str('text')!,
        style: str('style') ?? 'body',
      ),
      'card' when str('title') != null => RemoteCard(
        title: str('title')!,
        body: str('body') ?? '',
        icon: str('icon'),
        tone: str('tone') ?? 'neutral',
        action: RemoteAction.fromJson(map['action']),
      ),
      'image' when (str('url') ?? '').startsWith('https://') => RemoteImage(
        url: Uri.parse(str('url')!),
        aspect: (map['aspect'] as num?)?.toDouble() ?? 16 / 9,
        alt: str('alt') ?? '',
        action: RemoteAction.fromJson(map['action']),
      ),
      'button' when str('label') != null => switch (RemoteAction.fromJson(
        map['action'],
      )) {
        final action? => RemoteButton(
          label: str('label')!,
          action: action,
          primary: str('style') != 'secondary',
        ),
        null => null,
      },
      'divider' => const RemoteDivider(),
      _ => null,
    };
  }
}

class RemoteText extends RemoteItem {
  const RemoteText(this.text, {this.style = 'body'});
  final String text;

  /// `title`, `body` or `caption`.
  final String style;
}

class RemoteCard extends RemoteItem {
  const RemoteCard({
    required this.title,
    this.body = '',
    this.icon,
    this.tone = 'neutral',
    this.action,
  });
  final String title;
  final String body;
  final String? icon;

  /// `neutral`, `accent`, `success`, `warning` or `danger`.
  final String tone;
  final RemoteAction? action;
}

class RemoteImage extends RemoteItem {
  const RemoteImage({
    required this.url,
    this.aspect = 16 / 9,
    this.alt = '',
    this.action,
  });
  final Uri url;
  final double aspect;
  final String alt;
  final RemoteAction? action;
}

class RemoteButton extends RemoteItem {
  const RemoteButton({
    required this.label,
    required this.action,
    this.primary = true,
  });
  final String label;
  final RemoteAction action;
  final bool primary;
}

class RemoteDivider extends RemoteItem {
  const RemoteDivider();
}

class RemoteBlock {
  const RemoteBlock({
    required this.id,
    required this.slot,
    required this.items,
    this.audience = 'all',
    this.startsAt,
    this.endsAt,
    this.dismissible = false,
  });

  final String id;

  /// `home_top` or `home_bottom`.
  final String slot;

  /// `all`, `trainer` or `member`.
  final String audience;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool dismissible;
  final List<RemoteItem> items;

  static RemoteBlock? fromJson(Object? json) {
    final map = _map(json);
    final id = map['id'];
    final slot = map['slot'];
    if (id is! String || slot is! String) return null;
    final items = [
      for (final item in _list(map['items'])) ?RemoteItem.fromJson(item),
    ];
    if (items.isEmpty) return null;
    return RemoteBlock(
      id: id,
      slot: slot,
      audience: map['audience'] as String? ?? 'all',
      startsAt: DateTime.tryParse(map['starts_at'] as String? ?? ''),
      endsAt: DateTime.tryParse(map['ends_at'] as String? ?? ''),
      dismissible: map['dismissible'] == true,
      items: items,
    );
  }
}

Color? parseHex(Object? value) {
  if (value is! String || value.length != 7 || !value.startsWith('#')) {
    return null;
  }
  final rgb = int.tryParse(value.substring(1), radix: 16);
  return rgb == null ? null : Color(0xFF000000 | rgb);
}

Map<Object?, Object?> _map(Object? value) =>
    value is Map ? value.cast<Object?, Object?>() : const {};

List<Object?> _list(Object? value) => value is List ? value : const [];

/// Well-formed fields only, each key once; null when none are left.
List<MeasureField>? _measureFields(Object? value) {
  final keyPattern = RegExp(r'^[a-z][a-z0-9_]{1,39}$');
  final fields = <MeasureField>[];
  for (final item in _list(value)) {
    if (item is! Map) continue;
    final key = item['key'];
    final label = item['label'];
    final min = item['min'];
    final max = item['max'];
    if (key is! String ||
        !keyPattern.hasMatch(key) ||
        label is! String ||
        label.trim().isEmpty ||
        min is! num ||
        max is! num ||
        min <= 0 ||
        min >= max ||
        fields.any((field) => field.key == key)) {
      continue;
    }
    final unit = item['unit'];
    fields.add((
      key: key,
      label: label.trim(),
      unit: unit is String ? unit.trim() : '',
      min: min.toDouble(),
      max: max.toDouble(),
      girth: item['group'] == 'girth',
    ));
  }
  return fields.isEmpty ? null : fields;
}

List<String> _strings(List<Object?> value) => [
  for (final item in value)
    if (item is String && item.trim().isNotEmpty) item,
];
