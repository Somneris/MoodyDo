import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task.dart';
import '../services/input_interpreter_service.dart';
import '../theme/app_theme.dart';
import 'input_details.dart';
import 'input_preview.dart';

class InputBar extends StatefulWidget {
  const InputBar({super.key, required this.onSave, this.onRecommend});

  final Future<bool> Function(Task task) onSave;
  final Future<bool> Function(Task task)? onRecommend;

  @override
  State<InputBar> createState() => _InputBarState();
}

class _InputBarState extends State<InputBar> {
  final _controller = TextEditingController();
  final _interpreter = InputInterpreterService();
  final _focusNode = FocusNode();

  TaskType _type = TaskType.task;
  bool _saving = false;
  bool _hasManualDate = false;
  bool _hasManualTime = false;
  DateTime? _manualDate;
  int? _manualHour;
  int? _manualMinute;
  String? _manualCategory;
  int? _manualPriority;
  Mood? _manualMood;
  int? _manualDuration;
  TaskSchedulingFlexibility? _manualFlexibility;

  bool get _hasContent => _controller.text.trim().isNotEmpty;

  Task get _draft {
    final base = _interpreter.interpret(_hasContent ? _controller.text : ' ');
    return Task(
      id: base.id,
      title: base.title,
      type: _type,
      scheduledDate: _hasManualDate ? _manualDate : base.scheduledDate,
      scheduledHour: _hasManualTime ? _manualHour : base.scheduledHour,
      scheduledMinute: _hasManualTime ? _manualMinute : base.scheduledMinute,
      deadline: base.deadline,
      importance: _manualPriority ?? base.importance,
      complexity: base.complexity,
      satisfaction: base.satisfaction,
      mood: _manualMood ?? base.mood,
      // Los eventos muestran por defecto 60 min (visible y editable); las
      // tareas pueden quedar sin duración.
      durationMinutes: _manualDuration ??
          base.durationMinutes ??
          (_type == TaskType.event ? 60 : null),
      category: _manualCategory ?? base.category,
      generatedByAlgorithm: base.generatedByAlgorithm,
      aiReason: base.aiReason,
      schedulingFlexibility: _manualFlexibility ?? base.schedulingFlexibility,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clearAll() {
    _controller.clear();
    setState(() {
      _hasManualDate = false;
      _hasManualTime = false;
      _manualDate = null;
      _manualHour = null;
      _manualMinute = null;
      _manualCategory = null;
      _manualPriority = null;
      _manualMood = null;
      _manualDuration = null;
      _manualFlexibility = null;
      _type = TaskType.task;
    });
  }

  Future<void> _confirmSave() async {
    if (!_hasContent || _saving) return;
    final draft = _draft;
    if (draft.type == TaskType.event &&
        (draft.scheduledDate == null || draft.scheduledHour == null)) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Un evento necesita fecha y hora. Elígelas en los detalles.')));
      await _showTaskDetails();
      return;
    }
    _focusNode.unfocus();
    setState(() => _saving = true);
    try {
      final saved = await widget.onSave(_draft);
      if (saved && mounted) _clearAll();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _requestRecommendation() async {
    final callback = widget.onRecommend;
    if (!_hasContent || _saving || callback == null) return;
    _focusNode.unfocus();
    setState(() => _saving = true);
    try {
      final saved = await callback(_draft);
      if (saved && mounted) _clearAll();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showTaskDetails() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 620,
            maxHeight: MediaQuery.sizeOf(dialogContext).height * 0.82,
          ),
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              void updateDraft(VoidCallback update) {
                setState(update);
                setDialogState(() {});
              }

              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  20 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Detalles de la tarea',
                        style: AppText.cardTitle,
                      ),
                    ),
                    const SizedBox(height: 12),
                    InputPreview(
                      task: _draft,
                      onRemoveDate: () => updateDraft(() {
                        _hasManualDate = true;
                        _manualDate = null;
                      }),
                      onRemoveTime: () => updateDraft(() {
                        _hasManualTime = true;
                        _manualHour = null;
                        _manualMinute = null;
                      }),
                      onRemoveCategory: () =>
                          updateDraft(() => _manualCategory = null),
                      onRemovePriority: () =>
                          updateDraft(() => _manualPriority = null),
                      onRemoveMood: () => updateDraft(() => _manualMood = null),
                      onRemoveDuration: () =>
                          updateDraft(() => _manualDuration = null),
                      onRemoveFlexibility: () =>
                          updateDraft(() => _manualFlexibility = null),
                    ),
                    const SizedBox(height: 10),
                    InputDetails(
                      date: _draft.scheduledDate,
                      hour: _draft.scheduledHour,
                      minute: _draft.scheduledMinute,
                      category: _manualCategory,
                      priority: _manualPriority,
                      mood: _manualMood,
                      durationMinutes: _manualDuration,
                      flexibility: _manualFlexibility,
                      onDateSelected: (date) => updateDraft(() {
                        _hasManualDate = true;
                        _manualDate = date;
                      }),
                      onTimeSelected: (time) => updateDraft(() {
                        _hasManualTime = true;
                        _manualHour = time.hour;
                        _manualMinute = time.minute;
                      }),
                      onDateRemoved: () => updateDraft(() {
                        _hasManualDate = true;
                        _manualDate = null;
                      }),
                      onTimeRemoved: () => updateDraft(() {
                        _hasManualTime = true;
                        _manualHour = null;
                        _manualMinute = null;
                      }),
                      onCategorySelected: (value) =>
                          updateDraft(() => _manualCategory = value),
                      onPrioritySelected: (value) =>
                          updateDraft(() => _manualPriority = value),
                      onMoodSelected: (value) =>
                          updateDraft(() => _manualMood = value),
                      onDurationSelected: (value) =>
                          updateDraft(() => _manualDuration = value),
                      onDurationRemoved: () =>
                          updateDraft(() => _manualDuration = null),
                      onFlexibilitySelected: (value) =>
                          updateDraft(() => _manualFlexibility = value),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Listo'),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _focusNode.unfocus();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TextFieldTapRegion(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: AppMotion.duration(
                context,
                const Duration(milliseconds: 280),
              ),
              curve: Curves.easeOutCubic,
              alignment: Alignment.bottomCenter,
              child: AnimatedSwitcher(
                duration: AppMotion.duration(
                  context,
                  const Duration(milliseconds: 240),
                ),
                reverseDuration: AppMotion.duration(
                  context,
                  const Duration(milliseconds: 200),
                ),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.12),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: _hasContent
                    ? Column(
                        key: const ValueKey('input-extras'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 620,
                                ),
                                child: InputPreview(
                                  task: _draft,
                                  onRemoveDate: () => setState(() {
                                    _hasManualDate = true;
                                    _manualDate = null;
                                  }),
                                  onRemoveTime: () => setState(() {
                                    _hasManualTime = true;
                                    _manualHour = null;
                                    _manualMinute = null;
                                  }),
                                  onRemoveCategory: () =>
                                      setState(() => _manualCategory = null),
                                  onRemovePriority: () =>
                                      setState(() => _manualPriority = null),
                                  onRemoveMood: () =>
                                      setState(() => _manualMood = null),
                                  onRemoveDuration: () =>
                                      setState(() => _manualDuration = null),
                                  onRemoveFlexibility: () =>
                                      setState(() => _manualFlexibility = null),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      )
                    : const SizedBox.shrink(key: ValueKey('input-empty')),
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final moody = context.moody;
    final isTask = _type == TaskType.task;
    final duration = AppMotion.duration(context, const Duration(milliseconds: 260));
    return AnimatedScale(
      scale: _saving ? 0.97 : 1,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: Container(
        key: const ValueKey('task-input-bar'),
        decoration: AppSurfaces.raised(context, radius: 30, depth: 4, outlined: true),
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        child: Row(
          children: [
            Tooltip(
              message: isTask ? 'Cambiar a evento' : 'Cambiar a tarea',
              child: Material(
                color: AppColors.electricBlue.withValues(alpha: moody.isDark ? 0.22 : 0.12),
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => setState(() => _type = isTask ? TaskType.event : TaskType.task),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.blue.withValues(alpha: 0.6)),
                          ),
                          child: AnimatedSwitcher(
                            duration: duration,
                            transitionBuilder: (child, animation) => RotationTransition(
                              turns: Tween(begin: 0.75, end: 1.0).animate(animation),
                              child: FadeTransition(opacity: animation, child: child),
                            ),
                            child: Icon(
                              isTask ? Icons.add_rounded : Icons.calendar_month_rounded,
                              key: ValueKey(_type),
                              size: 20,
                              color: moody.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnimatedSwitcher(
                          duration: duration,
                          child: Text(
                            isTask ? 'Tarea' : 'Evento',
                            key: ValueKey('label-$_type'),
                            style: AppText.pill.copyWith(color: moody.textPrimary, fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.sentences,
                onTapOutside: (_) => _focusNode.unfocus(),
                onSubmitted: (_) => _confirmSave(),
                onChanged: (_) => setState(() {}),
                style: AppText.body.copyWith(color: moody.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Escribe una tarea o evento...',
                  hintStyle: AppText.body.copyWith(color: moody.textMuted),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                ),
              ),
            ),
            if (_hasContent)
              IconButton(
                tooltip: 'Detalles de tarea',
                onPressed: _saving ? null : _showTaskDetails,
                icon: const Icon(Icons.tune_rounded),
                color: moody.textSecondary,
              ),
            if (_hasContent && widget.onRecommend != null && _type == TaskType.task)
              IconButton(
                tooltip: 'Buscar horarios recomendados',
                onPressed: _saving ? null : _requestRecommendation,
                icon: const Icon(Icons.auto_awesome_rounded),
                color: AppColors.cyan,
              ),
            Tooltip(
              message: 'Guardar',
              child: GestureDetector(
                onTap: _confirmSave,
                child: AnimatedContainer(
                  duration: duration,
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _hasContent
                        ? AppGradients.leaf
                        : LinearGradient(colors: [
                            AppColors.leafDeep.withValues(alpha: 0.75),
                            AppColors.leafDeep.withValues(alpha: 0.6),
                          ]),
                    boxShadow: [
                      BoxShadow(color: Color.lerp(AppColors.leafDeep, Colors.black, 0.5)!, offset: const Offset(0, 2)),
                    ],
                  ),
                  child: const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
