/// Use the displayed integer for both the score and its letter grade.
({int points, String grade}) experienceGrade(double score) {
  final points = score.clamp(0, 100).round();
  final grade = switch (points) {
    >= 96 => 'A+',
    >= 80 => 'A0',
    >= 70 => 'B+',
    >= 60 => 'B0',
    >= 50 => 'C+',
    >= 40 => 'C0',
    >= 30 => 'D+',
    _ => 'D0',
  };
  return (points: points, grade: grade);
}
