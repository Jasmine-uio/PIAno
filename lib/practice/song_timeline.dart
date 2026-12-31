import 'package:material_ui/material_ui.dart';

import '../song/song.dart';

/// Mode-1 "sheet" area. MIDI has no notation data, so this draws a compact
/// piano-roll of the upcoming notes plus a playhead. MusicXML imports keep
/// their original XML in [Song.sheetXml] for a future staff renderer.
class SongTimeline extends StatelessWidget {
  const SongTimeline({
    super.key,
    required this.song,
    required this.currentMs,
    this.windowMs = 8000,
  });

  final Song song;
  final double currentMs;
  final int windowMs;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0x0DFFFFFF),
        border: Border.all(color: const Color(0x22F2CC8B)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Row(
              children: [
                const Icon(
                  Icons.view_timeline,
                  size: 15,
                  color: Color(0xFFE5B567),
                ),
                const SizedBox(width: 6),
                const Text(
                  '音符轨道',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: Color(0xFFEADDC7),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    song.hasSheet
                        ? 'MusicXML 谱面数据已保留 · 五线谱渲染待接入'
                        : 'MIDI 导入无五线谱 · 以音符轨道显示',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: Color(0xFF8E7C65),
                    ),
                  ),
                ),
                Text(
                  '${song.bpm.round()} BPM · ${song.totalUnits} 单元',
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: Color(0xFF9B8970),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(16),
              ),
              child: CustomPaint(
                painter: _TimelinePainter(
                  song: song,
                  currentMs: currentMs,
                  windowMs: windowMs,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  const _TimelinePainter({
    required this.song,
    required this.currentMs,
    required this.windowMs,
  });

  final Song song;
  final double currentMs;
  final int windowMs;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = const Color(0x14000000));

    final lowPitch = (song.minMidi - 2).clamp(0, 127);
    final highPitch = (song.maxMidi + 2).clamp(lowPitch + 1, 127);
    final pitchSpan = (highPitch - lowPitch).toDouble();
    final startMs = currentMs - windowMs * 0.12;
    final endMs = startMs + windowMs;

    // Horizontal pitch lanes.
    final lanePaint = Paint()
      ..color = const Color(0x0FFFFFFF)
      ..strokeWidth = 0.6;
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), lanePaint);
    }

    // Second grid + playhead.
    final playX = (currentMs - startMs) / windowMs * size.width;
    final secondPaint = Paint()
      ..color = const Color(0x10FFFFFF)
      ..strokeWidth = 0.6;
    for (var s = (startMs / 1000).floor(); s * 1000 <= endMs; s++) {
      final x = (s * 1000 - startMs) / windowMs * size.width;
      if (x < 0 || x > size.width) continue;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), secondPaint);
    }

    for (final note in song.notes) {
      if (note.endMs < startMs || note.startMs > endMs) continue;
      final x1 = (note.startMs - startMs) / windowMs * size.width;
      final x2 = (note.endMs - startMs) / windowMs * size.width;
      final y = size.height * (1 - (note.midi - lowPitch) / pitchSpan);
      final barHeight = (size.height / pitchSpan * 0.62)
          .clamp(3.0, 9.0)
          .toDouble();
      final isPast = note.startMs < currentMs;
      final paint = Paint()
        ..color = isPast ? const Color(0x66E5B567) : const Color(0xFFE5B567);
      final left = x1.clamp(0.0, size.width).toDouble();
      final right = x2.clamp(left, size.width).toDouble();
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTRB(left, y - barHeight / 2, right, y + barHeight / 2),
        const Radius.circular(2),
      );
      if (rrect.width >= 1.5) {
        canvas.drawRRect(rrect, paint);
      } else {
        canvas.drawCircle(Offset(left, y), barHeight / 2, paint);
      }
    }

    if (playX >= 0 && playX <= size.width) {
      canvas.drawLine(
        Offset(playX, 0),
        Offset(playX, size.height),
        Paint()
          ..color = const Color(0xCCEADDC7)
          ..strokeWidth = 1.2,
      );
      canvas.drawCircle(
        Offset(playX, size.height - 5),
        2.4,
        Paint()..color = const Color(0xFFEADDC7),
      );
    }

    // Labels for the current pitch range.
    final labelPainter = TextPainter(
      text: TextSpan(
        text: pitchName(song.maxMidi),
        style: const TextStyle(fontSize: 8, color: Color(0x88EADDC7)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    labelPainter.paint(canvas, const Offset(4, 3));
    final lowPainter = TextPainter(
      text: TextSpan(
        text: pitchName(song.minMidi),
        style: const TextStyle(fontSize: 8, color: Color(0x88EADDC7)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    lowPainter.paint(canvas, Offset(4, size.height - lowPainter.height - 3));
  }

  @override
  bool shouldRepaint(covariant _TimelinePainter oldDelegate) =>
      oldDelegate.currentMs != currentMs ||
      oldDelegate.song != song ||
      oldDelegate.windowMs != windowMs;
}
