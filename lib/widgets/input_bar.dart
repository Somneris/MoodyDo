import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/task.dart';
import '../services/input_interpreter_service.dart';
import '../theme/app_theme.dart';
import 'input_details.dart';
import 'input_preview.dart';

class InputBar extends StatefulWidget {
  const InputBar({super.key, required this.onSave, this.onRecommend});

  final ValueChanged<Task> onSave;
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
      durationMinutes: _manualDuration ?? base.durationMinutes,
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
    });
  }

  Future<void> _confirmSave() async {
    if (!_hasContent || _saving) return;
    _focusNode.unfocus();
    setState(() => _saving = true);
    await Future.delayed(const Duration(milliseconds: 300));
    widget.onSave(_draft);
    if (!mounted) return;
    _clearAll();
    setState(() => _saving = false);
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
    return AnimatedScale(
      scale: _saving ? 0.96 : 1,
      duration: AppMotion.duration(context, const Duration(milliseconds: 260)),
      curve: Curves.easeOutCubic,
      child: Container(
        key: const ValueKey('task-input-bar'),
        decoration: AppSurfaces.raised(context, radius: 20, depth: 4),
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
        child: Row(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => setState(() {
                  _type = _type == TaskType.task
                      ? TaskType.event
                      : TaskType.task;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _type == TaskType.task
                        ? const Color(0xFFE5F4EF)
                        : const Color(0xFFE8F2F8),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(
                              scale: Tween<double>(begin: 0.75, end: 1).animate(
                                CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.easeOutBack,
                                ),
                              ),
                              child: FadeTransition(
                                opacity: animation,
                                child: child,
                              ),
                            ),
                        child: Icon(
                          _type == TaskType.task
                              ? Icons.check_box_rounded
                              : Icons.calendar_month_rounded,
                          key: ValueKey(_type),
                          size: 17,
                          color: AppColors.blueDeep,
                        ),
                      ),
                      const SizedBox(width: 6),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.15),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: Text(
                          _type == TaskType.task ? 'Tarea' : 'Evento',
                          key: ValueKey('label-$_type'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.blueDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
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
                style: AppText.body.copyWith(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                decoration: const InputDecoration(
                  hintText: 'Escribe una tarea...',
                  hintStyle: AppText.body,
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_hasContent)
              IconButton(
                tooltip: 'Detalles de tarea',
                onPressed: _saving ? null : _showTaskDetails,
                icon: const Icon(Icons.tune_rounded),
                color: AppColors.blueDeep,
              ),
            if (_hasContent && widget.onRecommend != null)
              IconButton(
                tooltip: 'Buscar horarios recomendados',
                onPressed: _saving ? null : _requestRecommendation,
                icon: const Icon(Icons.auto_awesome_rounded),
                color: AppColors.blueDeep,
              ),
            GestureDetector(
              onTap: _confirmSave,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF52BFA4),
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
      ),
    );
  }
}
