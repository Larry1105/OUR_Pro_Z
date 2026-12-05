String formatDateTime(DateTime? dt) {
  if (dt == null) return '-';
  final local = dt.toLocal();
  final y = local.year.toString().padLeft(4, '0');
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$y-$m-$d $hh:$mm';
}

String formatShortId(String id) {
  if (id.length <= 10) return id;
  return '${id.substring(0, 8)}...';
}

String formatCountdown(DateTime expiresAt, DateTime now) {
  final diff = expiresAt.toLocal().difference(now.toLocal());
  if (diff.isNegative || diff.inSeconds == 0) {
    return '만료됨';
  }
  final hours = diff.inHours;
  final minutes = diff.inMinutes.remainder(60);
  final seconds = diff.inSeconds.remainder(60);
  return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}

String statusLabel(String status) {
  switch (status) {
    case 'DRAFT':
      return '파티 구성 중';
    case 'QUEUED':
      return '매칭 대기 중';
    case 'PROCESSING':
      return '후보 탐색 중';
    case 'PROPOSED':
      return '제안 도착';
    case 'CONFIRMED':
      return '팀 확정';
    case 'CANCELLED':
      return '취소됨';
    case 'REJECTED':
      return '거절됨';
    case 'EXPIRED':
      return '기한 만료';
    case 'FAILED':
      return '매칭 실패';
    case 'PENDING':
      return '응답 대기';
    case 'ACCEPTED':
      return '수락됨';
    case 'APPROVED':
      return '승인됨';
    case 'CLOSED':
      return '마감됨';
    default:
      return status;
  }
}

String notificationTitle(String kind) {
  switch (kind) {
    case 'PROPOSAL_CREATED':
      return '새 매칭 제안이 도착했습니다';
    case 'TEAM_CONFIRMED':
      return '팀이 확정되었습니다!';
    case 'PROPOSAL_REJECTED':
      return '매칭 제안이 거절되어 종료되었습니다';
    case 'PROPOSAL_EXPIRED':
      return '매칭 제안 기한이 만료되었습니다';
    default:
      return kind;
  }
}

String regionFilterLabel(String filter) {
  switch (filter) {
    case 'SAME_SCHOOL':
      return '같은 학교';
    case 'SAME_REGION':
      return '같은 지역 (같은 학교 포함)';
    default:
      return filter;
  }
}
