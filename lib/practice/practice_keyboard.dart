import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'piano88_layout.dart';

class RingPrompt {
  const RingPrompt({required this.midi, required this.progress});

  final int midi;

  /// 0 = ring just appeared (largest), 1 = ring aligned with centre dot.
  final double progress;
}

class JudgmentFlash {
  const JudgmentFlash({
    required this.midi,
    required this.color,
    required this.progress,
  });

  final int midi;
  final Color color;

  /// 0..1 fade-out.
  final double progress;
}

class EmojiPop {
  const EmojiPop({
    required this.midi,
    required this.emoji,
    required this.progress,
  });

  final int midi;
  final String emoji;

  /// 0..1 lifetime.
  final double progress;
}

/// One scrollable/fixed row of 15 white keys + the black keys between them.
/// It also paints the practice rings, judgment flashes and emoji feedback.
class PracticeKeyboardRow extends StatefulWidget {
  const PracticeKeyboardRow({
    super.key,
    required this.whiteStart,
    required this.onNoteOn,
    required this.onNoteOff,
    this.rings = const <RingPrompt>[],
    this.flashes = const <JudgmentFlash>[],
    this.emojis = const <EmojiPop>[],
    this.ringColor = const Color(0xFFD9BE92),
    this.ringSize = 14,
    this.externalActive = const <int>{},
    this.visibleWhiteKeys = kVisibleWhiteKeys,
  });

  final int whiteStart;
  final void Function(int midi, double velocity) onNoteOn;
  final void Function(int midi) onNoteOff;
  final List<RingPrompt> rings;
  final List<JudgmentFlash> flashes;
  final List<EmojiPop> emojis;
  final Color ringColor;

  /// Maximum outer radius of the timing ring, in logical pixels.
  final double ringSize;

  /// Keys sounding during free-play recording playback (not physically held).
  final Set<int> externalActive;

  /// How many white keys this row shows. Practice rows use 15 (2 octaves);
  /// the read-only song-test page widens it up to 26 so even a full 88-key
  /// song can be shown in two rows without hiding middle notes.
  final int visibleWhiteKeys;

  @override
  State<PracticeKeyboardRow> createState() => _PracticeKeyboardRowState();
}

class _PracticeKeyboardRowState extends State<PracticeKeyboardRow> {
  final Map<int, int> _pointerNote = {};
  final Map<int, int> _heldCount = {};
  Size _size = Size.zero;

  PianoRowLayout _layout() => PianoRowLayout(
    whiteStart: widget.whiteStart,
    whiteCount: widget.visibleWhiteKeys,
    size: _size,
  );

  void _increment(int midi, double velocity) {
    final wasHeld = (_heldCount[midi] ?? 0) > 0;
    _heldCount[midi] = (_heldCount[midi] ?? 0) + 1;
    if (!wasHeld) widget.onNoteOn(midi, velocity);
    setState(() {});
  }

  void _decrement(int midi) {
    final count = _heldCount[midi] ?? 0;
    if (count <= 0) return;
    if (count == 1) {
      _heldCount.remove(midi);
      widget.onNoteOff(midi);
    } else {
      _heldCount[midi] = count - 1;
    }
    setState(() {});
  }

  void _press(int pointer, int midi, Offset local) {
    _pointerNote[pointer] = midi;
    _increment(midi, _layout().velocityFor(midi, local));
  }

  void _releasePointer(int pointer) {
    final midi = _pointerNote.remove(pointer);
    if (midi != null) _decrement(midi);
  }

  void _handleDown(PointerDownEvent event) {
    if (_size.isEmpty) return;
    final midi = _layout().hitTest(event.localPosition);
    if (midi == null) return;
    _press(event.pointer, midi, event.localPosition);
  }

  void _handleMove(PointerMoveEvent event) {
    if (_size.isEmpty) return;
    final oldMidi = _pointerNote[event.pointer];
    if (oldMidi == null) return;
    final newMidi = _layout().hitTest(event.localPosition);
    if (newMidi == oldMidi) return;
    _pointerNote.remove(event.pointer);
    _decrement(oldMidi);
    if (newMidi != null) _press(event.pointer, newMidi, event.localPosition);
  }

  void _handleEnd(PointerEvent event) => _releasePointer(event.pointer);

