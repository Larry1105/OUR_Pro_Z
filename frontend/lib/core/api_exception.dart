/// Unified API exception separating FastAPI string business errors
/// (`{"detail": "code"}`) and validation error arrays (`{"detail": [{loc, msg}]}`).
class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    this.code,
    required this.message,
    this.fieldErrors = const {},
    this.isNetworkError = false,
  });

  final int statusCode;
  final String? code;
  final String message;
  final Map<String, String> fieldErrors;
  final bool isNetworkError;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isValidation => statusCode == 422;
  bool get isRetryable =>
      isNetworkError || statusCode == 429 || statusCode == 503 || statusCode >= 500;

  factory ApiException.network([String? detail]) {
    return ApiException(
      statusCode: 0,
      code: 'network_error',
      message: detail ?? '서버에 연결할 수 없습니다. 네트워크 상태와 로컬 API 서버 실행 여부를 확인해 주세요.',
      isNetworkError: true,
    );
  }

  factory ApiException.fromResponse(int statusCode, dynamic body) {
    String? code;
    final fieldErrors = <String, String>{};

    if (body is Map<String, dynamic>) {
      final detail = body['detail'];
      if (detail is String) {
        code = detail;
      } else if (detail is List) {
        for (final item in detail) {
          if (item is Map<String, dynamic>) {
            final loc = item['loc'];
            final msg = item['msg']?.toString() ?? '입력 형식이 올바르지 않습니다.';
            String fieldKey = 'input';
            if (loc is List && loc.isNotEmpty) {
              fieldKey = loc.last.toString();
            }
            fieldErrors[fieldKey] = msg;
          }
        }
      }
    }

    final friendly = _mapMessage(statusCode, code, fieldErrors);
    return ApiException(
      statusCode: statusCode,
      code: code,
      message: friendly,
      fieldErrors: fieldErrors,
    );
  }

  static String _mapMessage(
    int statusCode,
    String? code,
    Map<String, String> fieldErrors,
  ) {
    switch (code) {
      case 'email_login_failed':
        return '이메일 또는 비밀번호가 올바르지 않습니다. 다시 확인해 주세요.';
      case 'auth_rate_limited':
        return '요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.';
      case 'auth_unavailable':
        return '인증 서버가 일시적으로 응답하지 않습니다. 잠시 후 다시 시도해 주세요.';
      case 'nickname_unavailable':
        return '이미 사용 중인 닉네임이에요. 다른 닉네임을 입력해 주세요.';
      case 'policy_version_outdated':
        return '약관 버전이 변경되었습니다. 화면을 새로고침하고 다시 동의해 주세요.';
      case 'evidence_too_large':
        return '증빙 파일은 최대 2MiB까지 업로드할 수 있어요.';
      case 'signup_rate_limited':
        return '가입 요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.';
      case 'signup_rejected':
        return '가입 정보를 처리할 수 없습니다. 입력 내용을 다시 확인해 주세요.';
      case 'idempotency_key_reused_with_different_payload':
        return '이전 요청과 다른 가입 정보로 재전송되었습니다. 다시 시도해 주세요.';
      case 'signup_unavailable':
        return '일시적인 오류가 발생했습니다. 잠시 후 다시 시도해 주세요.';
      case 'school_change_requires_verification':
        return '이미 학교 인증이 승인된 계정입니다. 학교를 변경하려면 새 학교 인증을 신청해 주세요.';
      case 'verification_pending':
        return '이미 검토 대기 중인 학교 인증 신청이 있습니다.';
      case 'evidence_must_be_base64':
        return '증빙 파일 인코딩이 올바르지 않습니다.';
      case 'evidence_size_out_of_range':
        return '증빙 파일 크기는 1바이트 이상 2MiB 이하여야 합니다.';
      case 'self_review_forbidden':
        return '본인의 학교 인증 신청은 직접 검수할 수 없습니다.';
      case 'verification_already_reviewed':
        return '이미 검수가 완료된 신청입니다. 목록을 새로고침해 주세요.';
      case 'friend_code_not_found':
        return '해당 친구 코드를 가진 사용자를 찾을 수 없습니다.';
      case 'cannot_add_self':
        return '본인에게는 친구 요청을 보낼 수 없습니다.';
      case 'friend_request_recipient_required':
        return '친구 요청은 요청을 받은 사람만 수락·거절할 수 있습니다.';
      case 'friendship_already_answered':
        return '이미 처리된 친구 요청입니다. 목록을 새로고침했습니다.';
      case 'accepted_friendship_required':
        return '수락된 친구만 파티에 초대할 수 있습니다.';
      case 'request_leader_required':
        return '파티 대표만 실행할 수 있는 동작입니다.';
      case 'party_locked':
        return '이미 제출되었거나 마감된 신청은 파티를 수정할 수 없습니다.';
      case 'party_full':
        return '파티 정원이 이미 가득 찼습니다.';
      case 'invite_closed':
        return '이미 마감되거나 응답이 완료된 초대입니다.';
      case 'invite_not_found':
        return '초대를 찾을 수 없습니다.';
      case 'request_not_draft':
        return '초안(DRAFT) 상태에서만 제출할 수 있습니다.';
      case 'request_cannot_be_cancelled':
        return '초안(DRAFT) 또는 대기(QUEUED) 상태에서만 취소할 수 있습니다.';
      case 'party_profiles_incomplete':
        return '파티원 중 학교 또는 학년이 미등록된 멤버가 있어 제출할 수 없습니다. 마이페이지에서 학교·학년을 먼저 보완해 주세요.';
      case 'party_school_unverified':
        return '학교 인증이 승인되지 않은 파티원이 있어 제출할 수 없습니다. 마이페이지의 학교 인증 관리에서 인증을 먼저 받아 주세요.';
      case 'active_request_exists':
        return '파티원 중 이미 진행 중인 활성 매칭 신청에 속한 사용자가 있습니다. 기존 신청을 확인해 주세요.';
      case 'proposal_expired':
        return '제안 응답 기한(24시간)이 만료되었습니다.';
      case 'response_closed':
        return '이미 응답이 마감된 제안입니다. 최신 상태를 확인해 주세요.';
      case 'match_request_not_found':
        return '해당 매칭 신청을 찾을 수 없거나 열람 권한이 없습니다.';
      case 'proposal_not_found':
        return '해당 매칭 제안을 찾을 수 없거나 열람 권한이 없습니다.';
      case 'team_not_found':
        return '해당 확정 팀을 찾을 수 없거나 열람 권한이 없습니다.';
      case 'team_not_active':
        return '진행 중인 팀에서만 처리할 수 있습니다.';
      case 'team_not_completed':
        return '완료된 팀에서만 팀원 평가를 등록할 수 있습니다.';
      case 'evaluation_deadline_passed':
        return '팀원 평가 마감 기한이 지나 평가를 등록할 수 없습니다.';
      case 'rating_already_submitted':
        return '이미 해당 팀원에 대한 평가를 제출했습니다.';
      case 'self_rating_forbidden':
        return '본인에게는 평가를 남길 수 없습니다.';
      case 'ratee_not_team_member':
        return '해당 사용자는 이 팀의 멤버가 아닙니다.';
      case 'portfolio_item_not_found':
        return '해당 포트폴리오 항목을 찾을 수 없습니다.';
      case 'name_required':
        return '이름을 입력해 주세요.';
      case 'database_unavailable_or_unmigrated':
        return '백엔드 데이터베이스가 준비되지 않았습니다.';
    }

    if (fieldErrors.isNotEmpty) {
      final first = fieldErrors.entries.first;
      if (first.value.contains('keywords must be plain project terms')) {
        return '키워드에는 URL, 이메일, 파일 경로를 제외한 일반 프로젝트 키워드만 입력해 주세요.';
      }
      return '입력값 확인 필요 (${first.key}): ${first.value}';
    }

    switch (statusCode) {
      case 401:
        return '로그인이 만료되었거나 인증이 필요합니다. 다시 로그인해 주세요.';
      case 403:
        return '해당 동작에 대한 권한이 없습니다.';
      case 404:
        return '요청한 정보를 찾을 수 없습니다.';
      case 409:
        return '이미 상태가 변경되었습니다. 최신 정보를 다시 불러옵니다.';
      case 413:
        return '업로드한 파일 크기가 허용 한도(2MiB)를 초과했습니다.';
      case 422:
        return '입력 조건을 다시 확인해 주세요.';
      case 429:
        return '요청 한도를 초과했습니다. 잠시 후 다시 시도해 주세요.';
      case 503:
        return '서버가 일시적으로 불안정합니다. 잠시 후 다시 시도해 주세요.';
      default:
        return code != null ? '오류($statusCode): $code' : '요청 처리 중 오류가 발생했습니다 ($statusCode).';
    }
  }

  @override
  String toString() => 'ApiException($statusCode, code: $code, message: $message)';
}
