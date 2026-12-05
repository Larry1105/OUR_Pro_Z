/// Runtime configuration for PRO Z Flutter Web.
///
/// Pass `--dart-define=API_BASE_URL=http://127.0.0.1:8000` (or proxy origin)
/// when running against a separate origin, or omit it to use same-origin `/v1`.
class AppConfig {
  static const primaryRoles = ['개발', '프론트엔드', '백엔드', '디자인', '기획', 'AI/데이터', 'PM'];

  static const String rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get apiBaseUrl {
    final trimmed = rawApiBaseUrl.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  /// Build a full URI for a `/v1/...` or `/health` endpoint.
  static Uri buildUri(String path, [Map<String, String>? queryParameters]) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final base = apiBaseUrl;
    if (base.isEmpty) {
      return Uri(path: normalizedPath, queryParameters: queryParameters);
    }
    final parsed = Uri.parse('$base$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return parsed;
    }
    return parsed.replace(queryParameters: queryParameters);
  }

  /// Fictional demo schools currently registered in backend `app/policy.py`.
  static const List<String> serverSchools = ['hanbit', 'saebom', 'badagil'];

  static const Map<String, String> serverSchoolLabels = {
    'hanbit': 'hanbit (서울)',
    'saebom': 'saebom (서울)',
    'badagil': 'badagil (부산)',
  };

  static const List<String> demoKeywords = [
    'campus-map',
    'ai-assistant',
    'web-service',
    'mobile-app',
    'data-viz',
  ];

  static const List<String> koreanRegions = [
    '서울',
    '경기',
    '인천',
    '부산',
    '대구',
    '광주',
    '대전',
    '울산',
    '세종',
    '강원',
    '충북',
    '충남',
    '전북',
    '전남',
    '경북',
    '경남',
    '제주',
  ];

  static const Map<String, List<String>> roleCategories = {
    '총괄 및 운영': ['프로젝트 매니저', '팀 리더', '운영 매니저', '일정 관리자'],
    '기획 및 분석': ['서비스 / 비즈니스 기획자', '사용자 조사 담당자', '데이터 분석가', '시장 조사 담당자'],
    '디자인 및 시각': ['UI/UX 디자이너', '그래픽 디자이너', '브랜드 디자이너', '일러스트레이터'],
    '개발 및 기술': ['프론트엔드 개발자', '백엔드 개발자', '모바일 앱 개발자', 'AI/데이터 엔지니어', 'QA 엔지니어'],
    '영상 및 미디어': ['영상 기획자', '영상 촬영 담당자', '영상 편집자', '콘텐츠 제작자'],
    '연구 및 학술': ['문헌 조사 담당자', '연구 설계 담당자', '실험 담당자', '학술 보고서 작성자'],
    '공학 및 제작': ['기계 설계 담당자', '회로 설계 담당자', '임베디드 개발자', '시제품 제작 담당자'],
    '예술 및 공연': ['공연 기획자', '무대 디자이너', '음악 제작자', '전시 큐레이터'],
    '인문 및 사회': ['사회 조사 담당자', '정책 분석가', '글·편집 담당자', '지역사회 협력 담당자'],
    '경영 및 경제': ['사업 전략 담당자', '마케팅 담당자', '재무 분석가', '창업 기획자'],
    '자연 및 보건': ['생명과학 실험 담당자', '환경 데이터 분석가', '보건 프로그램 기획자', '임상 연구 담당자'],
  };

  static const Map<String, List<String>> keywordCategories = {
    'IT/앱·웹': ['모바일 앱', '웹 서비스', 'AI', '데이터 분석', '게임'],
    '디자인/콘텐츠': ['UX/UI', '브랜딩', '영상 제작', '전시 기획', '콘텐츠 제작'],
    '기획/비즈니스': ['서비스 기획', '마케팅', '창업', '공모전', '시장 조사'],
    '연구/공학': ['임상 연구', '실험 설계', '로봇', '시제품 제작', '환경 연구'],
    '사회/캠퍼스': ['사회 문제 해결', '대학생활', '캠퍼스', '지역사회', '봉사'],
  };

  static const List<String> communityFields = [
    '전체 분야',
    '서비스 기획',
    'UI·UX 디자인',
    '앱·웹 개발',
    'AI·데이터',
    '영상·콘텐츠',
    '마케팅·창업',
  ];

  static const List<String> campusMajorFields = [
    '인문·사회',
    '경영·경제',
    '공학·IT',
    '자연·생명',
    '예체능·디자인',
    '의약·보건',
    '사범·교육',
  ];

  static const List<String> contestFilterFields = [
    '기획/아이디어',
    '광고/마케팅',
    '사진/영상/UCC',
    '디자인/순수미술/공예',
    '네이밍/슬로건',
    '캐릭터/만화/게임',
    '건축/건설/인테리어',
    '과학/공학',
    '예체능/패션',
    '전시/페스티벌',
    '문학/시나리오',
    '해외',
    '학술',
    '창업',
    '기타',
  ];

  static const List<String> contestPrizeScales = [
    '1천만원 미만',
    '1천만원 ~ 3천만원',
    '3천만원 ~ 5천만원',
    '5천만원 이상',
  ];

  static const List<String> contestBenefits = [
    '입사시 가산점',
    '인턴/정규직채용',
    '해외연수, 전시기회',
    '실제상용화',
    '상장 수여',
    '기타',
  ];

  static const List<String> contestTargets = [
    '청소년',
    '대상 제한 없음',
    '대학생',
    '직장인/일반인',
  ];

  static const List<String> contestOrganizers = [
    '대기업',
    '중소기업',
    '공공기관/공기업',
    '외국계기업',
    '중견기업',
    '비영리단체/협회/재단',
    '스타트업',
    '금융권',
    '병원',
    '동아리/학생자치단체',
    '기타',
  ];
}
