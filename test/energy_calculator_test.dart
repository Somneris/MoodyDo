// Cubre: el cálculo base de energía: desgaste, costo y recuperación.
import 'package:flutter_test/flutter_test.dart';
import 'package:moodydo/algoritmo/gasto_de_energia.dart';
import 'package:moodydo/modelos/estado_de_energia.dart';
import 'package:moodydo/modelos/actividad.dart';

void main() {
  final start = DateTime(2026, 10, 7, 8);

  test('energy state accepts valid values and clamps both limits', () {
    expect(EnergyState(currentEnergy: 64, updatedAt: start).currentEnergy, 64);
    expect(EnergyState(currentEnergy: -10).currentEnergy, 0);
    expect(EnergyState(currentEnergy: 120).currentEnergy, 100);
  });

  test('higher task complexity has a higher estimated cost', () {
    const calculator = EnergyCalculator();
    expect(calculator.estimateTaskCost(_task(complexity: 1)), 5);
    expect(calculator.estimateTaskCost(_task(complexity: 5)), 25);
    expect(calculator.estimateTaskCost(_task(complexity: null)), 0);
  });

  test('elapsed time gradually reduces energy', () {
    const calculator = EnergyCalculator();
    final update = calculator.update(
      state: EnergyState(currentEnergy: 80, updatedAt: start),
      at: start.add(const Duration(hours: 2)),
    );

    expect(update.timeWear, 4);
    expect(update.energyAfter, 76);
  });

  test('reported mood modifies estimated task cost transparently', () {
    const calculator = EnergyCalculator();
    expect(
      calculator.estimateTaskCost(_task(complexity: 2, mood: Mood.happy)),
      8,
    );
    expect(
      calculator.estimateTaskCost(_task(complexity: 2, mood: Mood.neutral)),
      10,
    );
    expect(
      calculator.estimateTaskCost(_task(complexity: 2, mood: Mood.tired)),
      12.5,
    );
  });

  test('combines time wear, task mood cost, and recovery', () {
    const calculator = EnergyCalculator();
    final update = calculator.update(
      state: EnergyState(currentEnergy: 80, updatedAt: start),
      at: start.add(const Duration(hours: 2)),
      completedTask: _task(complexity: 3, mood: Mood.stressed, id: 'task-1'),
      recoveryDuration: const Duration(minutes: 30),
      observedTaskCost: 17,
    );

    expect(update.energyBefore, 80);
    expect(update.timeWear, 4);
    expect(update.estimatedTaskCost, 18.75);
    expect(update.recovery, 2.5);
    expect(update.energyAfter, 59.75);
    expect(update.taskId, 'task-1');
    expect(update.observedTaskCost, 17);
  });

  test('energy never falls below zero or rises above one hundred', () {
    const calculator = EnergyCalculator();
    final depleted = calculator.update(
      state: EnergyState(currentEnergy: 1, updatedAt: start),
      at: start.add(const Duration(hours: 10)),
      completedTask: _task(complexity: 10, mood: Mood.stressed),
    );
    final restored = calculator.update(
      state: EnergyState(currentEnergy: 99, updatedAt: start),
      at: start.add(const Duration(hours: 2)),
      recoveryDuration: const Duration(hours: 2),
    );

    expect(depleted.energyAfter, 0);
    expect(restored.energyAfter, 100);
  });
}

Task _task({int? complexity, Mood? mood, String? id}) =>
    Task(id: id, title: 'Tarea de prueba', complexity: complexity, mood: mood);
