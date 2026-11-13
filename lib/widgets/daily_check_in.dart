// Qué hace: «¿Cómo amaneciste?»: tres caritas que fijan la energía con que empieza
//   el día (100, 85 o 70 %).
// Usado por: screens/shell_screen.dart
// Depende de: algorithm/energy_curve.dart, models/daily_log.dart,
//   services/haptics.dart, state/app_controller.dart, theme/app_theme.dart,
//   widgets/completion_dialog.dart, widgets/moody_leaf.dart, widgets/sheets.dart,
//   paquete provider
// Notas: Es la única pregunta de energía del día y se puede omitir.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../algorithm/energy_curve.dart';
import '../models/daily_log.dart';
import '../services/haptics.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'completion_dialog.dart' show FloatingFace;
import 'moody_leaf.dart';
import 'sheets.dart';

/// Las tres respuestas a «¿Cómo amaneciste?», con la energía con que empieza
/// el día.
const kWakeFaces = [
  ('wake-great', DailyMood.great, EnergyCurve.morningGreat, Icons.sentiment_very_satisfied_rounded, AppColors.electricBlue, 'Superbién'),
  ('wake-normal', DailyMood.neutral, EnergyCurve.morningNormal, Icons.sentiment_satisfied_rounded, AppColors.leafDeep, 'Normal'),
  ('wake-tired', DailyMood.tired, EnergyCurve.morningTired, Icons.bedtime_rounded, kWakeTired, 'Cansado'),
];

const kWakeTired = Color(0xFFC9752E);

/// «¿Cómo amaneciste?»: una sola pregunta al empezar el día, opcional. Fija la
/// energía de partida (100, 85 o 70); el resto del día la energía no se
/// pregunta.
class DailyCheckInPanel extends StatefulWidget {
  const DailyCheckInPanel({super.key, this.editing = false});

  /// Cambiar la respuesta de hoy.
  final bool editing;

  @override
  State<DailyCheckInPanel> createState() => _DailyCheckInPanelState();
}

class _DailyCheckInPanelState extends State<DailyCheckInPanel> {
  bool _saving = false;
  String? _error;
  String? _chosen;

  Future<void> _answer(String key, DailyMood mood, double energy) async {
    Haptics.selection();
    setState(() {
      _chosen = key;
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final result = await context.read<AppController>().saveDailyCheckIn(energy: energy, mood: mood);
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: MoodyLeaf(size: 64)),
          const SizedBox(height: 8),
          Text(
            widget.editing ? '¿Cómo amaneciste hoy?' : '¡Buen día! ¿Cómo amaneciste?',
            textAlign: TextAlign.center,
            style: AppText.sectionTitle.copyWith(color: moody.textPrimary, fontSize: 19),
          ),
          const SizedBox(height: 4),
          Text(
            'Con esto empieza tu energía de hoy. No vuelvo a preguntarte en el día.',
            textAlign: TextAlign.center,
            style: AppText.caption.copyWith(color: moody.textSecondary),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (final (i, (key, mood, energy, icon, color, label)) in kWakeFaces.indexed)
                Expanded(
                  child: FloatingFace(
                    key: ValueKey(key),
                    icon: icon,
                    color: color,
                    label: '$label\n${energy.round()} %',
                    phase: i / 3,
                    selected: _chosen == key,
                    onTap: _saving ? () {} : () => _answer(key, mood, energy),
                  ),
                ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, textAlign: TextAlign.center, style: AppText.caption.copyWith(color: AppColors.red)),
            ),
          const SizedBox(height: 12),
          if (!widget.editing)
            Center(
              child: TextButton(
                key: const ValueKey('check-in-skip'),
                onPressed: _saving ? null : _skip,
                child: const Text('Omitir hoy (empiezo con 100 %)'),
              ),
            ),
        ],
      ),
    );
  }
}

Future<bool?> showDailyCheckIn(BuildContext context, {bool editing = false}) => showMoodyDialog<bool>(
  context,
  maxWidth: 420,
  barrierDismissible: editing,
  builder: (_) => DailyCheckInPanel(editing: editing),
);
