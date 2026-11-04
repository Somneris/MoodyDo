// Cubre: la persistencia local del perfil y su compatibilidad con datos antiguos.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/models/user_profile.dart';
import 'package:moodydo/services/user_profile_repository.dart';

void main() {
  test(
    'profile preferences and prepared history survive repository reloads',
    () async {
      final storage = _MemoryUserProfileStorage();
      final repository = UserProfileRepository(storage: storage);
      final updatedAt = DateTime(2026, 10, 1, 9);
      final workHours = WeeklyTimeRange(
        weekdays: {Weekday.monday, Weekday.wednesday},
        startMinuteOfDay: 9 * 60,
        endMinuteOfDay: 17 * 60,
      );
      final profile = UserProfile(
        context: UserContext.studentAndWorker,
        usualAvailability: [workHours],
        preferredTimeRanges: [
          WeeklyTimeRange(
            weekdays: {Weekday.tuesday},
            startMinuteOfDay: 10 * 60,
            endMinuteOfDay: 12 * 60,
          ),
        ],
        avoidedTimeRanges: [
          WeeklyTimeRange(
            weekdays: {Weekday.sunday},
            startMinuteOfDay: 20 * 60,
            endMinuteOfDay: 22 * 60,
          ),
        ],
        perceivedHighEnergyPeriods: [workHours],
        fixedRoutines: [FixedRoutine(name: 'Trabajo', timeRange: workHours)],
        taskDistributionPreferences: const TaskDistributionPreferences(
          spreadTasksAcrossDay: true,
          preferredBreakMinutes: 15,
        ),
        history: UserProfileHistory(
          hourlyEnergyPatterns: [
            HourlyEnergyPattern(
              weekday: Weekday.monday,
              hourOfDay: 10,
              averageEnergy: 0.8,
              sampleCount: 4,
              updatedAt: updatedAt,
            ),
          ],
          taskTimeCompatibility: [
            TaskTimeCompatibility(
              taskCategory: 'Estudio',
              hourOfDay: 10,
              compatibility: 0.75,
              sampleCount: 3,
              updatedAt: updatedAt,
            ),
          ],
          durationHistory: [
            TaskDurationHistory(
              taskCategory: 'Estudio',
              averageEstimatedMinutes: 45,
              averageActualMinutes: 55,
              sampleCount: 5,
              updatedAt: updatedAt,
            ),
          ],
          completionBehavior: CompletionBehaviorHistory(
            completedTaskCount: 8,
            incompleteTaskCount: 2,
            updatedAt: updatedAt,
          ),
          feedbackAdjustments: [
            ProfileFeedbackAdjustment(
              type: ProfileAdjustmentType.taskDuration,
              target: 'Estudio',
              adjustment: 10,
              sampleCount: 5,
              updatedAt: updatedAt,
            ),
          ],
        ),
      );

      await repository.saveProfile(profile);
      final restored = await UserProfileRepository(
        storage: storage,
      ).loadProfile();

      expect(restored, isNotNull);
      expect(restored!.context, UserContext.studentAndWorker);
      expect(restored.usualAvailability.single.weekdays, {
        Weekday.monday,
        Weekday.wednesday,
      });
      expect(restored.preferredTimeRanges.single.startMinuteOfDay, 600);
      expect(restored.avoidedTimeRanges.single.endMinuteOfDay, 1320);
      expect(restored.fixedRoutines.single.name, 'Trabajo');
      expect(restored.taskDistributionPreferences.spreadTasksAcrossDay, isTrue);
      expect(restored.taskDistributionPreferences.preferredBreakMinutes, 15);
      expect(restored.history.hourlyEnergyPatterns.single.averageEnergy, 0.8);
      expect(restored.history.taskTimeCompatibility.single.compatibility, 0.75);
      expect(restored.history.durationHistory.single.averageActualMinutes, 55);
      expect(restored.history.completionBehavior?.completedTaskCount, 8);
      expect(
        restored.history.feedbackAdjustments.single.type,
        ProfileAdjustmentType.taskDuration,
      );
      expect(restored.history.feedbackAdjustments.single.updatedAt, updatedAt);
    },
  );

  test(
    'profile repository returns null when no profile has been saved',
    () async {
      final profile = await UserProfileRepository(
        storage: _MemoryUserProfileStorage(),
      ).loadProfile();

      expect(profile, isNull);
    },
  );
}

class _MemoryUserProfileStorage implements UserProfileStorage {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}
