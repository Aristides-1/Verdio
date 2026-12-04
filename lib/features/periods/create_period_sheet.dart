import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/refresh.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/calendar.dart';
import '../../core/utils/errors.dart';
import '../../core/utils/formatters.dart';
import '../currency/currency.dart';
import '../tutorial/tutorial_target.dart';
import 'models.dart';
import 'period_planner.dart';
import 'period_repository.dart';

Future<void> showCreatePeriodSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _CreatePeriodSheet(),
    );

class _CreatePeriodSheet extends ConsumerStatefulWidget {
  const _CreatePeriodSheet();
  @override
  ConsumerState<_CreatePeriodSheet> createState() => _State();
}

class _State extends ConsumerState<_CreatePeriodSheet> {
  final _name = TextEditingController();
  final _budget = TextEditingController();
  late DateTimeRange _range;
  bool _busy = false, _nameTouched = false, _rangeTouched = false;

  @override
  void initState() {
    super.initState();
    _range = planNext(ref.read(periodsProvider).valueOrNull ?? const <Period>[]);
    _syncName();
    // Los períodos pueden llegar después de abrir la hoja: si aún no se tocó nada, se recalcula la sugerencia.
    ref.listenManual<AsyncValue<List<Period>>>(periodsProvider, (_, next) {
      final list = next.valueOrNull;
      if (list == null || _rangeTouched) return;
      setState(() {
        _range = planNext(list);
        _syncName();
      });
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  void _syncName() {
    if (!_nameTouched) _name.text = rangeTitle(_range);
  }

  void _setRange(DateTimeRange r) => setState(() {
        _range = r;
        _rangeTouched = true;
        _syncName();
      });

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(
      context: context,
      initialDateRange: _range,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'Fechas del período',
      saveText: 'Aplicar',
    );
    if (!mounted) return;
    if (r != null) _setRange(DateTimeRange(start: dateOnly(r.start), end: dateOnly(r.end)));
  }

  /// El período más reciente que empieza antes del nuevo (la lista llega ordenada de más nuevo a más antiguo).
  Period? _previousOf(List<Period> periods) {
    for (final p in periods) {
      if (p.start.isBefore(_range.start)) return p;
    }
    return null;
  }

  /// Copia nombre, categoría, monto y recordatorio de las partidas del período anterior.
  /// Es un extra: si algo falla, el período ya está creado y se avisa sin bloquear al usuario.
  Future<bool> _copyItemsFrom(Period previous, String newPeriodId) async {
    final repo = ref.read(periodRepositoryProvider);
    try {
      final items = await repo.items(previous.id);
      for (final it in items) {
        await repo.addItem(newPeriodId, name: it.name, categoryId: it.categoryId, planned: it.planned, reminder: it.reminder);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _save() async {
    final budget = _budget.text.trim().isEmpty ? 0.0 : parseAmount(_budget.text);
    if (_name.text.trim().isEmpty) return showSnack(context, 'Ponle un nombre al período', error: true);
    if (budget == null || budget < 0) return showSnack(context, 'Presupuesto no válido', error: true);
    final container = ProviderScope.containerOf(context);
    final messenger = ScaffoldMessenger.of(context); // sigue válido aunque la hoja ya se haya cerrado
    setState(() => _busy = true);
    try {
      final previous = _previousOf(ref.read(periodsProvider).valueOrNull ?? const <Period>[]);
      final newId = await ref.read(periodRepositoryProvider).create(
            name: _name.text.trim(),
            start: _range.start,
            end: _range.end,
            budget: budget,
          );
      final copied = previous == null ? true : await _copyItemsFrom(previous, newId);
      invalidateFinanceIn(container);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.pop(context);
      if (!copied) showSnackOn(messenger, 'Período creado, pero no se pudieron copiar las partidas del anterior', error: true);
    } catch (e) {
      if (!mounted) return;
      showSnack(context, friendlyError(e), error: true);
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final periods = ref.watch(periodsProvider).valueOrNull ?? const <Period>[];
    final symbol = ref.watch(currentCurrencyProvider).symbol;
    final options = planQuickOptions(periods);
    final conflict = firstConflict(_range, periods);
    final previous = _previousOf(periods);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: TutorialTarget(
          id: 'createPeriod.form',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text('Nuevo período', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: AppColors.forest)),
            const SizedBox(height: 14),
            TutorialTarget(
              id: 'createPeriod.range',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (options.isNotEmpty)
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final o in options)
                      ChoiceChip(
                        label: Text(o.label),
                        selected: _range == o.range,
                        showCheckmark: false,
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          _setRange(o.range);
                        },
                      ),
                  ]),
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _pickRange,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Fechas',
                      suffixIcon: const Icon(Icons.date_range_rounded),
                      errorText: conflict == null
                          ? null
                          : 'Se solapa con «${conflict.name}» (${shortDate(conflict.start)} – ${shortDate(conflict.end)})',
                      errorMaxLines: 2,
                    ),
                    child: Text(rangeLabel(_range.start, _range.end)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 4),
                  child: Text(rangeDescription(_range), style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ),
                if (conflict != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _setRange(planFirstFree(_range, periods)),
                      icon: const Icon(Icons.event_available_rounded, size: 18),
                      label: const Text('Usar las siguientes fechas libres'),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              onChanged: (_) => _nameTouched = true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            TutorialTarget(
              id: 'createPeriod.budget',
              child: TextField(
                controller: _budget,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(labelText: 'Presupuesto / ingreso del período', prefixText: '$symbol '),
              ),
            ),
            if (previous != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  'Copiaremos las partidas de «${previous.name}» para que no empieces de cero.',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            const SizedBox(height: 20),
            TutorialTarget(
              id: 'createPeriod.save',
              child: FilledButton(
                onPressed: _busy || conflict != null ? null : _save,
                child: _busy
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Text('Crear período'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}