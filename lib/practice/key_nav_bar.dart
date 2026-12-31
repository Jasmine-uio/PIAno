import 'package:material_ui/material_ui.dart';

import 'piano88_layout.dart';

/// A thin, semi-transparent 88-key navigation strip for one keyboard row.
///
/// The 52 white keys are represented as tiny ticks; the 15-key viewport is a
/// highlighted window. Drag or tap the strip to move the window, or use the
/// octave / reset buttons. Fingers on the actual keyboard never scroll it.
class KeyNavBar extends StatelessWidget {
  const KeyNavBar({
    super.key,
    required this.whiteStart,
    required this.onChanged,
    required this.onReset,
    this.noteMidis = const <int>[],
    this.label = '',
    this.height = 28,
  });

  final int whiteStart;
  final ValueChanged<int> onChanged;
  final VoidCallback onReset;
  final List<int> noteMidis;
  final String label;
  final double height;

  void _jump(double dx, double width) {
    final target = ((dx / width) * k88WhiteCount - kVisibleWhiteKeys / 2)
        .round()
        .clamp(0, kMaxWhiteStart);
    onChanged(target);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          if (label.isNotEmpty)
            SizedBox(
              width: 26,
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                  color: Color(0xFF9B8970),
                ),
              ),
            ),
          _NavButton(
            icon: Icons.remove,
            onTap: () => onChanged((whiteStart - 7).clamp(0, kMaxWhiteStart)),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) =>
                      _jump(details.localPosition.dx, width),
                  onHorizontalDragUpdate: (details) =>
                      _jump(details.localPosition.dx, width),
                  child: CustomPaint(
                    size: Size(width, height),
                    painter: _NavPainter(
                      whiteStart: whiteStart,
                      noteMidis: noteMidis,
                    ),
                  ),
                );
              },
            ),
          ),
          _NavButton(
            icon: Icons.add,
            onTap: () => onChanged((whiteStart + 7).clamp(0, kMaxWhiteStart)),
          ),
          _NavButton(icon: Icons.refresh, onTap: onReset, size: 22),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.onTap, this.size = 20});

  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size + 4,
        height: 26,
        child: Icon(icon, size: 12, color: const Color(0xFFCDBBA0)),
      ),
    );
  }
}

class _NavPainter extends CustomPainter {
  const _NavPainter({required this.whiteStart, required this.noteMidis});

  final int whiteStart;
  final List<int> noteMidis;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(7),
    );
    canvas.drawRRect(bar, Paint()..color = const Color(0x331D1712));
    canvas.drawRRect(
      bar,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0x33FFFFFF),
    );

    // 52 white-key ticks; the 36 black keys are indicated by short darker ticks.
    for (var i = 0; i < k88WhiteCount; i++) {
      final x = (i + 0.5) * size.width / k88WhiteCount;
      canvas.drawLine(
        Offset(x, size.height * 0.16),
        Offset(x, size.height * 0.48),
        Paint()
          ..strokeWidth = i % 7 == 2 ? 1.1 : 0.6
          ..color = i % 7 == 2
              ? const Color(0x99D9BE92)
              : const Color(0x44FFFFFF),
      );
      if (i < k88WhiteCount - 1) {
        final midiAtBoundary = k88WhiteMidis[i];
        if (midiAtBoundary % 12 == 0 ||
            midiAtBoundary % 12 == 2 ||
            midiAtBoundary % 12 == 4 ||
            midiAtBoundary % 12 == 5 ||
            midiAtBoundary % 12 == 7 ||
            midiAtBoundary % 12 == 9 ||
            midiAtBoundary % 12 == 11) {
          final next = k88WhiteMidis[i + 1];
          if (next - midiAtBoundary == 2) {
            final bx = (i + 1) * size.width / k88WhiteCount;
            canvas.drawLine(
              Offset(bx, size.height * 0.14),
              Offset(bx, size.height * 0.42),
              Paint()
                ..strokeWidth = 1.6
                ..color = const Color(0x66FFFFFF),
            );
          }
        }
      }
    }

    // Tiny dots mark where this song's notes lie.
    final seen = <int>{};
    for (final midi in noteMidis) {
      final wi = whiteIndexForMidi(midi);
      if (!seen.add(wi)) continue;
      final x = (wi + 0.5) * size.width / k88WhiteCount;
      canvas.drawCircle(
        Offset(x, size.height * 0.56),
        1.4,
        Paint()..color = const Color(0xCCE5B567),
      );
    }

    // Viewport window.
    final left = whiteStart / k88WhiteCount * size.width;
    final right = (whiteStart + kVisibleWhiteKeys) / k88WhiteCount * size.width;
    final window = RRect.fromRectAndRadius(
      Rect.fromLTRB(left + 1, 1, right - 1, size.height - 1),
      const Radius.circular(6),
    );
    canvas.drawRRect(window, Paint()..color = const Color(0x33E5B567));
    canvas.drawRRect(
      window,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFE5B567),
    );

    // Octave labels: A0 at the far left, then C1..C8. The C positions are the
    // octave boundaries of the 88-key keyboard, so a glance at the strip tells
    // you which register is under the highlighted window.
    const octaveLabels = <(int, String)>[
      (0, 'A0'),
      (2, 'C1'),
      (9, 'C2'),
      (16, 'C3'),
      (23, 'C4'),
      (30, 'C5'),
      (37, 'C6'),
      (44, 'C7'),
      (51, 'C8'),
    ];
    final viewEnd = whiteStart + kVisibleWhiteKeys;
    for (final (whiteIndex, label) in octaveLabels) {
      final x = (whiteIndex + 0.5) * size.width / k88WhiteCount;
      final inView = whiteIndex >= whiteStart && whiteIndex <= viewEnd;
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: 7.0,
            fontWeight: inView ? FontWeight.w800 : FontWeight.w600,
            letterSpacing: -0.2,
            color: inView ? const Color(0xFFFFDFA0) : const Color(0x99D9BE92),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final left = (x - painter.width / 2).clamp(
        1.0,
        size.width - painter.width - 1.0,
      );
      painter.paint(canvas, Offset(left, size.height - painter.height - 1.0));
    }
  }

  @override
  bool shouldRepaint(covariant _NavPainter oldDelegate) =>
      oldDelegate.whiteStart != whiteStart ||
      oldDelegate.noteMidis != noteMidis;
}
