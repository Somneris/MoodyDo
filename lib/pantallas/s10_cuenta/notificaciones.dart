// Qué hace: 10 · Notificaciones (C&A5): recordatorio para marcar («Temporal»),
//   avisos antes, avisos importantes e ideas de Moody.
// Usado por: pantallas/s10_cuenta/cuenta.dart
// Depende de: pantallas/s00_lenguaje_visual/escala.dart,
//   pantallas/s00_lenguaje_visual/superficie.dart,
//   pantallas/s00_lenguaje_visual/tema.dart, pantallas/s08_listas/piezas.dart,
//   services/web_notices.dart, state/app_controller.dart, paquete provider
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/web_notices.dart';
import '../../state/app_controller.dart';
import '../s00_lenguaje_visual/escala.dart';
import '../s00_lenguaje_visual/superficie.dart';
import '../s00_lenguaje_visual/tema.dart';
import '../s08_listas/piezas.dart';

/// Minutos que se pueden elegir para un aviso antes (`null` es «Ninguno»).
const List<int?> kLeadOptions = [null, 5, 10, 15, 30, 60, 120];

String leadLabel(int? minutes) => minutes == null ? 'Ninguno' : (minutes >= 60 ? '${minutes ~/ 60} h' : '$minutes min');

/// C&A5 · Notificaciones. Arriba, el recordatorio para marcar, con «Temporal»
/// cuando Moody lo activó (no se activa a mano). Debajo, hasta 2 avisos antes,
/// en «Ninguno» por defecto. El recordatorio a la hora siempre está y no se
/// muestra. Al final, los avisos importantes y las ideas de Moody.
class NotificationSettingsScreen extends StatelessWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final moody = context.moody;
    final leads = controller.leads;
    final first = leads.isNotEmpty ? leads.first : null;
    final second = leads.length > 1 ? leads[1] : null;
    Widget group(List<Widget> children) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(15)), boxShadow: Superficie.sombra(context)),
      child: Column(children: [for (final (i, c) in children.indexed) ...[if (i > 0) Divider(height: 1, color: moody.textPrimary.withValues(alpha: .08)), c]]),
    );
    Widget row(IconData icon, String title, {String? small, Widget? trailing, Widget? tag, Key? key}) => Padding(
      key: key,
      padding: context.pad(11, 8, 6, 8),
      child: Row(
        children: [
          Container(
            width: context.px(22),
            height: context.px(22),
            decoration: BoxDecoration(color: Superficie.marcada(context), borderRadius: BorderRadius.circular(context.px(7))),
            child: Icon(icon, size: context.px(12), color: moody.textSecondary),
          ),
          SizedBox(width: context.px(9)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [Flexible(child: Text(title, style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5)))), ?tag]),
                if (small != null) Text(small, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5))),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
    return ListPage(
      key: const ValueKey('notification-settings'),
      title: 'Notificaciones',
      subtitle: 'A la hora de cada actividad siempre te aviso.',
      children: [
        if (kIsWeb) ...[group([const WebNoticesTile()]), SizedBox(height: context.px(10))],
        group([
          row(
            Icons.check_rounded,
            'Recordatorio para marcar',
            key: const ValueKey('mark-reminder'),
            small: controller.markReminderOn
                ? '10 min después, si no la marcaste. Se apaga solo cuando marcas a tiempo.'
                : 'Lo activo si olvidas marcar seguido (30 % o más en 14 días).',
            tag: controller.markReminderOn
                ? Container(
                    key: const ValueKey('mark-reminder-temporary'),
                    margin: EdgeInsets.only(left: context.px(6)),
                    padding: context.pad(6, 1, 6, 1),
                    decoration: BoxDecoration(color: AppColors.amber.withValues(alpha: .18), borderRadius: BorderRadius.circular(99)),
                    child: Text('Temporal', style: AppText.caption.copyWith(color: const Color(0xFFC46A00), fontWeight: FontWeight.w800, fontSize: context.px(8.5))),
                  )
                : null,
            trailing: Switch(value: controller.markReminderOn, onChanged: null),
          ),
        ]),
        Padding(
          padding: EdgeInsets.only(top: context.px(14), bottom: context.px(4)),
          child: Text('Avisos antes de cada actividad', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: moody.textSecondary, fontWeight: FontWeight.w800, fontSize: context.px(10.5))),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _LeadWheel(key: const ValueKey('lead-first'), label: '1.º aviso', value: first, onChanged: (v) => controller.setLeads(v, v == null ? null : second)),
            SizedBox(width: context.px(6)),
            _LeadWheel(key: const ValueKey('lead-second'), label: '2.º aviso', value: second, enabled: first != null, onChanged: (v) => controller.setLeads(first, v)),
          ],
        ),
        SizedBox(height: context.px(12)),
        group([
          row(
            Icons.warning_amber_rounded,
            'Avisos importantes',
            small: 'Lo que quedó atrasado',
            trailing: Switch(key: const ValueKey('important-switch'), value: controller.importantNotices, onChanged: (v) => controller.setNoticeSwitches(important: v)),
          ),
          row(
            Icons.eco_rounded,
            'Ideas de Moody',
            small: 'Lo que encontré y tus logros',
            trailing: Switch(key: const ValueKey('ideas-switch'), value: controller.moodyIdeas, onChanged: (v) => controller.setNoticeSwitches(ideas: v)),
          ),
        ]),
      ],
    );
  }
}

