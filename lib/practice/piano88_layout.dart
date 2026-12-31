import 'dart:ui';

/// The full 88-key range used by mode 3: A0 (21) .. C8 (108).
const int k88LowMidi = 21;
const int k88HighMidi = 108;
const int k88WhiteCount = 52;
const int kVisibleWhiteKeys = 15;
const int kMaxWhiteStart = k88WhiteCount - kVisibleWhiteKeys; // 37

const int kC3WhiteIndex = 16;
const int kC4WhiteIndex = 23;
const int kC5WhiteIndex = 30;
const int kC6WhiteIndex = 37;
const int kC8WhiteIndex = 51;

const Set<int> _blackSemitones = {1, 3, 6, 8, 10};

bool isBlackMidi(int midi) => _blackSemitones.contains(midi % 12);

final List<int> k88WhiteMidis = List.unmodifiable([
  for (var midi = k88LowMidi; midi <= k88HighMidi; midi++)
    if (!isBlackMidi(midi)) midi,
]);

final List<int> k88BlackMidis = List.unmodifiable([
  for (var midi = k88LowMidi; midi <= k88HighMidi; midi++)
    if (isBlackMidi(midi)) midi,
]);

/// White-key index 0..51. For a black key this is the white key to its left.
int whiteIndexForMidi(int midi) {
  if (!isBlackMidi(midi)) {
    return k88WhiteMidis.indexOf(midi);
  }
  for (var i = k88WhiteMidis.length - 1; i >= 0; i--) {
    if (k88WhiteMidis[i] < midi) return i;
  }
  return 0;
}

/// Geometry for a window of 15 white keys inside the 88-key range.
class PianoRowLayout {
  PianoRowLayout({
    required this.whiteStart,
    required this.size,
    this.whiteCount = kVisibleWhiteKeys,
  }) : assert(whiteStart >= 0 && whiteStart <= k88WhiteCount - whiteCount);

  final int whiteStart;
  final int whiteCount;
  final Size size;

  double get whiteWidth => size.width / whiteCount;
  double get blackWidth => whiteWidth * 0.62;
  double get blackHeight => size.height * 0.62;

  int get lastWhiteIndex => whiteStart + whiteCount - 1;

  List<int> get visibleWhiteMidis =>
      k88WhiteMidis.sublist(whiteStart, whiteStart + whiteCount);

  List<int> get visibleBlackMidis => [
    for (final midi in k88BlackMidis)
      if (whiteIndexForMidi(midi) >= whiteStart &&
          whiteIndexForMidi(midi) <= lastWhiteIndex - 1)
        midi,
  ];

  Rect whiteRectForIndex(int index) => Rect.fromLTWH(
    (index - whiteStart) * whiteWidth,
    0,
    whiteWidth,
    size.height,
  );

  Rect blackRect(int midi) {
    final leftWhite = whiteIndexForMidi(midi);
    final centerX = (leftWhite - whiteStart + 1) * whiteWidth;
    return Rect.fromLTWH(centerX - blackWidth / 2, 0, blackWidth, blackHeight);
  }

  bool isWhiteVisible(int midi) =>
      !isBlackMidi(midi) &&
      whiteIndexForMidi(midi) >= whiteStart &&
      whiteIndexForMidi(midi) <= lastWhiteIndex;

  bool isBlackVisible(int midi) =>
      isBlackMidi(midi) &&
      whiteIndexForMidi(midi) >= whiteStart &&
      whiteIndexForMidi(midi) <= lastWhiteIndex - 1;

  double? centerXForMidi(int midi) {
    if (isBlackMidi(midi)) {
      if (!isBlackVisible(midi)) return null;
      return (whiteIndexForMidi(midi) - whiteStart + 1) * whiteWidth;
    }
    if (!isWhiteVisible(midi)) return null;
    return (whiteIndexForMidi(midi) - whiteStart + 0.5) * whiteWidth;
  }

  Rect? keyRectForMidi(int midi) {
    if (isBlackMidi(midi)) {
      return isBlackVisible(midi) ? blackRect(midi) : null;
    }
    if (!isWhiteVisible(midi)) return null;
    return whiteRectForIndex(whiteIndexForMidi(midi));
  }

  int? hitTest(Offset position) {
    if (position.dx < 0 ||
        position.dy < 0 ||
        position.dx >= size.width ||
        position.dy >= size.height) {
      return null;
    }
    for (final midi in visibleBlackMidis) {
      if (blackRect(midi).contains(position)) return midi;
    }
    final localWhite = (position.dx / whiteWidth).floor().clamp(
      0,
      whiteCount - 1,
    );
    return k88WhiteMidis[whiteStart + localWhite];
  }

  double velocityFor(int midi, Offset position) {
    final height = isBlackMidi(midi) ? blackHeight : size.height;
    final ratio = (position.dy / height).clamp(0.0, 1.0);
    return 0.4 + 0.6 * ratio;
  }
}
