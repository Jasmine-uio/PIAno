import 'package:flutter_test/flutter_test.dart';
import 'package:piano_app/recording.dart';

void main() {
  group('Recording', () {
    test('round-trips note and sustain events through JSON', () {
      const original = Recording(
        durationMs: 2500,
        initialSustain: true,
        events: [
          RecordedEvent(
            timeMs: 0,
            kind: PianoEventKind.noteOn,
            midi: 60,
            velocity: 0.9,
          ),
          RecordedEvent(timeMs: 100, kind: PianoEventKind.sustainOff),
          RecordedEvent(timeMs: 500, kind: PianoEventKind.noteOff, midi: 60),
          RecordedEvent(
            timeMs: 600,
            kind: PianoEventKind.noteOn,
            midi: 64,
            velocity: 0.7,
          ),
          RecordedEvent(timeMs: 1200, kind: PianoEventKind.noteOff, midi: 64),
          RecordedEvent(timeMs: 1300, kind: PianoEventKind.sustainOn),
        ],
      );

      final decoded = Recording.decode(original.encode());
      expect(decoded, isNotNull);
      expect(decoded!.durationMs, 2500);
      expect(decoded.initialSustain, isTrue);
      expect(decoded.events.length, original.events.length);
      expect(decoded.events.first.kind, PianoEventKind.noteOn);
      expect(decoded.events.first.midi, 60);
      expect(decoded.events.first.velocity, closeTo(0.9, 1e-9));
      expect(decoded.events[1].kind, PianoEventKind.sustainOff);
      expect(decoded.events.last.kind, PianoEventKind.sustainOn);
    });

    test('rejects malformed JSON and invalid event kinds', () {
      expect(Recording.decode('not json'), isNull);
      expect(Recording.decode('{"durationMs": 10, "events": "nope"}'), isNull);
      const recording = Recording(
        durationMs: 0,
        initialSustain: false,
        events: [],
      );
      expect(recording.isEmpty, isTrue);
      final decoded = Recording.decode(
        '{"durationMs":0,"initialSustain":false,"events":[]}',
      );
      expect(decoded, isNotNull);
      expect(decoded!.isEmpty, isTrue);
      expect(decoded.initialSustain, isFalse);
    });
  });
}