/// Solo en la web: activar los avisos en este navegador y, si no se puede, qué
/// hacer.
class WebNoticesTile extends StatefulWidget {
  const WebNoticesTile({super.key, this.initial});

  /// Para las pruebas.
  final WebNoticeState? initial;

  @override
  State<WebNoticesTile> createState() => _WebNoticesTileState();
}

class _WebNoticesTileState extends State<WebNoticesTile> {
  WebNoticeState? _state;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _state = widget.initial;
    if (_state == null) _apply(WebNotices.state());
  }

  Future<void> _apply(Future<WebNoticeState> change) async {
    final next = await change;
    if (mounted) {
      setState(() {
        _state = next;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final state = _state;
    final line = switch (state) {
      null => 'Revisando…',
      WebNoticeState.on => 'Te llegan aunque la app esté cerrada.',
      WebNoticeState.off => 'Actívalos para que te lleguen aunque la app esté cerrada. Para entregarlos, el título y la hora de tus próximas actividades pasan por el servidor de avisos.',
      WebNoticeState.install => 'En el iPhone, primero toca Compartir › «Agregar a inicio» y abre MoodyDo desde ahí.',
      WebNoticeState.blocked => 'Están bloqueados. Permítelos en los ajustes del navegador para MoodyDo.',
      WebNoticeState.noServer => 'Esta versión se publicó sin el servidor de avisos.',
      WebNoticeState.unavailable => 'Este navegador no tiene avisos.',
    };
    final can = state == WebNoticeState.on || state == WebNoticeState.off || state == WebNoticeState.noServer;
    return Padding(
      key: const ValueKey('web-notices'),
      padding: context.pad(11, 9, 6, 9),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Avisos en este dispositivo', style: AppText.body.copyWith(color: moody.textPrimary, fontWeight: FontWeight.w700, fontSize: context.px(11.5))),
                Text(line, style: AppText.caption.copyWith(color: moody.textMuted, fontSize: context.px(9.5))),
              ],
            ),
          ),
          if (can)
            Switch(
              key: const ValueKey('web-notices-switch'),
              value: state == WebNoticeState.on,
              onChanged: _busy
                  ? null
                  : (value) {
                      // El permiso se pide aquí mismo, dentro del toque.
                      final change = value ? WebNotices.activate() : WebNotices.deactivate();
                      setState(() => _busy = true);
                      _apply(change);
                    },
            ),
        ],
      ),
    );
  }
}

/// `.wheel` del artifact: un aviso antes, con «Ninguno» arriba.
class _LeadWheel extends StatelessWidget {
  const _LeadWheel({super.key, required this.label, required this.value, required this.onChanged, this.enabled = true});

  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final moody = context.moody;
    final family = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    return Opacity(
      opacity: enabled ? 1 : .4,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Container(
          width: context.px(92),
          padding: context.pad(0, 6, 0, 4),
          decoration: BoxDecoration(color: Superficie.de(context), borderRadius: BorderRadius.circular(context.px(16)), boxShadow: Superficie.sombra(context)),
          child: Column(
            children: [
              Text(label, style: AppText.caption.copyWith(color: moody.textMuted, fontWeight: FontWeight.w800, fontSize: context.px(9))),
              SizedBox(
                height: context.px(72),
                child: CupertinoPicker(
                  itemExtent: context.px(22),
                  scrollController: FixedExtentScrollController(initialItem: kLeadOptions.indexOf(value).clamp(0, kLeadOptions.length - 1)),
                  selectionOverlay: Container(
                    margin: EdgeInsets.symmetric(horizontal: context.px(7)),
                    decoration: BoxDecoration(color: moody.textPrimary.withValues(alpha: .07), borderRadius: BorderRadius.circular(context.px(10))),
                  ),
                  onSelectedItemChanged: (i) => onChanged(kLeadOptions[i]),
                  children: [
                    for (final option in kLeadOptions)
                      Center(child: Text(leadLabel(option), style: TextStyle(fontFamily: family, color: moody.textPrimary, fontSize: context.px(12.5), fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
