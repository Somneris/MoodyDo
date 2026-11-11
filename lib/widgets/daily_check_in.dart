// Qué hace: Panel del registro diario de energía y ánimo.
// Usado por: screens/flows.dart, screens/shell_screen.dart
// Depende de: models/daily_log.dart, services/haptics.dart,
//   state/app_controller.dart, theme/app_theme.dart, widgets/moody_leaf.dart,
//   widgets/sheets.dart, paquete provider
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/daily_log.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'moody_leaf.dart';
import 'sheets.dart';

/// Registro de inicio del día: energía (obligatoria si se guarda) y ánimo
/// opcional. Se puede omitir sin bloquear el acceso a la app.
class DailyCheckInPanel extends StatefulWidget {
  const DailyCheckInPanel({super.key, this.editing = false});

  /// Modificar el registro de hoy desde el inicio.
  final bool editing;

  @override
  State<DailyCheckInPanel> createState() => _DailyCheckInPanelState();
}

class _DailyCheckInPanelState extends State<DailyCheckInPanel> {
  late double _energy;
  DailyMood? _mood;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final today = context.read<AppController>().todayLog;
    _energy = today?.energy ?? 60;
    _mood = today?.mood;
  }

  static String _energyLabel(double value) => switch (value) {
    >= 80 => 'Con mucha energía',
    >= 60 => 'Bien',
    >= 40 => 'Normal',
    >= 20 => 'Algo cansado',
    _ => 'Muy cansado',
  };

  static (IconData, String) _moodView(DailyMood mood) => switch (mood) {
    DailyMood.great => (Icons.sentiment_very_satisfied_rounded, 'Genial'),
    DailyMood.good => (Icons.sentiment_satisfied_alt_rounded, 'Bien'),
    DailyMood.neutral => (Icons.sentiment_neutral_rounded, 'Normal'),
    DailyMood.low => (Icons.sentiment_dissatisfied_rounded, 'Bajo'),
    DailyMood.stressed => (Icons.sentiment_very_dissatisfied_rounded, 'Estresado'),
    DailyMood.tired => (Icons.bedtime_rounded, 'Cansado'),
  };

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final result = await context.read<AppController>().saveDailyCheckIn(energy: _energy, mood: _mood);
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _saving = false;
        _error = result.message;
      });
      return;
    }
    Haptics.success();
    navigator.pop(true);
  }

  Future<void> _skip() async {
    final navigator = Navigator.of(context);
    final result = await context.read<AppController>().skipDailyCheckIn();
    if (!mounted) return;
    if (!result.ok) {
      setState(() => _error = result.message);
      return;
    }
    navigator.pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    return SheetScaffold(
      title: widget.editing ? 'Tu energía de hoy' : '¡Buen día! ¿Cómo empiezas?',
      subtitle: 'Ajusta las recomendaciones de hoy. Tarda unos segundos.',
      actions: [
        if (!widget.editing)
          TextButton(
            key: const ValueKey('check-in-skip'),
            onPressed: _saving ? null : _skip,
            child: const Text('Omitir hoy'),
          ),
        FilledButton(
          key: const ValueKey('check-in-save'),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Guardar'),
        ),
      ],
      children: [
        Center(child: MoodyLeaf(size: 120, energy: _energy / 100, pulseToken: (_energy / 10).round())),
        Center(
          child: Text(
            '${_energy.round()}%',
            style: AppText.metric.copyWith(fontSize: 34, color: moody.textPrimary),
          ),
        ),
        Center(child: Text(_energyLabel(_energy), style: AppText.body.copyWith(color: AppColors.leaf))),
        Slider(
          key: const ValueKey('check-in-energy'),
          value: _energy,
          min: 0,
          max: 100,
          divisions: 20,
          label: '${_energy.round()}%',
          semanticFormatterCallback: (value) => 'Energía ${value.round()} por ciento',
          onChanged: (value) {
            if ((value / 10).round() != (_energy / 10).round()) Haptics.selection();
            setState(() => _energy = value);
          },
        ),
        const SizedBox(height: 6),
        Text('Ánimo (opcional)', style: AppText.caption.copyWith(color: moody.textSecondary)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final mood in DailyMood.values)
              ChoiceChip(
                avatar: Icon(_moodView(mood).$1, size: 18),
                label: Text(_moodView(mood).$2),
                selected: _mood == mood,
                onSelected: (selected) => setState(() => _mood = selected ? mood : null),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'El ánimo se guarda en tu historial; no cambia las recomendaciones.',
          style: AppText.caption.copyWith(color: moody.textMuted, fontSize: 11.5),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: AppText.caption.copyWith(color: AppColors.red)),
          ),
      ],
    );
  }
}

Future<bool?> showDailyCheckIn(BuildContext context, {bool editing = false}) =>
    showMoodyDialog<bool>(
      context,
      barrierDismissible: editing,
      builder: (_) => DailyCheckInPanel(editing: editing),
    );
