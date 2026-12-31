import 'dart:convert';
import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';

import 'practice_engine.dart';

const List<String> kGreatEmojiChoices = ['🤩', '😍', '🥰', '😎', '🤗'];
const List<String> kGoodEmojiChoices = ['🥴', '🙂', '😊', '😌'];
const List<String> kMissEmojiChoices = ['😂', '😅', '😵', '🙃'];

const List<Color> kRingColorChoices = [
  Color(0xFFD9BE92), // champagne
  Color(0xFF9ED9BE), // mint
  Color(0xFFA9C4E8), // sky
  Color(0xFFE3A9A9), // rose
];

const List<String> kRingColorNames = ['香槟金', '薄荷绿', '天空蓝', '豆沙粉'];

/// Global practice/performance settings. Persisted as JSON in SharedPreferences
/// so difficulty, emoji, toggles and mode-3 scroll positions survive mode
/// switches and app restarts.
class PracticeSettings {
  const PracticeSettings({
    this.difficulty = PracticeDifficulty.standard,
    this.leadOverrideMs = 0,
    this.greatOverrideMs = 0,
    this.goodOverrideMs = 0,
    this.ringEnabled = true,
    this.judgingEnabled = true,
    this.emojiEnabled = true,
    this.scoringEnabled = true,
    this.ringSize = 14,
    this.ringColorIndex = 0,
    this.greatEmoji = '🤩',
    this.goodEmoji = '🥴',
    this.missEmoji = '😂',
    this.performanceMode = false,
    this.upperScrollStart = -1,
    this.lowerScrollStart = -1,
    this.toneId = 'kawai',
  });

  final PracticeDifficulty difficulty;

  /// 0 means "use the difficulty preset"; otherwise a custom override.
  final int leadOverrideMs;
  final int greatOverrideMs;
  final int goodOverrideMs;

  final bool ringEnabled;
  final bool judgingEnabled;
  final bool emojiEnabled;
  final bool scoringEnabled;

  /// Outer ring radius in logical pixels.
  final double ringSize;
  final int ringColorIndex;
  final String greatEmoji;
  final String goodEmoji;
  final String missEmoji;

  /// Global practice/performance switch. Performance hides rings/judging/
  /// emoji/score; the piano itself stays playable.
  final bool performanceMode;

  /// Mode-3 remembered white-key starts; -1 = use the default position.
  final int upperScrollStart;
  final int lowerScrollStart;

  final String toneId;

  Color get ringColor =>
      kRingColorChoices[ringColorIndex.clamp(0, kRingColorChoices.length - 1)];

  PracticeConfig get config => PracticeConfig(
    difficulty: difficulty,
    leadMs: leadOverrideMs > 0 ? leadOverrideMs : null,
    greatWindowMs: greatOverrideMs > 0 ? greatOverrideMs : null,
    goodWindowMs: goodOverrideMs > 0 ? goodOverrideMs : null,
  );

  PracticeSettings copyWith({
    PracticeDifficulty? difficulty,
    int? leadOverrideMs,
    int? greatOverrideMs,
    int? goodOverrideMs,
    bool? ringEnabled,
    bool? judgingEnabled,
    bool? emojiEnabled,
    bool? scoringEnabled,
    double? ringSize,
    int? ringColorIndex,
    String? greatEmoji,
    String? goodEmoji,
    String? missEmoji,
    bool? performanceMode,
    int? upperScrollStart,
    int? lowerScrollStart,
    String? toneId,
  }) {
    return PracticeSettings(
      difficulty: difficulty ?? this.difficulty,
      leadOverrideMs: leadOverrideMs ?? this.leadOverrideMs,
      greatOverrideMs: greatOverrideMs ?? this.greatOverrideMs,
      goodOverrideMs: goodOverrideMs ?? this.goodOverrideMs,
      ringEnabled: ringEnabled ?? this.ringEnabled,
      judgingEnabled: judgingEnabled ?? this.judgingEnabled,
      emojiEnabled: emojiEnabled ?? this.emojiEnabled,
      scoringEnabled: scoringEnabled ?? this.scoringEnabled,
      ringSize: ringSize ?? this.ringSize,
      ringColorIndex: ringColorIndex ?? this.ringColorIndex,
      greatEmoji: greatEmoji ?? this.greatEmoji,
      goodEmoji: goodEmoji ?? this.goodEmoji,
      missEmoji: missEmoji ?? this.missEmoji,
      performanceMode: performanceMode ?? this.performanceMode,
      upperScrollStart: upperScrollStart ?? this.upperScrollStart,
      lowerScrollStart: lowerScrollStart ?? this.lowerScrollStart,
      toneId: toneId ?? this.toneId,
    );
  }

  Map<String, dynamic> toJson() => {
    'difficulty': difficulty.name,
    'leadOverrideMs': leadOverrideMs,
    'greatOverrideMs': greatOverrideMs,
    'goodOverrideMs': goodOverrideMs,
    'ringEnabled': ringEnabled,
    'judgingEnabled': judgingEnabled,
    'emojiEnabled': emojiEnabled,
    'scoringEnabled': scoringEnabled,
    'ringSize': ringSize,
    'ringColorIndex': ringColorIndex,
    'greatEmoji': greatEmoji,
    'goodEmoji': goodEmoji,
    'missEmoji': missEmoji,
    'performanceMode': performanceMode,
    'upperScrollStart': upperScrollStart,
    'lowerScrollStart': lowerScrollStart,
    'toneId': toneId,
  };

  factory PracticeSettings.fromJson(Map<String, dynamic> json) {
    final difficultyName = json['difficulty'] as String? ?? 'standard';
    final difficulty = PracticeDifficulty.values.firstWhere(
      (value) => value.name == difficultyName,
      orElse: () => PracticeDifficulty.standard,
    );
    return PracticeSettings(
      difficulty: difficulty,
      leadOverrideMs: (json['leadOverrideMs'] as num?)?.toInt() ?? 0,
      greatOverrideMs: (json['greatOverrideMs'] as num?)?.toInt() ?? 0,
      goodOverrideMs: (json['goodOverrideMs'] as num?)?.toInt() ?? 0,
      ringEnabled: json['ringEnabled'] as bool? ?? true,
      judgingEnabled: json['judgingEnabled'] as bool? ?? true,
      emojiEnabled: json['emojiEnabled'] as bool? ?? true,
      scoringEnabled: json['scoringEnabled'] as bool? ?? true,
      ringSize: (json['ringSize'] as num?)?.toDouble() ?? 14,
      ringColorIndex: (json['ringColorIndex'] as num?)?.toInt() ?? 0,
      greatEmoji: json['greatEmoji'] as String? ?? '🤩',
      goodEmoji: json['goodEmoji'] as String? ?? '🥴',
      missEmoji: json['missEmoji'] as String? ?? '😂',
      performanceMode: json['performanceMode'] as bool? ?? false,
      upperScrollStart: (json['upperScrollStart'] as num?)?.toInt() ?? -1,
      lowerScrollStart: (json['lowerScrollStart'] as num?)?.toInt() ?? -1,
      toneId: json['toneId'] as String? ?? 'kawai',
    );
  }

  String encode() => jsonEncode(toJson());
}

class PracticeSettingsStore {
  static const _key = 'whale_practice_settings_v1';

  Future<PracticeSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return const PracticeSettings();
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return const PracticeSettings();
      return PracticeSettings.fromJson(json);
    } catch (_) {
      return const PracticeSettings();
    }
  }

  Future<void> save(PracticeSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, settings.encode());
    } catch (_) {
      // Best effort; in-memory settings still apply.
    }
  }
}
