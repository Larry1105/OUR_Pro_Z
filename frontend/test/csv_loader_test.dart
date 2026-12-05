import 'package:flutter_test/flutter_test.dart';
import 'package:pro_z/services/csv_loader.dart';

void main() {
  group('CsvDatasetLoader', () {
    test('parses quoted commas and BOM correctly', () {
      const sample =
          '\uFEFF번호,공모전명,접수 날짜 (기간),주최사 (주관사),분야,참가 대상,주요 시상 (1등 기준)\r\n'
          '1,테스트 공모전,2026-11-10 ~ 2026-11-23,"주최A, 주최B",IT/AI,"대학생, 일반인","1,000만 원"\r\n';
      final contests = CsvDatasetLoader.parseContests(sample);
      expect(contests, hasLength(1));
      expect(contests.first.title, '테스트 공모전');
      expect(contests.first.organizer, '주최A, 주최B');
      expect(contests.first.prize, '1,000만 원');
      expect(contests.first.startDate, DateTime(2026, 11, 10));
      expect(contests.first.endDate, DateTime(2026, 11, 23));
      expect(contests.first.isActiveOn(DateTime(2026, 11, 15)), isTrue);
      expect(contests.first.isDeadlineOn(DateTime(2026, 11, 23)), isTrue);
      expect(contests.first.isActiveOn(DateTime(2026, 11, 24)), isFalse);
    });

    test('groups universities by campus and deduplicates departments', () {
      const sample = '대학명,캠퍼스,시도,시군구,학과명,학과상태,포함기준,연도,약칭\n'
          '가야대학교(김해),김해,경상남도,김해시,간호학과,기존,등재,2025,가야대\n'
          '가야대학교(김해),김해,경상남도,김해시,물리치료학과,기존,등재,2025,가야대\n'
          '가천대학교,,경기도,성남시,컴퓨터공학과,기존,등재,2025,가천대\n';
      final univs = CsvDatasetLoader.parseUniversities(sample);
      expect(univs, hasLength(2));
      final gaya = univs.firstWhere((u) => u.universityName.contains('가야'));
      expect(gaya.departments, ['간호학과', '물리치료학과']);
      final gachon = univs.firstWhere((u) => u.universityName.contains('가천'));
      expect(gachon.departments, ['컴퓨터공학과']);
    });

    test('parses national certification catalog', () {
      const sample = '번호,자격증명,자격구분,직무분야,등급,체감난이도,난이도점수(5점만점),주요직무_및_활용\n'
          '1,정보처리기사,국가기술자격,정보통신,기사,중상,3,소프트웨어 개발\n';
      final certs = CsvDatasetLoader.parseCertifications(sample);
      expect(certs, hasLength(1));
      expect(certs.first.name, '정보처리기사');
      expect(certs.first.difficultyScore, 3.0);
    });
  });
}
