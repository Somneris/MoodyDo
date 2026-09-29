import 'package:flutter/material.dart';
import '../algorithm/greeting_engine.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';
import '../widgets/floating_input_bar.dart';
import '../widgets/greeting_header.dart';
import '../widgets/leaf_logo.dart';
import '../widgets/summary_cards_row.dart';
import '../widgets/task_timeline_card.dart';
import '../widgets/top_nav_menu.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _pageController = PageController(initialPage: 1);
  int _pageIndex = 1;

  // Datos de ejemplo — se reemplazan por TaskRepository + algoritmo real.
  final List<Task> _tasks = [
    Task(
      id: '1',
      title: 'Informe de redes',
      scheduledDate: DateTime.now(),
      scheduledHour: 10,
      scheduledMinute: 0,
      durationMinutes: 105,
      importance: 3,
      mood: Mood.happy,
      category: 'Trabajo',
    ),
    Task(
      id: '2',
      title: 'Reunión de equipo',
      type: TaskType.event,
      scheduledDate: DateTime.now(),
      scheduledHour: 11,
      scheduledMinute: 30,
      durationMinutes: 30,
      importance: 2,
      mood: Mood.neutral,
      generatedByAlgorithm: true,
      aiReason:
          'La IA la ha priorizado porque es una buena oportunidad para avanzar '
          'en el proyecto y mantener la comunicación con el equipo antes del almuerzo.',
    ),
    Task(
      id: '3',
      title: 'Bocetos de diseño',
      scheduledDate: DateTime.now(),
      scheduledHour: 13,
      scheduledMinute: 0,
      durationMinutes: 60,
      importance: 2,
      mood: Mood.fun,
      category: 'Diseño',
    ),
    Task(
      id: '4',
      title: 'Rutina de ejercicio',
      scheduledDate: DateTime.now(),
      scheduledHour: 18,
      scheduledMinute: 0,
      durationMinutes: 45,
      importance: 1,
      mood: Mood.happy,
      category: 'Deporte',
    ),
  ];

  void _goTo(int index) {
    setState(() => _pageIndex = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  void _addTask(Task draft) {
    setState(() {
      _tasks.add(draft.copyWith(id: DateTime.now().microsecondsSinceEpoch.toString()));
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = NowSelector_currentOrNext(_tasks);
    final upcoming = _tasks.where((t) => t.id != now?.id).toList();

    final dayContext = DayContext(pendingToday: _tasks.length, streakDays: 2);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: TopNavMenu(
                      selectedIndex: _pageIndex,
                      onSelect: _goTo,
                      onSearchTap: () {},
                    ),
                  ),
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      onPageChanged: (i) => setState(() => _pageIndex = i),
                      children: [
                        const _PlaceholderScreen(
                          icon: Icons.star_rounded,
                          title: 'Favoritos',
                        ),
                        _buildHome(now, upcoming, dayContext),
                        const _PlaceholderScreen(
                          icon: Icons.calendar_month_rounded,
                          title: 'Calendario',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 10,
                child: FloatingInputBar(onSave: _addTask),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHome(Task? now, List<Task> upcoming, DayContext dayContext) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 170),
      children: [
        GreetingHeader(userName: 'Santiago', context_: dayContext),
        const SizedBox(height: 18),
        SummaryCardsRow(
          pendingCount: 3,
          mostImportant: now,
          streakDays: dayContext.streakDays,
          doneToday: 3,
          totalToday: 5,
          onMostImportantTap: () {},
          onTodayTap: () {},
        ),
        const SizedBox(height: 22),
        const SectionPill(label: 'Ahora'),
        const SizedBox(height: 10),
        now == null ? const FreeNowCard() : TaskTimelineCard(task: now),
        const SizedBox(height: 22),
        const SectionPill(label: 'Luego'),
        const SizedBox(height: 10),
        for (var i = 0; i < upcoming.length; i++) ...[
          TaskTimelineCard(
            task: upcoming[i],
            accentTop: i.isEven ? AppColors.blue : AppColors.green,
            accentBottom: i.isEven ? AppColors.green : AppColors.blue,
          ),
          if (i != upcoming.length - 1) const SizedBox(height: 14),
        ],
      ],
    );
  }
}

/// Helper libre (no atado a NowSelector como método estático de instancia)
/// para dejar clara la frontera con el futuro algoritmo real.
// ignore: non_constant_identifier_names
Task? NowSelector_currentOrNext(List<Task> tasks) => NowSelector.currentOrNext(tasks);

class _PlaceholderScreen extends StatelessWidget {
  const _PlaceholderScreen({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LeafLogo(size: 46),
          const SizedBox(height: 14),
          Icon(icon, size: 30, color: AppColors.blue),
          const SizedBox(height: 8),
          Text(title, style: AppText.headline.copyWith(fontSize: 22)),
          const SizedBox(height: 6),
          const Text('Próximamente en este sprint', style: AppText.body),
        ],
      ),
    );
  }
}
