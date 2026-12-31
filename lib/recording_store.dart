import 'package:shared_preferences/shared_preferences.dart';

import 'recording.dart';

/// Persists the latest performance so it survives an app restart.
class RecordingStore {
  static const _key = 'whale_piano_recording_v1';

  Future<Recording?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return null;
      return Recording.decode(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(Recording recording) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, recording.encode());
    } catch (_) {
      // Persistence is best-effort; the in-memory recording remains usable.
    }
  }
}
