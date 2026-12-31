/// Persistent library of imported songs backed by SharedPreferences.
///
/// The whole library lives in one JSON document under [SongStore.storageKey]:
///
/// ```json
/// {"version": 1, "songs": [ <Song.toJson()>, ... ]}
/// ```
///
/// Reading is tolerant: corrupt JSON yields an empty list, unknown shapes are
/// ignored, and individual broken entries are skipped. Writing is best-effort
/// (failures are swallowed, like [RecordingStore]) so a storage problem never
/// blocks playback of the in-memory song.
///
/// Ordering: the most recently saved song is first. Saving an existing id
/// replaces that entry and moves it to the front.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'song.dart';

class SongStore {
  const SongStore({this.storageKey = defaultStorageKey});

  /// SharedPreferences key holding the library document.
  static const String defaultStorageKey = 'whale_songs_v1';

  /// Version written into the library document.
  static const int formatVersion = 1;

  final String storageKey;

  /// All stored songs, most recently saved first. Never throws.
  Future<List<Song>> loadAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.trim().isEmpty) return const <Song>[];
      final decoded = jsonDecode(raw);
      final List<dynamic> entries;
      if (decoded is List) {
        entries = decoded;
      } else if (decoded is Map && decoded['songs'] is List) {
        entries = decoded['songs'] as List;
      } else {
        return const <Song>[];
      }
      final songs = <Song>[];
      final seenIds = <String>{};
      for (final entry in entries) {
        if (entry is! Map) continue;
        try {
          final song = Song.fromJson(Map<String, dynamic>.from(entry));
          if (song.id.isEmpty || !seenIds.add(song.id)) continue;
          songs.add(song);
        } catch (_) {
          // One corrupt entry must not hide the rest of the library.
        }
      }
      return songs;
    } catch (_) {
      return const <Song>[];
    }
  }

  /// Inserts [song] at the front of the library, replacing any entry with the
  /// same id. Never throws.
  Future<void> save(Song song) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await loadAll();
      final updated = <Song>[
        song,
        for (final item in existing)
          if (item.id != song.id) item,
      ];
      await prefs.setString(storageKey, _encode(updated));
    } catch (_) {
      // Best-effort persistence; the caller keeps its in-memory copy.
    }
  }

  /// Removes the song with [id]; a missing id is a no-op. Never throws.
  Future<void> delete(String id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = await loadAll();
      final updated = <Song>[
        for (final item in existing)
          if (item.id != id) item,
      ];
      if (updated.length == existing.length) return;
      await prefs.setString(storageKey, _encode(updated));
    } catch (_) {
      // Best-effort persistence.
    }
  }

  /// Removes the whole library document. Never throws.
  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKey);
    } catch (_) {
      // Best-effort persistence.
    }
  }

  static String _encode(List<Song> songs) => jsonEncode(<String, dynamic>{
    'version': formatVersion,
    'songs': <Map<String, dynamic>>[for (final song in songs) song.toJson()],
  });
}
