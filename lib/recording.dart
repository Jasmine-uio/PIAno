import 'dart:convert';

enum PianoEventKind { noteOn, noteOff, sustainOn, sustainOff }

class RecordedEvent {
  const RecordedEvent({
    required this.timeMs,
    required this.kind,
    this.midi,
    this.velocity = 0.0,
  });

  final int timeMs;
  final PianoEventKind kind;
  final int? midi;
  final double velocity;

  bool get isNote =>
      kind == PianoEventKind.noteOn || kind == PianoEventKind.noteOff;

  Map<String, dynamic> toJson() {
    final key = switch (kind) {
      PianoEventKind.noteOn => 'on',
      PianoEventKind.noteOff => 'off',
      PianoEventKind.sustainOn => 'son',
      PianoEventKind.sustainOff => 'soff',
    };
    return {
      't': timeMs,
      'k': key,
      if (midi != null) 'm': midi,
      if (kind == PianoEventKind.noteOn)
        'v': double.parse(velocity.toStringAsFixed(3)),
    };
  }

  static RecordedEvent? fromJson(dynamic json) {
    if (json is! Map) return null;
    final time = json['t'];
    final key = json['k'];
    if (time is! int || time < 0 || key is! String) return null;
    switch (key) {
      case 'on':
        final midi = json['m'];
        if (midi is! int) return null;
        final velocity = json['v'];
        return RecordedEvent(
          timeMs: time,
          kind: PianoEventKind.noteOn,
          midi: midi,
          velocity: velocity is num ? velocity.toDouble() : 0.8,
        );
      case 'off':
        final midi = json['m'];
        if (midi is! int) return null;
        return RecordedEvent(
          timeMs: time,
          kind: PianoEventKind.noteOff,
          midi: midi,
        );
      case 'son':
        return RecordedEvent(timeMs: time, kind: PianoEventKind.sustainOn);
      case 'soff':
        return RecordedEvent(timeMs: time, kind: PianoEventKind.sustainOff);
      default:
        return null;
    }
  }
}

/// A performance captured as note/sustain events, not microphone audio.
class Recording {
  const Recording({
    required this.events,
    required this.durationMs,
    required this.initialSustain,
  });

  final List<RecordedEvent> events;
  final int durationMs;
  final bool initialSustain;

  bool get isEmpty => events.isEmpty;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'durationMs': durationMs,
    'initialSustain': initialSustain,
    'events': events.map((event) => event.toJson()).toList(growable: false),
  };

  String encode() => jsonEncode(toJson());

  static Recording? decode(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      final duration = json['durationMs'];
      final initialSustain = json['initialSustain'];
      final rawEvents = json['events'];
      if (duration is! int || duration < 0 || rawEvents is! List) return null;
      final events = <RecordedEvent>[];
      for (final item in rawEvents) {
        final event = RecordedEvent.fromJson(item);
        if (event != null) events.add(event);
      }
      return Recording(
        events: List.unmodifiable(events),
        durationMs: duration,
        initialSustain: initialSustain is bool ? initialSustain : true,
      );
    } catch (_) {
      return null;
    }
  }
}
