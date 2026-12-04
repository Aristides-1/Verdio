import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../currency/currency.dart';
import '../home/home_navigation.dart';
import '../periods/create_period_sheet.dart';
import 'tutorial_provider.dart';

/// Acciones con las que el usuario puede terminar la guía rápida.
enum TutorialAction { createPeriod }

/// Muestra la guía rápida. Se marca como vista salga como salga el usuario
/// (omitir, deslizar hacia abajo o terminar), y luego se ejecuta la acción elegida.
Future<void> showTutorial(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final action = await showModalBottomSheet<TutorialAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const TutorialSheet(),
  );
  await container.read(tutorialProvider.notifier).markSeen();
  if (action == null || !context.mounted) return;
  switch (action) {
    case TutorialAction.createPeriod:
      container.read(homeTabProvider.notifier).state = 0;
      await showCreatePeriodSheet(context);
  }
}

class _StepData {
  const _StepData({required this.title, required this.body, required this.art});
  final String title, body;
  final Widget art;
}

class TutorialSheet extends ConsumerStatefulWidget {
  const TutorialSheet({super.key});
  @override
  ConsumerState<TutorialSheet> createState() => _State();
}

class _State extends ConsumerState<TutorialSheet> {
  final _page = PageController();
  int _index = 0;

  static const _steps = <_StepData>[
    _StepData(
      title: '1. Crea tu período',
      body:
          'Elige las fechas (un mes, una quincena…) y cuánto dinero tienes para ese tiempo. Verdio te muestra cuánto te queda disponible.',
      art: _PeriodArt(),
    ),
    _StepData(
      title: '2. Reparte en partidas',
      body:
          'Las partidas son tus rubros: Alimentos, Transporte, Servicios… Ponle un límite a cada una y verás una barra de cuánto llevas.',
      art: _ItemsArt(),
    ),
    _StepData(
      title: '3. Anota tus gastos',
      body: 'Toca una partida y registra lo que gastas. Toma unos segundos y todo se actualiza solo.',
      art: _ExpenseArt(),
    ),
    _StepData(
      title: '4. Mira cuánto te queda',
      body: 'En Resumen ves lo gastado, lo que te queda y tus gráficos. Puedes volver a esta guía desde Ajustes.',
      art: _StatsArt(),
    ),
  ];

  bool get _isLast => _index == _steps.length - 1;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _go(int i) {
    HapticFeedback.selectionClick();
    _page.animateToPage(i, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final height = math.min(MediaQuery.sizeOf(context).height * 0.85, 640.0);

    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(children: [
          Row(children: [
            Text('${_index + 1} de ${_steps.length}', style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
            const Spacer(),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_isLast ? 'Cerrar' : 'Omitir'),
            ),
          ]),
          Expanded(
            child: PageView(
              controller: _page,
              onPageChanged: (i) => setState(() => _index = i),
              children: [for (final s in _steps) _StepPage(s)],
            ),
          ),
          _Dots(count: _steps.length, index: _index),
          const SizedBox(height: 14),
          if (!_isLast)
            Row(children: [
              if (_index > 0) TextButton(onPressed: () => _go(_index - 1), child: const Text('Atrás')),
              Expanded(
                child: FilledButton(
                  onPressed: () => _go(_index + 1),
                  child: const Text('Siguiente'),
                ),
              ),
            ])
          else
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, TutorialAction.createPeriod),
                icon: const Icon(Icons.event_available_rounded),
                label: const Text('Crear mi primer período'),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Explorar por mi cuenta')),
            ]),
        ]),
      ),
    );
  }
}

class _StepPage extends StatelessWidget {
  const _StepPage(this.step);
  final _StepData step;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        child: Column(children: [
          // Las ilustraciones son maquetas con cifras de ejemplo: no se leen con lector de pantalla.
          ExcludeSemantics(child: SizedBox(height: 200, child: Center(child: step.art))),
          const SizedBox(height: 14),
          Text(
            step.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.forest),
          ),
          const SizedBox(height: 8),
          Text(step.body, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.4, fontSize: 15)),
        ]),
      );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count, index;

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == index ? AppColors.primary : AppColors.border,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
      ]);
}