  @override
  void didUpdateWidget(covariant PracticeKeyboardRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.whiteStart != widget.whiteStart) {
      final notes = _heldCount.keys.toList(growable: false);
      _pointerNote.clear();
      _heldCount.clear();
      for (final midi in notes) {
        widget.onNoteOff(midi);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = Size(constraints.maxWidth, constraints.maxHeight);
        final layout = _layout();
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _handleDown,
          onPointerMove: _handleMove,
          onPointerUp: _handleEnd,
          onPointerCancel: _handleEnd,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: CustomPaint(
              size: _size,
              painter: _PracticeKeyboardPainter(
                layout: layout,
                active: {..._heldCount.keys, ...widget.externalActive},
                rings: widget.rings,
                flashes: widget.flashes,
                emojis: widget.emojis,
                ringColor: widget.ringColor,
                ringSize: widget.ringSize,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PracticeKeyboardPainter extends CustomPainter {
  _PracticeKeyboardPainter({
    required this.layout,
    required this.active,
    required this.rings,
    required this.flashes,
    required this.emojis,
    required this.ringColor,
    required this.ringSize,
  });

  final PianoRowLayout layout;
  final Set<int> active;
  final List<RingPrompt> rings;
  final List<JudgmentFlash> flashes;
  final List<EmojiPop> emojis;
  final Color ringColor;
  final double ringSize;

  static const _ivoryTop = Color(0xFFFDF8ED);
  static const _ivoryBottom = Color(0xFFE7DAC3);
  static const _ivoryActiveTop = Color(0xFFFFE9BC);
  static const _ivoryActiveBottom = Color(0xFFF0B85C);
  static const _ebonyTop = Color(0xFF443E37);
  static const _ebonyBottom = Color(0xFF100E0C);
  static const _ebonyActiveTop = Color(0xFFF1C472);
  static const _ebonyActiveBottom = Color(0xFFA8681C);
  static const _ink = Color(0xFF7C6C58);

  @override
  void paint(Canvas canvas, Size size) {
    final board = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(16),
    );
    canvas.save();
    canvas.clipRRect(board);

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A211B), Color(0xFF120F0D)],
        ).createShader(Offset.zero & size),
    );

    for (final midi in layout.visibleWhiteMidis) {
      _paintWhiteKey(canvas, midi);
    }
    for (final midi in layout.visibleBlackMidis) {
      _paintBlackKey(canvas, midi);
    }

    // Timing rings.
    for (final ring in rings) {
      final rect = layout.keyRectForMidi(ring.midi);
      if (rect == null) continue;
      final cx = layout.centerXForMidi(ring.midi)!;
      final cy = isBlackMidi(ring.midi)
          ? layout.blackHeight * 0.44
          : size.height * 0.40;
      final p = ring.progress.clamp(0.0, 1.0);
      final dotR = 3.2;
      final outer = dotR + (ringSize - dotR) * (1 - p);
      final alpha = 0.35 + 0.55 * p;
      final center = Offset(cx, cy);
      canvas.drawCircle(
        center,
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = ringColor.withValues(alpha: alpha),
      );
      canvas.drawCircle(
        center,
        dotR,
        Paint()..color = ringColor.withValues(alpha: 0.9),
      );
    }

    // Judgment ring colour flashes.
    for (final flash in flashes) {
      final rect = layout.keyRectForMidi(flash.midi);
      if (rect == null) continue;
      final cx = layout.centerXForMidi(flash.midi)!;
      final cy = isBlackMidi(flash.midi)
          ? layout.blackHeight * 0.44
          : size.height * 0.40;
      final p = flash.progress.clamp(0.0, 1.0);
      final radius = ringSize * (0.85 + 0.25 * p);
      canvas.drawCircle(
        Offset(cx, cy),
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..color = flash.color.withValues(alpha: 1 - p),
      );
    }

    // Emoji pops.
    for (final pop in emojis) {
      final rect = layout.keyRectForMidi(pop.midi);
      if (rect == null) continue;
      final cx = layout.centerXForMidi(pop.midi)!;
      final t = pop.progress.clamp(0.0, 1.0);
      final baseTop = isBlackMidi(pop.midi)
          ? layout.blackHeight * 0.12
          : size.height * 0.12;
      final dy = -6 - 16 * math.sin(math.pi * t) + 28 * t;
      final alpha = t < 0.65 ? 1.0 : ((1 - t) / 0.35).clamp(0.0, 1.0);
      final painter = TextPainter(
        text: TextSpan(
          text: pop.emoji,
          style: TextStyle(
            fontSize: 24,
            color: Color.fromRGBO(255, 255, 255, alpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(cx - painter.width / 2, baseTop + dy - painter.height / 2),
      );
    }

    canvas.restore();

    canvas.drawRRect(
      board.deflate(0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x33F2CC8B),
    );
  }

  void _paintWhiteKey(Canvas canvas, int midi) {
    final rect = layout.whiteRectForIndex(whiteIndexForMidi(midi)).deflate(0.7);
    final isActive = active.contains(midi);
    final rrect = RRect.fromRectAndCorners(
      rect,
      topLeft: const Radius.circular(5),
      topRight: const Radius.circular(5),
      bottomLeft: const Radius.circular(8),
      bottomRight: const Radius.circular(8),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isActive
              ? const [_ivoryActiveTop, _ivoryActiveBottom]
              : const [_ivoryTop, _ivoryBottom],
        ).createShader(rect),
    );
    if (isActive) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFFD29232),
      );
    }
    if (midi % 12 == 0) {
      final painter = TextPainter(
        text: TextSpan(
          text: noteLabel(midi),
          style: TextStyle(
            color: isActive ? const Color(0xFF6B4A16) : _ink,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(
          rect.center.dx - painter.width / 2,
          rect.bottom - painter.height - 9,
        ),
      );
    }
  }

  void _paintBlackKey(Canvas canvas, int midi) {
    final rect = layout.blackRect(midi);
    final isActive = active.contains(midi);
    final rrect = RRect.fromRectAndCorners(
      rect,
      topLeft: const Radius.circular(2.5),
      topRight: const Radius.circular(2.5),
      bottomLeft: const Radius.circular(6),
      bottomRight: const Radius.circular(6),
    );
    canvas.drawShadow(
      Path()..addRRect(rrect),
      const Color(0xCC000000),
      3.5,
      false,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isActive
              ? const [_ebonyActiveTop, _ebonyActiveBottom]
              : const [_ebonyTop, _ebonyBottom],
          stops: const [0.0, 0.82],
        ).createShader(rect),
    );
    final highlight = Rect.fromLTWH(
      rect.left + 2.5,
      rect.top + 2,
      math.max(0, rect.width - 5),
      1.4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(highlight, const Radius.circular(1)),
      Paint()
        ..color = isActive ? const Color(0x80FFF0C8) : const Color(0x26FFFFFF),
    );
    if (isActive) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = const Color(0xFFFFE0A3),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PracticeKeyboardPainter oldDelegate) => true;
}

String noteLabel(int midi) {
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
