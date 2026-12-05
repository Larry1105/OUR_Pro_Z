class UniversityCampus {
  const UniversityCampus({
    required this.key,
    required this.universityName,
    required this.campus,
    required this.sido,
    required this.sigungu,
    required this.departments,
  });

  final String key;
  final String universityName;
  final String campus;
  final String sido;
  final String sigungu;
  final List<String> departments;

  String get displayLabel {
    if (campus.isEmpty || universityName.contains(campus)) {
      return '$universityName ($sido)';
    }
    return '$universityName · $campus ($sido)';
  }
}

class ContestItem {
  const ContestItem({
    required this.number,
    required this.title,
    required this.periodText,
    required this.startDate,
    required this.endDate,
    required this.organizer,
    required this.category,
    required this.target,
    required this.prize,
  });

  final int number;
  final String title;
  final String periodText;
  final DateTime? startDate;
  final DateTime? endDate;
  final String organizer;
  final String category;
  final String target;
  final String prize;

  bool isActiveOn(DateTime day) {
    final targetDay = DateTime(day.year, day.month, day.day);
    if (startDate != null && endDate != null) {
      return !targetDay.isBefore(startDate!) && !targetDay.isAfter(endDate!);
    }
    if (endDate != null) {
      return targetDay == endDate;
    }
    return false;
  }

  bool isDeadlineOn(DateTime day) {
    if (endDate == null) return false;
    return endDate!.year == day.year &&
        endDate!.month == day.month &&
        endDate!.day == day.day;
  }
}

class CertificationCatalogItem {
  const CertificationCatalogItem({
    required this.number,
    required this.name,
    required this.category,
    required this.field,
    required this.grade,
    required this.difficulty,
    required this.difficultyScore,
    required this.usage,
  });

  final int number;
  final String name;
  final String category;
  final String field;
  final String grade;
  final String difficulty;
  final double difficultyScore;
  final String usage;
}

class CommunityComment {
  const CommunityComment({
    required this.id,
    required this.authorName,
    required this.authorSchool,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String authorName;
  final String authorSchool;
  final String content;
  final DateTime createdAt;
}

class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.scope, // 'REGION' or 'CAMPUS'
    required this.title,
    required this.summary,
    required this.description,
    required this.category,
    required this.authorName,
    required this.authorSchool,
    required this.authorDepartment,
    required this.region,
    required this.recruitingRoles,
    required this.keywords,
    required this.currentMembers,
    required this.maxMembers,
    required this.deadline,
    required this.createdAt,
    required this.likes,
    required this.isClosed,
    required this.isApplied,
    required this.isMine,
    required this.comments,
  });

  final String id;
  final String scope;
  final String title;
  final String summary;
  final String description;
  final String category;
  final String authorName;
  final String authorSchool;
  final String authorDepartment;
  final String region;
  final List<String> recruitingRoles;
  final List<String> keywords;
  final int currentMembers;
  final int maxMembers;
  final DateTime deadline;
  final DateTime createdAt;
  final int likes;
  final bool isClosed;
  final bool isApplied;
  final bool isMine;
  final List<CommunityComment> comments;

  CommunityPost copyWith({
    String? scope,
    String? title,
    String? summary,
    String? description,
    String? category,
    List<String>? recruitingRoles,
    List<String>? keywords,
    int? currentMembers,
    int? maxMembers,
    DateTime? deadline,
    int? likes,
    bool? isClosed,
    bool? isApplied,
    List<CommunityComment>? comments,
  }) {
    return CommunityPost(
      id: id,
      scope: scope ?? this.scope,
      title: title ?? this.title,
      summary: summary ?? this.summary,
      description: description ?? this.description,
      category: category ?? this.category,
      authorName: authorName,
      authorSchool: authorSchool,
      authorDepartment: authorDepartment,
      region: region,
      recruitingRoles: recruitingRoles ?? this.recruitingRoles,
      keywords: keywords ?? this.keywords,
      currentMembers: currentMembers ?? this.currentMembers,
      maxMembers: maxMembers ?? this.maxMembers,
      deadline: deadline ?? this.deadline,
      createdAt: createdAt,
      likes: likes ?? this.likes,
      isClosed: isClosed ?? this.isClosed,
      isApplied: isApplied ?? this.isApplied,
      isMine: isMine,
      comments: comments ?? this.comments,
    );
  }
}

enum ScheduleVisibility {
  privateOnly('나만 보기'),
  teamShared('팀 공유'),
  publicAll('전체 공개');

  const ScheduleVisibility(this.label);
  final String label;
}

class LocalCalendarEvent {
  const LocalCalendarEvent({
    required this.id,
    required this.title,
    required this.date,
    required this.memo,
    required this.isTodo,
    required this.isDone,
    required this.visibility,
    this.sharedTeamName,
  });

  final String id;
  final String title;
  final DateTime date;
  final String memo;
  final bool isTodo;
  final bool isDone;
  final ScheduleVisibility visibility;
  final String? sharedTeamName;

  LocalCalendarEvent copyWith({
    String? title,
    DateTime? date,
    String? memo,
    bool? isTodo,
    bool? isDone,
    ScheduleVisibility? visibility,
    String? sharedTeamName,
  }) {
    return LocalCalendarEvent(
      id: id,
      title: title ?? this.title,
      date: date ?? this.date,
      memo: memo ?? this.memo,
      isTodo: isTodo ?? this.isTodo,
      isDone: isDone ?? this.isDone,
      visibility: visibility ?? this.visibility,
      sharedTeamName: sharedTeamName ?? this.sharedTeamName,
    );
  }
}
