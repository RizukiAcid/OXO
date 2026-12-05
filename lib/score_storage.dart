import 'dart:convert';
import 'score_storage_stub.dart'
    if (dart.library.js_interop) 'score_storage_web.dart' as platform_storage;

class ScoreRecord {
  final int left;
  final int right;
  final int draw;

  const ScoreRecord({
    this.left = 0,
    this.right = 0,
    this.draw = 0,
  });

  bool get hasAnyScore => left > 0 || right > 0 || draw > 0;

  Map<String, int> toJson() => <String, int>{
        'left': left,
        'right': right,
        'draw': draw,
      };

  factory ScoreRecord.fromJson(Map<String, dynamic> json) {
    return ScoreRecord(
      left: (json['left'] as num?)?.toInt() ?? 0,
      right: (json['right'] as num?)?.toInt() ?? 0,
      draw: (json['draw'] as num?)?.toInt() ?? 0,
    );
  }
}

class ScoreStorage {
  static const String classicLocalBucket = 'oxo_scores_classic_local';
  static const String classicBotBucket = 'oxo_scores_classic_bot';
  static const String classicOnlineBucket = 'oxo_scores_classic_online';
  static const String ultimateLocalBucket = 'oxo_scores_ultimate_local';
  static const String ultimateBotBucket = 'oxo_scores_ultimate_bot';
  static const String ultimateOnlineBucket = 'oxo_scores_ultimate_online';

  static ScoreRecord load(String bucketKey) {
    final raw = platform_storage.readItem(bucketKey);
    if (raw == null || raw.isEmpty) {
      return const ScoreRecord();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ScoreRecord.fromJson(decoded);
      }
    } catch (_) {
      // Ignore malformed stored payloads and fall back to zeroed scores.
    }
    return const ScoreRecord();
  }

  static void save(String bucketKey, ScoreRecord record) {
    platform_storage.writeItem(bucketKey, jsonEncode(record.toJson()));
  }

  static void reset(String bucketKey) {
    platform_storage.removeItem(bucketKey);
  }

  static void clearInMemoryForTest() {
    platform_storage.clearAll();
  }
}
