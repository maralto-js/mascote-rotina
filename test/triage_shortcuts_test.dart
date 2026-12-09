import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mascote_rotina/features/plan/triage_actions.dart';

void main() {
  test('as teclas 1 a 4 viram as quatro decisões', () {
    expect(triageChoiceFor(LogicalKeyboardKey.digit1), TriageChoice.project);
    expect(triageChoiceFor(LogicalKeyboardKey.digit2), TriageChoice.task);
    expect(triageChoiceFor(LogicalKeyboardKey.digit3), TriageChoice.someday);
    expect(triageChoiceFor(LogicalKeyboardKey.digit4), TriageChoice.trash);
    expect(triageChoiceFor(LogicalKeyboardKey.numpad4), TriageChoice.trash);
    expect(triageChoiceFor(LogicalKeyboardKey.digit5), isNull);
    expect(triageChoiceFor(LogicalKeyboardKey.keyA), isNull);
  });

  testWidgets('teclado físico dispara a decisão do item do topo', (
    tester,
  ) async {
    final seen = <TriageChoice>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TriageShortcutScope(
            onChoice: seen.add,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpad2);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit9);
    await tester.pump();

    expect(seen, [TriageChoice.someday, TriageChoice.task]);
  });

  testWidgets('sem item para triar, as teclas não fazem nada', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TriageShortcutScope(
            onChoice: null,
            child: GestureDetector(
              onTap: () => calls++,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.pump();

    expect(calls, 0);
  });
}
