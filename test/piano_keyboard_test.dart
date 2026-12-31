import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:piano_app/piano_keyboard.dart';

void main() {
  Future<List<String>> pumpKeyboard(
    WidgetTester tester, {
    int baseMidi = 60,
  }) async {
    final events = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              height: 240,
              child: PianoKeyboard(
                baseMidi: baseMidi,
                onNoteOn: (midi, velocity) {
                  events.add('on:$midi@${velocity.toStringAsFixed(2)}');
                },
                onNoteOff: (midi) => events.add('off:$midi'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return events;
  }

  testWidgets('black keys win over the white keys underneath', (tester) async {
    final events = await pumpKeyboard(tester);
    final topLeft = tester.getTopLeft(find.byType(PianoKeyboard));
    // C#4 lies on the boundary between C4 and D4.
    final gesture = await tester.startGesture(topLeft + const Offset(20, 50));
    await tester.pump();
    expect(events.single, startsWith('on:61@'));
    await gesture.up();
    await tester.pump();
    expect(events.last, 'off:61');
  });

  testWidgets('two fingers can hold two notes at once', (tester) async {
    final events = await pumpKeyboard(tester);
    final topLeft = tester.getTopLeft(find.byType(PianoKeyboard));

    final left = await tester.startGesture(
      topLeft + const Offset(10, 200),
    ); // C4
    final right = await tester.startGesture(
      topLeft + const Offset(90, 200),
    ); // G4
    await tester.pump();

    expect(
      events.where((e) => e.startsWith('on:')).map((e) => e.split('@').first),
      ['on:60', 'on:67'],
    );

    await left.up();
    await tester.pump();
    expect(events.last, 'off:60');

    await right.up();
    await tester.pump();
    expect(events.last, 'off:67');
  });

  testWidgets('sliding a finger moves the note', (tester) async {
    final events = await pumpKeyboard(tester);
    final topLeft = tester.getTopLeft(find.byType(PianoKeyboard));

    final gesture = await tester.startGesture(
      topLeft + const Offset(10, 200),
    ); // C4
    await tester.pump();
    await gesture.moveTo(topLeft + const Offset(30, 200)); // D4
    await tester.pump();

    expect(events.map((event) => event.split('@').first), [
      'on:60',
      'off:60',
      'on:62',
    ]);
    await gesture.up();
    await tester.pump();
    expect(events.last, 'off:62');
  });
}
