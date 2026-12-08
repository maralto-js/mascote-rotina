import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mascote_rotina/features/mascot/capi_mood.dart';
import 'package:mascote_rotina/features/mascot/capi_painter.dart';
import 'package:mascote_rotina/features/mascot/capi_portrait.dart';

void main() {
  CapiController controller({
    Duration restAfter = const Duration(minutes: 10),
  }) {
    final capi = CapiController(restAfter: restAfter);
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
}
