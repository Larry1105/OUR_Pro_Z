import 'package:flutter/services.dart' show rootBundle;

import '../models/demo_models.dart';

/// Pure-Dart RFC-4180 CSV parser handling BOM, quoted fields with commas,
/// escaped double quotes (`""`), and CRLF/LF line endings.
List<List<String>> parseCsv(String raw) {
  final input = raw.startsWith('\uFEFF') ? raw.substring(1) : raw;
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < input.length && input[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(ch);
      }
    } else {
      if (ch == '"') {
        inQuotes = true;
      } else if (ch == ',') {
        row.add(field.toString().trim());
        field.clear();
      } else if (ch == '\r') {
        if (i + 1 < input.length && input[i + 1] == '\n') {
          i++;
        }
        row.add(field.toString().trim());
        field.clear();
        if (row.any((cell) => cell.isNotEmpty)) {
          rows.add(row);
        }
        row = <String>[];
      } else if (ch == '\n') {
        row.add(field.toString().trim());
        field.clear();
        if (row.any((cell) => cell.isNotEmpty)) {
          rows.add(row);
        }
        row = <String>[];
      } else {
        field.write(ch);
      }
    }
  }

  if (field.isNotEmpty || row.isNotEmpty) {
    row.add(field.toString().trim());
    if (row.any((cell) => cell.isNotEmpty)) {
      rows.add(row);
    }
  }
  return rows;
}

class CsvDatasetLoader {
  static List<UniversityCampus> parseUniversities(String rawCsv) {
    final rows = parseCsv(rawCsv);
    if (rows.length <= 1) return const [];

    final grouped = <String, _UnivAcc>{};
    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.length < 5) continue;
      final univ = r[0];
      final campus = r[1];
      final sido = r[2];
      final sigungu = r[3];
      final dept = r[4];
      if (univ.isEmpty || dept.isEmpty) continue;
      final key = '$univ|$campus|$sido';
      final acc = grouped.putIfAbsent(
        key,
        () => _UnivAcc(
          key: key,
          universityName: univ,
          campus: campus,
          sido: sido,
          sigungu: sigungu,
        ),
      );
      acc.departments.add(dept);
    }

    final list = grouped.values
        .map(
          (a) => UniversityCampus(
            key: a.key,
            universityName: a.universityName,
            campus: a.campus,
            sido: a.sido,
            sigungu: a.sigungu,
            departments: a.departments.toList()..sort(),
          ),
        )
        .toList()
      ..sort((a, b) => a.displayLabel.compareTo(b.displayLabel));
    return list;
  }

  static List<ContestItem> parseContests(String rawCsv) {
    final rows = parseCsv(rawCsv);
    if (rows.length <= 1) return const [];

    final items = <ContestItem>[];
    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.length < 7) continue;
      final number = int.tryParse(r[0]) ?? i;
      final title = r[1];
      final period = r[2];
      final organizer = r[3];
      final category = r[4];
      final target = r[5];
      final prize = r[6];

      final dates = _parseDateRange(period);
      items.add(
        ContestItem(
          number: number,
          title: title,
          periodText: period,
          startDate: dates.$1,
          endDate: dates.$2,
          organizer: organizer,
          category: category,
          target: target,
          prize: prize,
        ),
      );
    }
    return items;
  }

  static List<CertificationCatalogItem> parseCertifications(String rawCsv) {
    final rows = parseCsv(rawCsv);
    if (rows.length <= 1) return const [];

    final items = <CertificationCatalogItem>[];
    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      if (r.length < 8) continue;
      items.add(
        CertificationCatalogItem(
          number: int.tryParse(r[0]) ?? i,
          name: r[1],
          category: r[2],
          field: r[3],
          grade: r[4],
          difficulty: r[5],
          difficultyScore: double.tryParse(r[6]) ?? 1.0,
          usage: r[7],
        ),
      );
    }
    return items;
  }

  static (DateTime?, DateTime?) _parseDateRange(String text) {
    final matches = RegExp(r'(\d{4})-(\d{2})-(\d{2})').allMatches(text).toList();
    if (matches.isEmpty) return (null, null);
    DateTime parseMatch(RegExpMatch m) => DateTime(
          int.parse(m.group(1)!),
          int.parse(m.group(2)!),
          int.parse(m.group(3)!),
        );
    final start = parseMatch(matches.first);
    final end = matches.length >= 2 ? parseMatch(matches.last) : start;
    return (start, end);
  }

  static Future<List<UniversityCampus>> loadUniversitiesAsset() async {
    final raw = await rootBundle.loadString('assets/data/univs.csv');
    return parseUniversities(raw);
  }

  static Future<List<ContestItem>> loadContestsAsset() async {
    final raw = await rootBundle.loadString('assets/data/contestsCSV.csv');
    return parseContests(raw);
  }

  static Future<List<CertificationCatalogItem>> loadCertificationsAsset() async {
    final raw = await rootBundle.loadString('assets/data/nationalCerti.csv');
    return parseCertifications(raw);
  }
}

class _UnivAcc {
  _UnivAcc({
    required this.key,
    required this.universityName,
    required this.campus,
    required this.sido,
    required this.sigungu,
  });

  final String key;
  final String universityName;
  final String campus;
  final String sido;
  final String sigungu;
  final Set<String> departments = {};
}
