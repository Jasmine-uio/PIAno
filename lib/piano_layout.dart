import 'dart:ui';

/// Lowest / highest MIDI notes covered by the bundled Kawai samples.
const int kLowestMidi = 48; // C3
const int kHighestMidi = 84; // C6

/// A keyboard screen shows two octaves, from C to C.
const int kKeyboardSpan = 24;

/// Allowed base notes for the two-octave window: C3 .. C4.
const int kMinBaseMidi = 48;
const int kMaxBaseMidi = 60;

const Set<int> _blackSemitones = {1, 3, 6, 8, 10};

bool isBlackKey(int midi) => _blackSemitones.contains(midi % 12);

String noteName(int midi) {
  const names = [
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];
  return '${names[midi % 12]}${midi ~/ 12 - 1}';
}

/// Geometry of the two-octave keyboard. Pure Dart so it is easy to test.
class PianoLayout {
  PianoLayout({required this.baseMidi, required this.size})
    : assert(baseMidi % 12 == 0, 'baseMidi must be a C'),
      assert(baseMidi >= kMinBaseMidi && baseMidi <= kMaxBaseMidi);

  final int baseMidi;
  final Size size;

  late final List<int> whiteMidis = List.unmodifiable([
    for (var m = baseMidi; m <= baseMidi + kKeyboardSpan; m++)
      if (!isBlackKey(m)) m,
  ]);

  late final List<int> blackMidis = List.unmodifiable([
    for (var m = baseMidi; m <= baseMidi + kKeyboardSpan; m++)
      if (isBlackKey(m)) m,
  ]);

  int get whiteCount => whiteMidis.length;
  double get whiteWidth => size.width / whiteCount;
  double get blackWidth => whiteWidth * 0.62;
  double get blackHeight => size.height * 0.62;

  int whiteIndex(int midi) => whiteMidis.indexOf(midi);

  Rect whiteRect(int midi) {
    final index = whiteIndex(midi);
    return Rect.fromLTWH(index * whiteWidth, 0, whiteWidth, size.height);
  }

  /// A black key is centred on the boundary between its two white neighbours.
  Rect blackRect(int midi) {
    var lastWhiteBefore = -1;
    for (var i = 0; i < whiteMidis.length; i++) {
      if (whiteMidis[i] < midi) {
        lastWhiteBefore = i;
      } else {
        break;
      }
    }
    final centerX = (lastWhiteBefore + 1) * whiteWidth;
    return Rect.fromLTWH(centerX - blackWidth / 2, 0, blackWidth, blackHeight);
  }

  Rect rectFor(int midi) =>
      isBlackKey(midi) ? blackRect(midi) : whiteRect(midi);

  /// Returns the key under [position]. Black keys win because they sit on top.
  int? hitTest(Offset position) {
    if (position.dx < 0 ||
        position.dy < 0 ||
        position.dx >= size.width ||
        position.dy >= size.height) {
      return null;
    }
    for (final midi in blackMidis) {
      if (blackRect(midi).contains(position)) {
        return midi;
      }
    }
    final index = (position.dx / whiteWidth).floor().clamp(
      0,
      whiteMidis.length - 1,
    );
    return whiteMidis[index];
  }

  /// Lower on a key means a harder strike: 0.4 (top) .. 1.0 (bottom).
  double velocityFor(int midi, Offset position) {
    final height = isBlackKey(midi) ? blackHeight : size.height;
    final ratio = (position.dy / height).clamp(0.0, 1.0);
    return 0.4 + 0.6 * ratio;
  }
}
