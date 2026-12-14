import 'package:flutter_test/flutter_test.dart';
import 'package:pro_z/core/experience_grade.dart';

void main() {
  test('Each grade includes both endpoints', () {
    for (final (low, high, grade) in [
      (0, 29, 'D0'),
      (30, 39, 'D+'),
      (40, 49, 'C0'),
      (50, 59, 'C+'),
      (60, 69, 'B0'),
      (70, 79, 'B+'),
      (80, 95, 'A0'),
      (96, 100, 'A+'),
    ]) {
      for (final points in [low, high]) {
        expect(experienceGrade(points.toDouble()), (
          points: points,
          grade: grade,
        ));
      }
    }
  });

  test('Rounding precedes grading', () {
    expect(experienceGrade(95.49), (points: 95, grade: 'A0'));
    expect(experienceGrade(95.5), (points: 96, grade: 'A+'));
    expect(experienceGrade(95.7), (points: 96, grade: 'A+'));
  });
}
