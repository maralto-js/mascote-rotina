/// Falas espontâneas do Capi.
///
/// Curtas de propósito: cabem em duas linhas no balão e soam como o mascote,
/// não como aviso de sistema. O app não usa TTS; a fala é sempre texto.
abstract final class CapiLines {
  /// Tarefa concluída na lista.
  static const taskDone = <String>[
    'Riscou. Uma a menos no ombro.',
    'Feito. Respira antes da próxima.',
    'Boa. O dia ficou mais leve.',
    'Concluída. Eu vi, viu?',
  ];

  /// Meta diária de leitura batida.
  static const goalMet = <String>[
    'Meta do dia batida. Pode descansar.',
    'Páginas suficientes. Cabeça mais leve.',
    'Leu o combinado. Orgulho de você.',
  ];

  /// Carinho no mascote.
  static const pet = <String>[
    'Também gosto de você.',
    'Carinho anotado. Humor renovado.',
    'Pode deixar, eu seguro as pontas.',
  ];
}
