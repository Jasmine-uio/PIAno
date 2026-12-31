import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'piano_layout.dart';

/// Two-octave keyboard drawn with a CustomPainter and driven by a single
/// [Listener], so every finger keeps its own note mapping (polyphonic chords).
class PianoKeyboard extends StatefulWidget {
  const PianoKeyboard({
    super.key,
    required this.baseMidi,
    required this.onNoteOn,
    required this.onNoteOff,
    this.externalActive = const <int>{},
  });

  final int baseMidi;
  final void Function(int midi, double velocity) onNoteOn;
  final void Function(int midi) onNoteOff;

  /// Keys currently sounding during playback (not physically held).
  final Set<int> externalActive;

  @override
  State<PianoKeyboard> createState() => _PianoKeyboardState();
}

class _PianoKeyboardState extends State<PianoKeyboard> {
  final Map<int, int> _pointerNote = {};
  final Map<int, int> _heldCount = {};
  Size _size = Size.zero;

  PianoLayout _layout() => PianoLayout(baseMidi: widget.baseMidi, size: _size);

  void _increment(int midi, double velocity) {
    final wasHeld = (_heldCount[midi] ?? 0) > 0;
    _heldCount[midi] = (_heldCount[midi] ?? 0) + 1;
    if (!wasHeld) {
      widget.onNoteOn(midi, velocity);
    }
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
    if (midi != null) {
      _decrement(midi);
    }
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

    // Sliding off one key and onto another: release the old, strike the new.
    _pointerNote.remove(event.pointer);
    _decrement(oldMidi);
    if (newMidi != null) {
      _press(event.pointer, newMidi, event.localPosition);
    }
  }

  void _handleEnd(PointerEvent event) {
    _releasePointer(event.pointer);
  }

  @override
  void didUpdateWidget(covariant PianoKeyboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.baseMidi != widget.baseMidi) {
      // Octave changed under the fingers: let go of everything cleanly.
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
            borderRadius: BorderRadius.circular(20),
            child: CustomPaint(
              size: _size,
              painter: _KeyboardPainter(
                layout: layout,
                active: {..._heldCount.keys, ...widget.externalActive},
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KeyboardPainter extends CustomPainter {
  const _KeyboardPainter({required this.layout, required this.active});

  final PianoLayout layout;
  final Set<int> active;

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
      const Radius.circular(20),
    );

    canvas.save();
    canvas.clipRRect(board);

    // Dark bed behind the keys; the gaps between keys reveal it.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A211B), Color(0xFF120F0D)],
        ).createShader(Offset.zero & size),
    );

    for (final midi in layout.whiteMidis) {
      _paintWhiteKey(canvas, midi);
    }
    for (final midi in layout.blackMidis) {
      _paintBlackKey(canvas, midi);
    }

    canvas.restore();

    // A fine brass rim catches the light around the whole keyboard.
    canvas.drawRRect(
      board.deflate(0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0x33F2CC8B),
    );
  }

  void _paintWhiteKey(Canvas canvas, int midi) {
    final rect = layout.whiteRect(midi).deflate(0.7);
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

    // Label the C keys so the octave is easy to read.
    if (midi % 12 == 0) {
      final label = noteName(midi);
      final painter = TextPainter(
        text: TextSpan(
          text: label,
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

    final shadowPath = Path()..addRRect(rrect);
    canvas.drawShadow(shadowPath, const Color(0xCC000000), 3.5, false);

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

    // A narrow highlight along the top edge gives the ebonies some depth.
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
  bool shouldRepaint(covariant _KeyboardPainter oldDelegate) {
    return oldDelegate.layout.baseMidi != layout.baseMidi ||
        oldDelegate.layout.size != layout.size ||
        !setEquals(oldDelegate.active, active);
  }
}
