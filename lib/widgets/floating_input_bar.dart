import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/task.dart';
import '../services/input_interpreter_service.dart';
import '../theme/app_theme.dart';
//import 'leaf_logo.dart';

/// Campo activo que el usuario está ajustando manualmente en la isla.
enum _ManualField { none, category, date, priority, mood }

/// La "isla dinámica" de creación de tareas/eventos. Se alarga hacia
/// arriba según el contenido:
///   1) burbuja grande = preview de lo que el intérprete + el usuario
//      han definido hasta ahora (icono check/calendario + título + tags)
///   2) fila de iconos para ajustar manualmente cada campo, que al
//      presionar uno colapsa el resto y muestra las opciones de ese
///      campo con una X para cancelar.
///   3) barra inferior fija: selector Tarea/Evento, texto, adjuntar, enviar.
class FloatingInputBar extends StatefulWidget {
  const FloatingInputBar({super.key, required this.onSave});

  final ValueChanged<Task> onSave;

  @override
  State<FloatingInputBar> createState() => _FloatingInputBarState();
}

class _FloatingInputBarState extends State<FloatingInputBar>
    with SingleTickerProviderStateMixin {
  final _controller = TextEditingController();
  final _interpreter = InputInterpreterService();
  final _focusNode = FocusNode();

  TaskType _type = TaskType.task;
  _ManualField _activeField = _ManualField.none;
  bool _saving = false;

  String? _manualCategory;
  String? _manualDateLabel;
  int? _manualPriority; // 1,2,3
  Mood? _manualMood;

  Task get _draft {
    final base = _interpreter.interpret(_controller.text.trim().isEmpty
        ? ' '
        : _controller.text);
    return base.copyWith(
      type: _type,
      importance: _manualPriority ?? base.importance,
      mood: _manualMood,
      category: _manualCategory,
    );
  }

  bool get _hasContent => _controller.text.trim().isNotEmpty;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clearAll() {
    setState(() {
      _controller.clear();
      _manualCategory = null;
      _manualDateLabel = null;
      _manualPriority = null;
      _manualMood = null;
      _activeField = _ManualField.none;
    });
  }

  Future<void> _confirmSave() async {
    if (!_hasContent) return;
    _focusNode.unfocus();
    setState(() => _saving = true);
    await Future.delayed(const Duration(milliseconds: 420));
    widget.onSave(_draft);
    _clearAll();
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
          _focusNode.unfocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TextFieldTapRegion(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: AnimatedScale(
              scale: _saving ? 0.85 : 1,
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeInBack,
              child: AnimatedOpacity(
                opacity: _saving ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_hasContent) _buildPreviewBubble(),
                    if (_hasContent) const SizedBox(height: 8),
                    if (_hasContent) _buildManualRow(),
                    if (_hasContent) const SizedBox(height: 8),
                    _buildBottomBar(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // BURBUJA DE PREVIEW ----------------------------------------------------

  Widget _buildPreviewBubble() {
    final draft = _draft;
    final tags = <Widget>[];

    if (_manualCategory != null) {
      tags.add(_RemovableTag(
        label: _manualCategory!,
        color: AppColors.blue,
        onRemove: () => setState(() => _manualCategory = null),
      ));
    }
    if (draft.scheduledDate != null || _manualDateLabel != null) {
      tags.add(_RemovableTag(
        label: _manualDateLabel ?? _formatDate(draft.scheduledDate!),
        color: AppColors.blue,
        onRemove: () => setState(() => _manualDateLabel = null),
      ));
    }
    final priorityLabel = switch (draft.importance) {
      3 => 'Alta',
      2 => 'Media',
      1 => 'Fácil',
      _ => null,
    };
    if (priorityLabel != null) {
      tags.add(_RemovableTag(
        label: priorityLabel,
        color: AppColors.green,
        onRemove: () => setState(() => _manualPriority = null),
      ));
    }
    if (_manualMood != null) {
      tags.add(_RemovableTag(
        label: _moodLabel(_manualMood!),
        color: AppColors.moodFun,
        onRemove: () => setState(() => _manualMood = null),
      ));
    }

    return GlassCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(14),
      strong: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _type == TaskType.task
                    ? Icons.check_box_rounded
                    : Icons.calendar_month_rounded,
                color: AppColors.blue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  draft.title.isEmpty ? _controller.text.trim() : draft.title,
                  style: AppText.cardTitle,
                ),
              ),
            ],
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: tags),
          ],
        ],
      ),
    );
  }

  // FILA / PICKERS DE AJUSTE MANUAL ---------------------------------------

  Widget _buildManualRow() {
    if (_activeField != _ManualField.none) {
      return GlassCard(
        borderRadius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(child: _buildPickerOptions()),
            GestureDetector(
              onTap: () => setState(() => _activeField = _ManualField.none),
              child: const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.close_rounded, color: AppColors.textMuted, size: 20),
              ),
            ),
          ],
        ),
      );
    }

    return GlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _ManualIconButton(
            icon: Icons.list_alt_rounded,
            onTap: () => setState(() => _activeField = _ManualField.category),
          ),
          _ManualIconButton(
            icon: Icons.calendar_today_rounded,
            onTap: () => setState(() => _activeField = _ManualField.date),
          ),
          _ManualIconButton(
            icon: Icons.flag_rounded,
            onTap: () => setState(() => _activeField = _ManualField.priority),
          ),
          _ManualIconButton(
            icon: Icons.emoji_emotions_rounded,
            onTap: () => setState(() => _activeField = _ManualField.mood),
          ),
        ],
      ),
    );
  }

  Widget _buildPickerOptions() {
    switch (_activeField) {
      case _ManualField.category:
        return _optionsRow(['Personal', 'Trabajo', 'Estudio'], (v) {
          setState(() {
            _manualCategory = v;
            _activeField = _ManualField.none;
          });
        });
      case _ManualField.date:
        return _optionsRow(['Hoy', 'Mañana', 'Viernes'], (v) {
          setState(() {
            _manualDateLabel = v;
            _activeField = _ManualField.none;
          });
        });
      case _ManualField.priority:
        return _optionsRow(['Alta', 'Media', 'Fácil'], (v) {
          setState(() {
            _manualPriority = v == 'Alta' ? 3 : (v == 'Media' ? 2 : 1);
            _activeField = _ManualField.none;
          });
        });
      case _ManualField.mood:
        return Row(
          children: Mood.values.map((m) {
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() {
                  _manualMood = m;
                  _activeField = _ManualField.none;
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(_moodEmoji(m), style: const TextStyle(fontSize: 20)),
                ),
              ),
            );
          }).toList(),
        );
      case _ManualField.none:
        return const SizedBox.shrink();
    }
  }

  Widget _optionsRow(List<String> options, ValueChanged<String> onPick) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: options.map((o) {
        return GestureDetector(
          onTap: () => onPick(o),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.blue.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(o,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.blueDeep)),
          ),
        );
      }).toList(),
    );
  }

  // BARRA INFERIOR ----------------------------------------------------------

  Widget _buildBottomBar() {
    return GlassCard(
      key: const ValueKey('task-input-bar'),
      borderRadius: 30,
      strong: true,
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => setState(() {
              _type = _type == TaskType.task ? TaskType.event : TaskType.task;
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.blue.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_type == TaskType.task ? 'Tarea' : 'Evento',
                      style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.blueDeep)),
                  const Icon(Icons.expand_more_rounded, size: 16, color: AppColors.blueDeep),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              textInputAction: TextInputAction.done,
              onTapOutside: (_) => _focusNode.unfocus(),
              onSubmitted: (_) => _confirmSave(),
              onChanged: (_) => setState(() {}),
              style: AppText.body.copyWith(color: AppColors.textPrimary),
              decoration: const InputDecoration(
                hintText: 'Escribe una tarea...',
                hintStyle: AppText.body,
                border: InputBorder.none,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.attach_file_rounded, color: AppColors.textMuted),
            onPressed: () {},
          ),
          GestureDetector(
            onTap: _confirmSave,
            child: Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppGradients.sendButton,
              ),
              child: Icon(
                _hasContent ? Icons.eco_rounded : Icons.send_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime d) {
    const days = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    final label = days[d.weekday - 1];
    final yy = d.year.toString().substring(2);
    return '$label ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/$yy';
  }

  String _moodLabel(Mood m) => switch (m) {
        Mood.happy => 'Feliz',
        Mood.fun => 'Divertido',
        Mood.tired => 'Cansado',
        Mood.stressed => 'Estresado',
        Mood.neutral => 'Meh',
      };

  String _moodEmoji(Mood m) => switch (m) {
        Mood.happy => '😊',
        Mood.fun => '🤩',
        Mood.tired => '😴',
        Mood.stressed => '😣',
        Mood.neutral => '😐',
      };
}

class _ManualIconButton extends StatelessWidget {
  const _ManualIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.green.withValues(alpha: 0.10),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 19, color: AppColors.greenDeep),
      ),
    );
  }
}

class _RemovableTag extends StatelessWidget {
  const _RemovableTag({
    required this.label,
    required this.color,
    required this.onRemove,
  });

  final String label;
  final Color color;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 10, right: 4, top: 4, bottom: 4),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close_rounded, size: 14, color: color),
          ),
        ],
      ),
    );
  }
}
