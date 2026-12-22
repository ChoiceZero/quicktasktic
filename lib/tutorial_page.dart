import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';

/// (icon, title, body) of each step, in the current language.
List<(IconData, String, String)> _steps() => [
  (
    Icons.add_circle_outline,
    tr('Añade tareas al instante', 'Add tasks instantly'),
    tr(
      'Escribe en la barra de arriba y pulsa Intro. Si pegas un enlace, un email o un teléfono, la tarjeta toma su color e icono.',
      'Type in the bar above and press Enter. Paste a link, email or phone number and the card takes its colour and icon.',
    ),
  ),
  (
    Icons.format_list_bulleted,
    tr('Varias a la vez', 'Several at once'),
    tr(
      'Pega una lista o separa líneas con Mayús+Intro: cada línea se convierte en su propia tarea, en el mismo orden.',
      'Paste a list or split lines with Shift+Enter: every line becomes its own task, in the same order.',
    ),
  ),
  (
    Icons.folder_outlined,
    tr('Grupos y orden', 'Groups and order'),
    tr(
      'Reúne las tareas por tema en grupos con su color. Arrastra tarjetas y grupos para ordenarlos.',
      'Gather tasks by topic in coloured groups. Drag cards and groups to reorder them.',
    ),
  ),
  (
    Icons.check_circle_outline,
    tr('Completa y archiva', 'Complete and archive'),
    tr(
      'Marca una tarea y baja a «Completadas»; al eliminarla va a la «Papelera». Arrastra tarjetas entre esas secciones y «Pospuestas».',
      'Tick a task and it moves to "Completed"; delete it and it goes to "Trash". Drag cards between those sections and "Snoozed".',
    ),
  ),
  (
    Icons.event_outlined,
    tr('Agenda y búsqueda', 'Agenda and search'),
    tr(
      'Asigna un día a una tarea para verla en la Agenda. Ctrl+K busca en títulos, enlaces y notas de todos los grupos.',
      'Give a task a day to see it in the Agenda. Ctrl+K searches titles, links and notes across every group.',
    ),
  ),
];

class TutorialPage extends StatefulWidget {
  const TutorialPage({super.key});

  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<TutorialPage> {
  final _pages = PageController();
  int _i = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) => _pages.animateToPage(i, duration: const Duration(milliseconds: 250), curve: ease);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final steps = _steps();
    final last = _i == steps.length - 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Tutorial', 'Tutorial')),
        actions: [if (!last) TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Saltar', 'Skip')))],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (i) => setState(() => _i = i),
                    children: [
                      for (final (icon, title, body) in steps)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(icon, size: 56, color: brand),
                              const SizedBox(height: 24),
                              Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
                              const SizedBox(height: 12),
                              Text(
                                body,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: p.muted, height: 1.5),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var k = 0; k < steps.length; k++)
                      AnimatedContainer(
                        duration: quick,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: k == _i ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(color: k == _i ? brand : p.hairline, borderRadius: BorderRadius.circular(3)),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      TextButton(onPressed: _i == 0 ? null : () => _go(_i - 1), child: Text(tr('Atrás', 'Back'))),
                      const Spacer(),
                      FilledButton(
                        onPressed: last ? () => Navigator.pop(context) : () => _go(_i + 1),
                        child: Text(last ? tr('Listo', 'Done') : tr('Siguiente', 'Next')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
