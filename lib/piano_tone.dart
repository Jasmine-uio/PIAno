/// A selectable piano timbre and its attribution notes.
class PianoTone {
  const PianoTone({
    required this.id,
    required this.name,
    required this.shortName,
    required this.subtitle,
    required this.tagline,
    required this.note,
    required this.source,
    required this.license,
  });

  /// Also the asset folder under assets/sounds/.
  final String id;
  final String name;
  final String shortName;
  final String subtitle;
  final String tagline;

  /// Short note shown in the app (full details live in docs/TONES.md).
  final String note;
  final String source;
  final String license;

  String assetFor(int midi) => 'sounds/$id/${noteFileName(midi)}';
}

List<PianoTone> get kPianoTones => _tones;
const List<PianoTone> _tones = [
  PianoTone(
    id: 'kawai',
    name: 'Kawai 三角钢琴',
    shortName: 'Kawai',
    subtitle: 'KAWAI GRAND · C3–C6',
    tagline: '温暖均衡，适合日常练习与流行曲目',
    note: 'Kawai 三角钢琴 v3 力度层；C3–C6 半音重采样，温暖均衡，低频不浑。',
    source: 'VCSL · Grand Piano, Kawai',
    license: 'CC0 1.0',
  ),
  PianoTone(
    id: 'steinway',
    name: 'Steinway B 三角钢琴',
    shortName: 'Steinway B',
    subtitle: 'STEINWAY B · C3–C6',
    tagline: '明亮开阔，音乐厅般的颗粒感',
    note: 'Steinway B 近场采样 vl3 层；C/D/E/F#/G#/A# 源音重采样，明亮开阔、颗粒清晰。',
    source: 'VCSL · Grand Piano, Steinway B',
    license: 'CC0 1.0',
  ),
  PianoTone(
    id: 'knight',
    name: 'Knight 立式钢琴',
    shortName: 'Knight',
    subtitle: 'KNIGHT UPRIGHT · C3–C6',
    tagline: '朴素亲切，像琴房里的立式琴',
    note: 'Knight 立式钢琴 vl2 层；A/B/C#/D#/F/G 源音重采样，质朴亲切、中频饱满。',
    source: 'VCSL · Upright Piano, Knight',
    license: 'CC0 1.0',
  ),
  PianoTone(
    id: 'fm',
    name: 'TX81Z FM 电钢琴',
    shortName: 'FM 电钢',
    subtitle: 'TX81Z FM · C3–C6',
    tagline: '80 年代数字电钢，清亮带金属感',
    note: 'Yamaha TX81Z FM 电钢琴 vl3 层；C/E/G# 源音重采样，清亮、带金属感的 80 年代数字音色。',
    source: 'VCSL · TX81Z / FM Piano',
    license: 'CC0 1.0',
  ),
];

PianoTone toneById(String id) => kPianoTones.firstWhere(
  (tone) => tone.id == id,
  orElse: () => kPianoTones.first,
);

/// Shared with piano_layout.dart; kept here so both can use it without a cycle.
String noteFileName(int midi) {
  const names = [
    'c',
    'cs',
    'd',
    'ds',
    'e',
    'f',
    'fs',
    'g',
    'gs',
    'a',
    'as',
    'b',
  ];
  return '${names[midi % 12]}${midi ~/ 12 - 1}.wav';
}
