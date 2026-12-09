import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mascote_rotina/features/mascot/capi_lines.dart';
import 'package:mascote_rotina/features/mascot/capi_mood.dart';
import 'package:mascote_rotina/features/mascot/capi_painter.dart';
import 'package:mascote_rotina/features/mascot/capi_portrait.dart';

void main() {
  CapiController controller({
    Duration restAfter = const Duration(minutes: 10),
    Duration speakEvery = const Duration(minutes: 6),
    Duration lineHold = const Duration(seconds: 6),
  }) {
    final capi = CapiController(
      restAfter: restAfter,
      speakEvery: speakEvery,
      lineHold: lineHold,
    );
    addTearDown(capi.dispose);
    return capi;
  }

  test('reação muda o humor e volta ao repouso', () async {
    final capi = controller();
    capi.react(CapiMood.happy, hold: const Duration(milliseconds: 30));
    expect(capi.mood, CapiMood.happy);
    await Future<void>.delayed(const Duration(milliseconds: 70));
    expect(capi.mood, CapiMood.idle);
  });

  test('dois humores iguais seguidos reiniciam a animação', () {
    final capi = controller();
    final beat = capi.beat;
    capi.react(CapiMood.happy);
    expect(capi.beat, beat + 1);
    capi.react(CapiMood.happy);
    expect(capi.beat, beat + 2);
    expect(capi.mood, CapiMood.happy);
  });

  test('carinho e celebração usam os humores certos', () {
    final capi = controller();
    capi.pet();
    expect(capi.mood, CapiMood.happy);
    capi.celebrate();
    expect(capi.mood, CapiMood.celebrating);
    capi.think();
    expect(capi.mood, CapiMood.thinking);
  });

  test('com reações desligadas ele fica em repouso', () {
    final capi = controller();
    capi.playful = false;
    capi.react(CapiMood.happy);
    capi.celebrate();
    capi.think();
    expect(capi.mood, CapiMood.idle);

    capi.playful = true;
    capi.react(CapiMood.happy);
    expect(capi.mood, CapiMood.happy);
  });

  test('cochila depois da inatividade e acorda ao toque', () async {
    final capi = controller(restAfter: const Duration(milliseconds: 30));
    capi.start();
    await Future<void>.delayed(const Duration(milliseconds: 70));
    expect(capi.mood, CapiMood.sleeping);

    capi.wake();
    expect(capi.mood, CapiMood.idle);
  });

  test('evento enquanto dorme acorda e reage', () async {
    final capi = controller(restAfter: const Duration(milliseconds: 30));
    capi.start();
    await Future<void>.delayed(const Duration(milliseconds: 70));
    expect(capi.mood, CapiMood.sleeping);

    capi.react(CapiMood.happy);
    expect(capi.mood, CapiMood.happy);
  });

  test('com reações desligadas não cochila sozinho', () async {
    final capi = controller(restAfter: const Duration(milliseconds: 30));
    capi.playful = false;
    capi.start();
    await Future<void>.delayed(const Duration(milliseconds: 70));
    expect(capi.mood, CapiMood.idle);
  });

  test('fala uma linha e se cala sozinho', () async {
    final capi = controller(
      speakEvery: const Duration(milliseconds: 80),
      lineHold: const Duration(milliseconds: 20),
    );

    expect(capi.line, isNull);
    expect(capi.say(const ['Feito.']), isTrue);
    expect(capi.line, 'Feito.');
    await Future<void>.delayed(const Duration(milliseconds: 45));
    expect(capi.line, isNull);
  });

  test('uma fala espontânea por período', () async {
    final capi = controller(
      speakEvery: const Duration(milliseconds: 80),
      lineHold: const Duration(milliseconds: 10),
    );

    expect(capi.say(const ['Primeira.']), isTrue);
    expect(capi.say(const ['Segunda.']), isFalse);
    expect(capi.line, 'Primeira.');

    await Future<void>.delayed(const Duration(milliseconds: 110));
    expect(capi.say(const ['Terceira.']), isTrue);
    expect(capi.line, 'Terceira.');
  });

  test('não repete a mesma fala em sequência', () async {
    final capi = controller(
      speakEvery: const Duration(milliseconds: 40),
      lineHold: const Duration(milliseconds: 10),
    );

    capi.say(const ['A', 'B']);
    final first = capi.line;
    await Future<void>.delayed(const Duration(milliseconds: 70));
    capi.say(const ['A', 'B']);
    expect(capi.line, isNot(first));
  });

  test('com reações desligadas ele não fala', () {
    final capi = controller();
    capi.playful = false;
    expect(capi.say(const ['Oi.']), isFalse);
    expect(capi.line, isNull);
  });

  test('carinho e meta de leitura puxam falas do repertório', () {
    final pet = controller();
    pet.pet();
    expect(CapiLines.pet, contains(pet.line));

    final goal = controller();
    goal.celebrate();
    expect(CapiLines.goalMet, contains(goal.line));
  });

  testWidgets('com animações desligadas fica parado e mantém o layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: CapiPortrait(size: 80, label: 'Capi em repouso'),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(CapiPortrait)), const Size(80, 80));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(CapiPortrait),
        matching: find.byType(CustomPaint),
      ),
    );
    final painter = paint.painter! as CapiPainter;
    expect(painter.mood, CapiMood.idle);
    expect(painter.joy, 0);
    expect(painter.rest, 0);
  });

  testWidgets('sem moldura mantém o tamanho, o humor fixo e o rótulo', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: CapiPortrait(
              size: 150,
              framed: false,
              animated: false,
              mood: CapiMood.happy,
              label: 'Capi, dia concluído',
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(CapiPortrait)), const Size(150, 150));
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(CapiPortrait),
        matching: find.byType(CustomPaint),
      ),
    );
    expect((paint.painter! as CapiPainter).mood, CapiMood.happy);
    expect(find.bySemanticsLabel('Capi, dia concluído'), findsOneWidget);
    expect(find.byWidgetPredicate(_isMedallion), findsNothing);
    semantics.dispose();
  });

  testWidgets('o medalhão circular só existe com moldura', (tester) async {
    Widget build({required bool framed}) => MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: CapiPortrait(size: 80, framed: framed, animated: false),
        ),
      ),
    );

    await tester.pumpWidget(build(framed: true));
    expect(find.byWidgetPredicate(_isMedallion), findsOneWidget);

    await tester.pumpWidget(build(framed: false));
    expect(find.byWidgetPredicate(_isMedallion), findsNothing);
  });
}

bool _isMedallion(Widget widget) {
  if (widget is! Container) return false;
  final decoration = widget.decoration;
  return decoration is BoxDecoration && decoration.shape == BoxShape.circle;
}
