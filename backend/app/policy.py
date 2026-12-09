from app.schools import school_regions

# Combined campus-to-region map: real univs.csv campuses + legacy local demo codes.
SCHOOL_REGIONS: dict[str, str] = school_regions()
DEMO_KEYWORD = "campus-map"
ROLE_WEIGHTS = {"role_fit": 0.45, "reliability": 0.25, "related_experience": 0.30}
MAX_TEAM_SIZE = 8

CURRENT_POLICY_VERSIONS: dict[str, str] = {
    "terms": "2026-12",
    "privacy": "2026-12",
    "matching_notifications": "2026-12",
}

SIGNUP_ALLOWED_ROLES: frozenset[str] = frozenset({
    # AppConfig.roleCategories
    "프로젝트 매니저", "팀 리더", "운영 매니저", "일정 관리자",
    "서비스 / 비즈니스 기획자", "사용자 조사 담당자", "데이터 분석가", "시장 조사 담당자",
    "UI/UX 디자이너", "그래픽 디자이너", "브랜드 디자이너", "일러스트레이터",
    "프론트엔드 개발자", "백엔드 개발자", "모바일 앱 개발자", "AI/데이터 엔지니어", "QA 엔지니어",
    "영상 기획자", "영상 촬영 담당자", "영상 편집자", "콘텐츠 제작자",
    "문헌 조사 담당자", "연구 설계 담당자", "실험 담당자", "학술 보고서 작성자",
    "기계 설계 담당자", "회로 설계 담당자", "임베디드 개발자", "시제품 제작 담당자",
    "공연 기획자", "무대 디자이너", "음악 제작자", "전시 큐레이터",
    "사회 조사 담당자", "정책 분석가", "글·편집 담당자", "지역사회 협력 담당자",
    "사업 전략 담당자", "마케팅 담당자", "재무 분석가", "창업 기획자",
    "생명과학 실험 담당자", "환경 데이터 분석가", "보건 프로그램 기획자", "임상 연구 담당자",
    # AppConfig.primaryRoles compatibility
    "개발", "프론트엔드", "백엔드", "디자인", "기획", "AI/데이터", "PM",
})
