import 'package:material_ui/material_ui.dart';

import 'practice_engine.dart';
import 'practice_settings.dart';

String difficultyLabel(PracticeDifficulty difficulty) => switch (difficulty) {
  PracticeDifficulty.easy => '宽松',
  PracticeDifficulty.standard => '标准',
  PracticeDifficulty.strict => '严格',
};

Future<PracticeSettings?> showPracticeSettingsSheet(
  BuildContext context,
  PracticeSettings initial,
) {
  return showModalBottomSheet<PracticeSettings>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF1A1512),
    barrierColor: const Color(0xAA000000),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _SettingsSheet(initial: initial),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.initial});

  final PracticeSettings initial;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late PracticeSettings _s = widget.initial;

  void _update(PracticeSettings next) => setState(() => _s = next);

  void _selectDifficulty(PracticeDifficulty difficulty) {
    _update(
      _s.copyWith(
        difficulty: difficulty,
        leadOverrideMs: 0,
        greatOverrideMs: 0,
        goodOverrideMs: 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = _s.config;
    final media = MediaQuery.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.88),
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom: 12 + media.viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0x44FFFFFF),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text(
                    '练习设置',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: Color(0xFFF2E3C9),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(_s),
                    child: const Text(
                      '完成',
                      style: TextStyle(
                        color: Color(0xFFE5B567),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionTitle('总体模式'),
                      Row(
                        children: [
                          Expanded(
                            child: _choice(
                              label: '练习模式',
                              icon: Icons.school,
                              selected: !_s.performanceMode,
                              onTap: () =>
                                  _update(_s.copyWith(performanceMode: false)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _choice(
                              label: '演奏模式',
                              icon: Icons.piano,
                              selected: _s.performanceMode,
                              onTap: () =>
                                  _update(_s.copyWith(performanceMode: true)),
                            ),
                          ),
                        ],
                      ),
                      _hint('演奏模式：关闭圆环、判定、表情与计分，钢琴仅发声。'),
                      _divider(),
                      _sectionTitle('难度'),
                      Row(
                        children: [
                          for (final d in PracticeDifficulty.values) ...[
                            Expanded(
                              child: _choice(
                                label: difficultyLabel(d),
                                selected: _s.difficulty == d,
                                onTap: () => _selectDifficulty(d),
                              ),
                            ),
                            if (d != PracticeDifficulty.values.last)
                              const SizedBox(width: 8),
                          ],
                        ],
                      ),
                      _hint(
                        '当前：Great ±${config.effectiveGreatWindowMs}ms · Good ±${config.effectiveGoodWindowMs}ms · 圆环提前 ${config.effectiveLeadMs}ms',
                      ),
                      _divider(),
                      _sectionTitle('圆环提示'),
                      _switchRow(
                        label: '显示收缩圆环',
                        value: _s.ringEnabled,
                        onChanged: (v) => _update(_s.copyWith(ringEnabled: v)),
                      ),
                      _sliderRow(
                        label: '圆环大小',
                        value: _s.ringSize.clamp(8, 24),
                        min: 8,
                        max: 24,
                        divisions: 16,
                        display: '${_s.ringSize.round()}',
                        onChanged: (v) =>
                            _update(_s.copyWith(ringSize: v.roundToDouble())),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < kRingColorChoices.length; i++)
                            GestureDetector(
                              onTap: () =>
                                  _update(_s.copyWith(ringColorIndex: i)),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  color: const Color(0x0FFFFFFF),
                                  border: Border.all(
                                    color: _s.ringColorIndex == i
                                        ? kRingColorChoices[i]
                                        : const Color(0x22FFFFFF),
                                    width: _s.ringColorIndex == i ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 9,
                                      height: 9,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: kRingColorChoices[i],
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      kRingColorNames[i],
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        color: Color(0xFFCDBBA0),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      _divider(),
                      _sectionTitle('判定'),
                      _switchRow(
                        label: '启用判定与计分逻辑',
                        value: _s.judgingEnabled,
                        onChanged: (v) =>
                            _update(_s.copyWith(judgingEnabled: v)),
                      ),
                      _sliderRow(
                        label: '圆环提前量',
                        value: config.effectiveLeadMs
                            .clamp(300, 1500)
                            .toDouble(),
                        min: 300,
                        max: 1500,
                        divisions: 24,
                        display: '${config.effectiveLeadMs}ms',
                        onChanged: (v) =>
                            _update(_s.copyWith(leadOverrideMs: v.round())),
                      ),
                      _sliderRow(
                        label: 'Great 窗口',
                        value: config.effectiveGreatWindowMs
                            .clamp(15, 80)
                            .toDouble(),
                        min: 15,
                        max: 80,
                        divisions: 13,
                        display: '±${config.effectiveGreatWindowMs}ms',
                        onChanged: (v) {
                          final great = v.round();
                          final good = _s.config.effectiveGoodWindowMs;
                          _update(
                            _s.copyWith(
                              greatOverrideMs: great,
                              goodOverrideMs: good <= great + 20
                                  ? great + 40
                                  : 0,
                            ),
                          );
                        },
                      ),
                      _sliderRow(
                        label: 'Good 窗口',
                        value: config.effectiveGoodWindowMs
                            .clamp(60, 220)
                            .toDouble(),
                        min: 60,
                        max: 220,
                        divisions: 16,
                        display: '±${config.effectiveGoodWindowMs}ms',
                        onChanged: (v) {
                          final good = v.round();
                          final great = _s.config.effectiveGreatWindowMs;
                          _update(
                            _s.copyWith(
                              goodOverrideMs: good,
                              greatOverrideMs: good <= great + 20
                                  ? (good - 30).clamp(15, 80)
                                  : 0,
                            ),
                          );
                        },
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _update(
                            _s.copyWith(
                              leadOverrideMs: 0,
                              greatOverrideMs: 0,
                              goodOverrideMs: 0,
                            ),
                          ),
                          child: const Text(
                            '恢复难度默认',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFFBFA77F),
                            ),
                          ),
                        ),
                      ),
                      _hint('修改难度、提前量或判定窗口后，完成设置会重新开始当前曲目；其他开关即时生效。'),
                      _divider(),
                      _sectionTitle('表情反馈'),
                      _switchRow(
                        label: '显示判定表情',
                        value: _s.emojiEnabled,
                        onChanged: (v) => _update(_s.copyWith(emojiEnabled: v)),
                      ),
                      _emojiRow('Great', kGreatEmojiChoices, _s.greatEmoji, (
                        e,
                      ) {
                        _update(_s.copyWith(greatEmoji: e));
                      }),
                      _emojiRow('Good', kGoodEmojiChoices, _s.goodEmoji, (e) {
                        _update(_s.copyWith(goodEmoji: e));
                      }),
                      _emojiRow('Miss', kMissEmojiChoices, _s.missEmoji, (e) {
                        _update(_s.copyWith(missEmoji: e));
                      }),
                      _divider(),
                      _sectionTitle('计分显示'),
                      _switchRow(
                        label: '显示分数与 Great / Good / Miss 计数',
                        value: _s.scoringEnabled,
                        onChanged: (v) =>
                            _update(_s.copyWith(scoringEnabled: v)),
                      ),
                      _hint(
                        '评分：单元基础分 = 100 ÷ 总单元数；Great 满分、Good 70%、Miss 0；和弦取最差音。',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
        color: Color(0xFFD9BE92),
      ),
    ),
  );

  Widget _divider() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 8),
    child: Divider(height: 1, color: Color(0x1FFFFFFF)),
  );

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.only(top: 7),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 10,
        height: 1.5,
        color: Color(0xFF8E7C65),
      ),
    ),
  );

  Widget _choice({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(11),
          color: selected ? const Color(0xFFE5B567) : const Color(0xFF231C16),
          border: Border.all(
            color: selected ? const Color(0xFFFFDFA0) : const Color(0x22FFFFFF),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected
                    ? const Color(0xFF2A1C08)
                    : const Color(0xFFCDBBA0),
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? const Color(0xFF2A1C08)
                    : const Color(0xFFCDBBA0),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _switchRow({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SizedBox(
      height: 38,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Color(0xFFEADDC7)),
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _sliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String display,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 76,
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFFCDBBA0)),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            activeColor: const Color(0xFFE5B567),
            inactiveColor: const Color(0x33FFFFFF),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 46,
          child: Text(
            display,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 10.5, color: Color(0xFFCDBBA0)),
          ),
        ),
      ],
    );
  }

  Widget _emojiRow(
    String label,
    List<String> choices,
    String current,
    ValueChanged<String> onSelected,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(
              label,
              style: const TextStyle(fontSize: 11, color: Color(0xFFCDBBA0)),
            ),
          ),
          Expanded(
            child: Wrap(
              spacing: 6,
              children: [
                for (final emoji in choices)
                  GestureDetector(
                    onTap: () => onSelected(emoji),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: current == emoji
                            ? const Color(0x33E5B567)
                            : const Color(0x0FFFFFFF),
                        border: Border.all(
                          color: current == emoji
                              ? const Color(0xFFE5B567)
                              : const Color(0x22FFFFFF),
                        ),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 18)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
