import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:piano_app/piano_layout.dart';
import 'package:piano_app/piano_tone.dart';

void main() {
  group('note names and assets', () {
    test('maps MIDI numbers to piano names', () {
      expect(noteName(60), 'C4');
      expect(noteName(61), 'C#4');
      expect(noteName(48), 'C3');
      expect(noteName(84), 'C6');
    });

    test('maps MIDI numbers to tone asset folders', () {
      expect(noteFileName(60), 'c4.wav');
      expect(noteFileName(61), 'cs4.wav');
      expect(noteFileName(48), 'c3.wav');
      expect(noteFileName(84), 'c6.wav');
      expect(toneById('kawai').assetFor(60), 'sounds/kawai/c4.wav');
      expect(toneById('steinway').assetFor(61), 'sounds/steinway/cs4.wav');
      expect(kPianoTones.map((tone) => tone.id).toList(), [
        'kawai',
        'steinway',
        'knight',
        'fm',
      ]);
    });
  });

  group('PianoLayout', () {
    final layout = PianoLayout(baseMidi: 60, size: const Size(300, 240));

    test('has 15 white and 10 black keys in two octaves', () {
      expect(layout.whiteMidis.length, 15);
      expect(layout.blackMidis.length, 10);
      expect(layout.whiteMidis.first, 60);
      expect(layout.whiteMidis.last, 84);
    });

    test('black keys take priority where they overlap white keys', () {
      // C#4 sits on the boundary between C4 and D4, at x = 20.
      expect(layout.hitTest(const Offset(20, 50)), 61);
      // Same x but below the black key: that is D4's lower white area.
      expect(layout.hitTest(const Offset(20, 200)), 62);
    });

    test('top row of white keys hits the expected note', () {
      expect(layout.hitTest(const Offset(5, 10)), 60);
      expect(layout.hitTest(const Offset(30, 10)), 62);
      expect(layout.hitTest(const Offset(25, 10)), 61);
      expect(layout.hitTest(const Offset(299, 239)), 84);
    });

    test('outside the keyboard returns null', () {
      expect(layout.hitTest(const Offset(-1, 10)), isNull);
      expect(layout.hitTest(const Offset(10, -1)), isNull);
      expect(layout.hitTest(const Offset(300, 10)), isNull);
      expect(layout.hitTest(const Offset(10, 240)), isNull);
    });

    test('velocity grows from top to bottom of a key', () {
      final soft = layout.velocityFor(60, const Offset(10, 0));
      final loud = layout.velocityFor(60, const Offset(10, 240));
      expect(soft, closeTo(0.4, 1e-9));
      expect(loud, closeTo(1.0, 1e-9));
      expect(loud, greaterThan(soft));
    });

    test('a black key is centred on its neighbouring white boundary', () {
      final rect = layout.blackRect(61);
      expect(rect.center.dx, closeTo(layout.whiteWidth, 1e-9));
      expect(rect.top, 0);
      expect(rect.height, closeTo(layout.blackHeight, 1e-9));
    });
  });
}