// ============================================================ Ilustraciones (maquetas con cifras de ejemplo)

class _PeriodArt extends ConsumerWidget {
  const _PeriodArt();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fmt = ref.watch(moneyProvider);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        const Row(children: [
          Expanded(child: Text('Mi primer mes', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          Pill('En curso', color: AppColors.emerald, filled: true),
        ]),
        const SizedBox(height: 2),
        const Text('Del 1 al 30', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        const SizedBox(height: 14),
        const Text('Disponible', style: TextStyle(color: AppColors.muted, fontSize: 12)),
        Text(fmt(850), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.forest)),
        const SizedBox(height: 10),
        const MoneyProgressBar(value: 0.35),
      ]),
    );
  }
}

class _MockItem extends StatelessWidget {
  const _MockItem({required this.icon, required this.color, required this.name, required this.amounts, required this.value});
  final IconData icon;
  final Color color;
  final String name, amounts;
  final double value;

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          CircleAvatar(radius: 16, backgroundColor: color.withValues(alpha: 0.15), child: Icon(icon, size: 18, color: color)),
          const SizedBox(width: 10),
          Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700))),
          Text(amounts, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
        const SizedBox(height: 6),
        MoneyProgressBar(value: value, height: 6),
      ]);
}

class _ItemsArt extends ConsumerWidget {
  const _ItemsArt();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fmt = ref.watch(moneyProvider);
    return AppCard(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _MockItem(
          icon: Icons.restaurant_rounded,
          color: const Color(0xFF2E7D32),
          name: 'Alimentos',
          amounts: '${fmt(120)} / ${fmt(300)}',
          value: 0.4,
        ),
        const SizedBox(height: 14),
        _MockItem(
          icon: Icons.directions_bus_rounded,
          color: const Color(0xFF00897B),
          name: 'Transporte',
          amounts: '${fmt(45)} / ${fmt(80)}',
          value: 0.56,
        ),
      ]),
    );
  }
}

class _StatsArt extends ConsumerWidget {
  const _StatsArt();
  static const _bars = [0.35, 0.6, 0.45, 0.8, 0.5, 0.95, 0.4, 0.55];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fmt = ref.watch(moneyProvider);
    return AppCard(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Wrap(spacing: 6, runSpacing: 4, children: [
          Pill('Año'),
          Pill('Período', color: AppColors.emerald, filled: true),
          Pill('Quedan 12 días', color: AppColors.amber),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 64,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final b in _bars)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: FractionallySizedBox(
                    heightFactor: b,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: b == 0.95 ? AppColors.emerald : AppColors.primary.withValues(alpha: 0.55),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          const Expanded(child: Text('Gastado', style: TextStyle(color: AppColors.muted, fontSize: 12))),
          Text(fmt(620), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.forest)),
        ]),
        Row(children: [
          const Expanded(child: Text('Ahorro', style: TextStyle(color: AppColors.muted, fontSize: 12))),
          Text(fmt(230), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.emerald)),
        ]),
      ]),
    );
  }
}

class _ExpenseArt extends ConsumerWidget {
  const _ExpenseArt();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fmt = ref.watch(moneyProvider);
    return AppCard(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const CircleAvatar(radius: 16, backgroundColor: AppColors.mint, child: Icon(Icons.restaurant_rounded, size: 18, color: AppColors.primary)),
          const SizedBox(width: 10),
          const Expanded(child: Text('Almuerzo', style: TextStyle(fontWeight: FontWeight.w700))),
          Text('- ${fmt(18)}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.forest)),
        ]),
        const SizedBox(height: 14),
        FilledButton.icon(onPressed: null, icon: const Icon(Icons.add_rounded), label: const Text('Anotar gasto')),
      ]),
    );
  }
}
