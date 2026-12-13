"use strict";

// Figma 관리자 화면의 문구, 열 너비(px), 필터 구성. 목록 값과 건수는 별도로 받는다.
const adminLayouts = {
  sanctions: {
    tableHeights: [275,153],
    crumb: ["회원","제재 회원"],
    title: "제재 회원",
    desc: "이용 제한·경고 중인 회원과 이의신청을 관리해요. 기간이 끝나면 자동 해제돼요.",
    tabs: ["이용 제한 중","경고 이력","이의신청","해제 완료"],
    tables: [
      [["회원",206],["제재",150],["기간",170],["남은 기간",90],["사유",170],["근거",100],["처리자",80],["",140]],
      [["회원",150],["신청 내용",610],["접수",110],["상태",100],["",90]],
    ],
    notes: [
      ["해제·연장·기각 모두 사유 입력이 필수예요. 이의신청은 처음 처리한 관리자가 아닌 다른 관리자가 검토해요.",""],
    ],
  },
  universities: {
    tableHeights: [324,214],
    crumb: ["심사","학교·학과 관리"],
    title: "학교·학과 관리",
    desc: "가입·프로필 수정 때 검색되는 소속 목록을 관리해요.",
    tables: [
      [["학교",266],["캠퍼스",80],["학과 수",70],["회원",60],["노출",80],["",70]],
      [["문의자",90],["문의한 소속",145],["",157]],
    ],
    notes: [
      ["가입할 때는 목록에서 학교를 선택해야만 다음 단계로 넘어가요 (P04). 목록에 없는 학교는 고객 문의로 받아 추가하고, 추가하면 문의한 사람에게 알림이 가요.","grn"],
      ["학과가 통폐합되면 기존 회원은 이전 학과명을 유지하고 변경 안내를 받아요. 숨긴 학교는 새 가입 검색에서만 빠져요.",""],
    ],
    filters: [
      ["검색",240,"학교·캠퍼스·학과"],
      ["지역",130],
    ],
  },
  certificates: {
    tableHeights: [393],
    crumb: ["심사","자격증 심사"],
    title: "자격증 심사",
    desc: "회원이 등록한 자격증 증빙을 확인해요. 회원은 직접 승인 상태를 바꿀 수 없어요 (P10).",
    tabs: ["미승인","보완 재제출","승인","보완 요청","반려","승인 철회"],
    tables: [
      [["접수번호",90],["회원",120],["자격증",376],["취득",70],["증빙",80],["접수",110],["확인 필요",170],["",90]],
    ],
    notes: [
      ["취득연도 허용 범위는 2010~2026이에요. 유효기간이 있는 자격증은 만료되면 \"승인 철회 대상\" 목록에 자동으로 올라와요.",""],
    ],
    filters: [
      ["자격 분류",170],
      ["직무 분야",170],
      ["취득연도",130],
      ["검색",240,"자격증명 · 회원 닉네임"],
    ],
  },
  evidence: {
    crumb: ["심사","자격증 심사"],
    title: "개별 증빙 심사",
    notes: [
      ["증빙의 자격증명·성명·취득일이 입력값과 같은지 확인해 주세요. 발급처 진위 확인 번호가 있으면 함께 확인해요.",""],
      ["승인하면 회원에게 승인 완료 알림이 가요. 자격증 경험치는 최대 0.8이라, 이미 승인된 자격증이 있으면 점수는 그대로예요 (P03).","grn"],
    ],
  },
  catalog: {
    tableHeights: [381],
    crumb: ["심사","자격증 종목 관리"],
    title: "자격증 종목 관리",
    desc: "회원이 검색·선택하는 자격증 목록과 경험치 인정 여부를 관리해요.",
    tables: [
      [["자격증명",326],["분류",130],["직무 분야",130],["등급",90],["유효기간",100],["경험치 인정",90],["등록 회원",90],["노출",80],["",70]],
    ],
    notes: [
      ["종목을 숨기면 새 등록만 막히고 이미 승인된 자격증은 유지돼요. 유효기간이 있는 자격증은 만료 30일 전에 회원에게 알림이 가요.",""],
      ["경험치는 A 산식이 정본이에요. 자격증 항목은 승인된 자격증이 1개 이상이면 0.8(최대 0.8)이고, 점수는 소수 첫째 자리까지 표시해요 (P03).","grn"],
    ],
    filters: [
      ["검색",240,"자격증명"],
      ["분류",170],
      ["직무 분야",170],
      ["노출",120],
    ],
  },
  posts: {
    tableHeights: [381],
    crumb: ["신고·게시물","게시글·모집글"],
    title: "게시글·모집글",
    desc: "팀원 모집 · 지역 구인글 · 캠퍼스 구인글 게시판의 글과 댓글을 관리해요.",
    tabs: ["팀원 모집","지역 구인글","캠퍼스 구인글","댓글","숨김 처리됨"],
    tables: [
      [["제목",476],["작성자",110],["모집 인원",90],["지원",60],["댓글",60],["신고",60],["상태",110],["",140]],
    ],
    notes: [
      ["작성자가 탈퇴한 모집글은 \"탈퇴한 회원\"으로 남고, 관리자가 모집 마감 처리할 수 있어요. 숨긴 글은 작성자에게만 \"운영 정책으로 숨김\" 상태로 보여요.",""],
    ],
    filters: [
      ["검색",260,"제목 · 키워드 · 작성자"],
      ["모집 상태",150],
      ["분야",150],
      ["신고",120],
      ["정렬",120],
    ],
  },
  post: {
    tableHeights: [139],
    crumb: ["신고·게시물","게시글·모집글"],
    title: "모집글 상세",
    tables: [
      [["지원자",140],["역할",120],["상태",240],["일시",110]],
    ],
    notes: [
      ["정원이 차면 새 지원이 막히고, 지원자가 철회하면 모집자 목록에서 사라져요.",""],
      ["숨기면 대기 중인 지원은 자동 철회되고, 지원자에게 \"모집글이 운영 정책으로 숨겨졌어요\" 알림이 가요 (P06).","grn"],
    ],
  },
  matching: {
    tableHeights: [340,168],
    crumb: ["매칭·팀","매칭 모니터링"],
    title: "매칭 모니터링",
    desc: "AI 추천 요청이 잘 처리되는지, 후보가 부족한 조건은 무엇인지 확인해요.",
    tables: [
      [["요청",80],["요청자",100],["조건 요약",120],["상태",150],["후보",50],["결과",140]],
      [["조건",680],["요청",80],["후보 없음",100],["주로 부족한 역할",200]],
    ],
    notes: [
      ["기준 변경은 최고관리자만 할 수 있고 변경 이력이 남아요. AI 추천 점수와 경험치는 따로 계산해요 (P03).",""],
    ],
  },
  evaluations: {
    tableHeights: [210,96],
    crumb: ["매칭·팀","평가·경험치"],
    title: "평가 · 경험치",
    desc: "종료된 팀의 익명 평가 제출 현황과 경험치 기준을 관리해요 (P03 · P09).",
    tabs: ["평가 현황","경험치 기준","이의제기"],
    tables: [
      [["팀",271],["종료",100],["평가 마감",110],["제출",80],["미제출자",200],["상태",140],["",205]],
      [["회원",120],["내용",740],["접수",110],["",90]],
    ],
    notes: [
      ["익명 평가예요. 관리자도 평가자와 대상자를 연결해 보려면 신고·이의제기 처리 중에만 사유를 입력하고 열람해요 (기록 남음).",""],
      ["평가 기준 (P09) · 팀장이 팀을 종료(프로젝트 완료)하면 48시간 동안 평가해요. 전원 제출 시 바로, 마감 시에는 제출된 평가만 익명 공개 · 미제출자는 \"미제출\" 표시, 본인 평가 점수 미반영 · 공개 후 수정 불가 · 공개 후 7일 안에 이의제기 1회 · 마감 연장은 관리자 1회(최대 3일)","grn"],
    ],
  },
  scoring: {
    tableHeights: [254,184],
    crumb: ["매칭·팀","평가·경험치","경험치 기준"],
    title: "경험치 기준 관리",
    desc: "회원에게 보이는 경험치의 항목과 배점을 관리해요.",
    tables: [
      [["항목",200],["기준",580],["최대 점수",120],["예시",160]],
      [["일시",110],["관리자",80],["내용",162]],
    ],
    notes: [
      ["12/10 팀 결정 · A(Page 1) 산식이 정본이에요. 프로젝트 경험은 하나로 통합하고, iOS 글라스 화면(B)도 같은 산식으로 맞춰요. AI 추천 점수와는 따로 계산해요 (P03).","grn"],
      ["저장하면 새벽 3시에 재계산돼요. 회원에게는 \"경험치 기준이 바뀌었어요\" 공지가 같이 나가요.",""],
    ],
  },
  contests: {
    tableHeights: [393],
    crumb: ["콘텐츠 운영","공모전 관리"],
    title: "공모전 관리",
    desc: "회원 캘린더와 추천 공모전에 노출되는 공모전을 등록·수정·마감해요 (P12).",
    tabs: ["접수 중","접수 예정","마감","숨김","원문 변경 감지"],
    tables: [
      [["공모전",386],["분야",130],["접수 기간",130],["마감",80],["캘린더 추가",90],["스크랩",70],["상태",140],["",80]],
    ],
    notes: [
      ["선택한 필터는 모두 만족(AND)하는 공모전만 보여줘요. 회원 캘린더 필터와 같은 규칙이에요 (P12).","grn"],
    ],
    filters: [
      ["분야",130],
      ["혜택",130],
      ["규모",130],
      ["대상",130],
      ["주최",130],
      ["검색",170,"공모전명"],
    ],
  },
  contest: {
    crumb: ["콘텐츠 운영","공모전 관리"],
    title: "공모전 수정",
    notes: [
      ["회원이 직접 수정한 일정은 바꾸지 않아요. 캘린더 알림은 마감 D-3·D-1에 가요 (P12).","grn"],
    ],
  },
  notices: {
    tableHeights: [235,186],
    crumb: ["콘텐츠 운영","공지·FAQ"],
    title: "공지 · FAQ",
    desc: "공지사항·FAQ·커뮤니티 이용 규칙 글을 관리해요.",
    tabs: ["공지","FAQ","커뮤니티 이용 규칙"],
    tables: [
      [["제목",276],["대상",90],["고정",50],["게시 기간",140],["상태",110]],
      [["FAQ",470],["상태",150]],
    ],
    notes: [
      ["P02 확정 문구로 바꿔요: \"추천 매칭 후 24시간 안에 2명 이상 수락하면 수락한 사람끼리 팀이 되고, 빈자리는 다시 매칭해요.\"","grn"],
    ],
  },
  terms: {
    tableHeights: [153],
    crumb: ["콘텐츠 운영","약관·동의 버전"],
    title: "약관 · 동의 버전",
    desc: "이용약관·개인정보·AI 분석 동의 등 문서 버전과 회원 동의 현황을 관리해요 (P07).",
    tabs: ["서비스 이용약관","개인정보 처리방침","AI 분석 동의","청소년 보호정책","알림 수신 동의"],
    tables: [
      [["버전",80],["시행일",120],["변경 요약",546],["재동의",90],["동의율",90],["상태",110],["",70]],
    ],
    notes: [
      ["가입할 때 동의받고, 설정에서 언제든 철회·재동의할 수 있어요.","grn"],
      ["분석 항목은 자기소개서 · 전문 분야 · 활동 이력이에요. 철회하면 분석 결과를 즉시 사용 중지·삭제하고, 재동의하면 다시 분석해요.","grn"],
      ["미동의·철회 회원도 조건·역할 기반으로 매칭할 수 있어요. 필수 약관(이용약관·개인정보) 새 버전에 동의하지 않으면 동의 전까지 이용할 수 없어요.","grn"],
      ["시행일이 지나면 이전 버전은 \"종료\"로 바뀌고, 회원별 동의 버전·일시는 회원 상세 > 동의 탭에 남아요.",""],
    ],
  },
  admins: {
    tableHeights: [334,534],
    crumb: ["시스템","관리자 계정·권한"],
    title: "관리자 계정 · 권한",
    desc: "관리자 계정을 발급하고 역할별로 볼 수 있는 메뉴와 처리 권한을 정해요.",
    tables: [
      [["관리자",276],["아이디",140],["역할",130],["2단계 인증",100],["최근 접속",120],["상태",130],["",210]],
      [["메뉴",240],["최고관리자",100],["심사 담당",100],["CS 담당",100],["콘텐츠 담당",100]],
    ],
    notes: [
      ["관리자는 2단계 인증이 필수예요. 비밀번호는 회원과 같은 규칙(8자 이상, 영문·숫자·특수문자 · P11), 5회 오류 시 30분 잠금, 90일마다 변경해요.",""],
      ["최고관리자는 최소 2명 유지 · 마지막 최고관리자는 역할을 바꾸거나 비활성할 수 없어요.","amb"],
      ["퇴사·이동 시 계정은 삭제하지 않고 비활성해 처리 이력을 보존해요.",""],
    ],
  },
  history: {
    tableHeights: [431],
    crumb: ["시스템","처리 이력"],
    title: "처리 이력",
    desc: "모든 관리자 처리와 개인정보 열람 기록이에요. 수정·삭제할 수 없어요.",
    tables: [
      [["일시",130],["관리자",90],["메뉴",120],["처리",150],["대상",200],["사유",306],["IP",110]],
    ],
    notes: [
      ["정정이 필요하면 원래 기록을 지우지 않고 \"정정 요청\" 기록을 새로 남겨요. 허용되지 않은 IP의 로그인 시도는 빨간색으로 표시돼요.",""],
    ],
    filters: [
      ["기간",150],
      ["관리자",140],
      ["처리 유형",200],
      ["대상 검색",200,"회원 · 접수번호"],
    ],
  },
  templates: {
    tableHeights: [629],
    crumb: ["시스템","알림 템플릿"],
    title: "알림 템플릿",
    desc: "관리자 처리 결과로 회원에게 가는 알림 문구를 관리해요.",
    tables: [
      [["템플릿",336],["발송 시점",120],["채널",110],["수정",80]],
    ],
    notes: [
      ["변수가 비어 있으면 발송되지 않고 처리 화면에 \"알림 문구를 완성할 수 없어요\" 오류가 떠요.","amb"],
    ],
  },
};

// API 연결 지점. rows, secondary는 { cells, id?, record? } 배열이며
// cells에는 텍스트 또는 기존 badge, linkTo 등으로 만든 노드를 전달한다.
function adminPageData(page, id, query) {
  return {};
}

const adminPageViews = {
  sanctions: renderSanctions,
  universities: () => operationsPage("universities"),
  certificates: id => operationsPage(id ? "evidence" : "certificates", id),
  catalog: () => operationsPage("catalog"),
  posts: id => operationsPage(id ? "post" : "posts", id),
  matching: () => operationsPage("matching"),
  evaluations: id => operationsPage(id === "scoring" ? "scoring" : "evaluations"),
  contests: id => operationsPage(id ? "contest" : "contests", id),
  notices: () => operationsPage("notices"),
  terms: () => operationsPage("terms"),
  admins: () => operationsPage("admins"),
  history: () => operationsPage("history"),
  templates: () => operationsPage("templates"),
};

const stackOf = (...nodes) => h("div", { class: "stack" }, nodes);
const columnsOf = (width, left, right) =>
  h("div", { class: "split", style: "--right:" + width + "px" }, left, right);
const lineOf = (...nodes) => h("div", { class: "tool-row" }, nodes);
const space = () => h("span", { class: "spacer" });
const goToPage = (text, path, kind = "secondary") => btn(text, kind, () => navigate("#/" + path));
const checkOption = (label, checked) =>
  h("label", { class: "check" }, h("input", { type: "checkbox", checked }), label);

function operationsTable(columns, rows = [], open) {
  const total = columns.reduce((sum, [, width]) => sum + width, 20);
  return h("div", { class: "table-wrap" },
    h("table", {},
      h("colgroup", {}, columns.map(([, width], index) => {
        const padding = index === 0 || index === columns.length - 1 ? 10 : 0;
        return h("col", { style: "width:" + (width + padding) * 100 / total + "%" });
      })),
      h("thead", {}, h("tr", {}, columns.map(([label]) =>
        h("th", { scope: "col", "aria-label": label || "작업" }, label)))),
      h("tbody", {}, rows.map(row => {
        const action = open && row.id != null ? () => open(row) : null;
        return h("tr", { class: action && "clickable", onclick: action, tabindex: action && "0",
          onkeydown: action && (e => { if (e.key === "Enter" && e.target === e.currentTarget) action(); }) },
          columns.map((_, i) => h("td", {}, row.cells[i])));
      }))));
}

function operationsFilters(fields, options, query, refresh) {
  const form = h("form", { class: "filter-bar" }, fields.map(([name, width, placeholder]) => {
    const initial = { 분야: "전체 분야", 정렬: "최신순", 기간: "최근 7일" };
    const first = name === "분야" && fields.length === 6 ? "전체" : initial[name] || "전체";
    const control = placeholder
      ? h("input", { class: "input", type: "search", name, placeholder, value: query[name] })
      : selectEl([["", first], ...(options?.[name] ?? [])], query[name] ?? "", { name });
    return field(name, control, width);
  }), space(), h("button", { type: "submit", class: "btn btn-primary" }, "검색"));
  form.onsubmit = event => {
    event.preventDefault();
    Object.assign(query, Object.fromEntries(new FormData(form)), { page: 1 });
    refresh();
  };
  return form;
}

function operationsPage(page, id) {
  const layout = adminLayouts[page];
  const query = { tab: layout.tabs?.[page === "terms" ? 2 : 0], page: 1, size: 20 };
  const root = stackOf();
  function refresh() {
    const data = adminPageData(page, id, query);
    const notes = (layout.notes ?? []).map(args => note(...args));
    const header = (...actions) => pageHeader(data.title ?? layout.title, data.description ?? layout.desc, actions);
    const grid = (index = 0, open) => {
      const table = operationsTable(layout.tables[index], index ? data.secondary : data.rows, open);
      table.style.minHeight = layout.tableHeights[index] + "px";
      return table;
    };
    const filters = () => operationsFilters(layout.filters, data.options, query, refresh);
    const tabs = () => tabsEl(layout.tabs.map(t => [t, data.counts?.[t] == null ? t : t + " " + data.counts[t]]),
      query.tab, tab => {
        if (tab === "경험치 기준") return navigate("#/evaluations/scoring");
        Object.assign(query, { tab, page: 1 });
        refresh();
      });
    const metrics = labels => h("div", { class: "kpi-row" }, labels.map(([name, hint, tone]) =>
      kpi(name, data.metrics?.[name]?.value ?? NA, data.metrics?.[name]?.hint ?? hint, tone)));
    const info = labels => infoList(labels.map(name => [name, data.info?.[name]]));
    setCrumb(...layout.crumb, ...[data.crumb || (id === "new" && page === "contest" ? "공모전 등록" : "")].filter(Boolean));
    switch (page) {
      case "universities":
        root.replaceChildren(header(soonBtn("학교 추가", "primary")),
          columnsOf(460, h("div", { class: "school-list" }, filters(), grid()),
            card("학교·학과 추가 문의", [grid(1), ...notes])));
        break;
      case "certificates":
      case "catalog":
      case "posts":
      case "contests":
      case "history": {
        const action = {
          catalog: soonBtn("종목 추가", "primary"),
          contests: goToPage("공모전 등록", "contests/new", "primary"),
          history: soonBtn("내보내기 · 최고관리자"),
        }[page];
        const detail = ["certificates", "posts", "contests"].includes(page)
          ? row => navigate("#/" + page + "/" + encodeURIComponent(row.id)) : null;
        const list = grid(0, detail);
        root.replaceChildren(header(action), ...(layout.tabs ? [tabs()] : []), filters(),
          ...(page === "contests" ? [...notes, list] : [list, ...notes]),
          pager(data.total ?? 0, query, page === "catalog" ? "종" : "건", refresh));
        break;
      }
      case "matching":
        root.replaceChildren(header(),
          metrics([["오늘 추천 요청", "조건·키워드·역할 탐색"], ["추천 완료", NA],
            ["후보 없음", "대학 범위 확대 제안", "amb"], ["처리 실패", "실패 시 자동 재시도 1회", "red"]]),
          columnsOf(400, card("추천 요청", grid()), card("추천 기준 · 읽기 전용", [
            info(["가중치", "등급", "후보 부족 시", "제외 대상"]), ...notes,
            lineOf(soonBtn("기준 변경 · 최고관리자"))])),
          card("후보가 자주 부족한 조건 · 최근 7일", grid(1)));
        break;
      case "evaluations":
        root.replaceChildren(header(goToPage("경험치 기준 관리", "evaluations/scoring")), tabs(),
          metrics([["평가 진행 중", "전원 제출 전 공개 대기"], ["마감 지남", "마감 처리 필요", "red"],
            ["공개 완료", "이번 달"], ["이의제기", "검토 대기", "amb"]]),
          grid(), card("이의제기", grid(1)), ...notes);
        break;
      case "scoring":
        root.replaceChildren(header(goToPage("← 평가 현황", "evaluations")), notes[0],
          card("경험치 산식 · 정본 (A)", grid()),
          columnsOf(420, card("변경 시 영향 미리보기", [info(["재계산 대상", "평균 변화", "등급 변동"]),
            notes[1], lineOf(space(), goToPage("취소", "evaluations"), soonBtn("저장 · 재계산 예약", "primary"))]),
          card("변경 이력", grid(1))));
        break;
      case "terms": {
        const ai = query.tab === "AI 분석 동의";
        root.replaceChildren(header(soonBtn("새 버전 만들기", "primary")), tabs(), grid(),
          columnsOf(554, card(query.tab + " 현황", info(["동의", "철회", "재동의", "미응답"])),
            card(query.tab + (ai ? " 기준 · P07" : " 기준"), ai ? notes.slice(0, 3) : data.policy)),
          notes[3]);
        break;
      }
      case "admins":
        root.replaceChildren(header(soonBtn("관리자 추가", "primary")), grid(),
          columnsOf(400, card("역할별 메뉴 권한 · ● 처리  ◐ 조회만  – 접근 불가", grid(1)),
            stackOf(card("권한 요청", [info(["요청자", "요청 권한", "사유"]),
              lineOf(space(), soonBtn("거절"), soonBtn("승인", "primary"))]), card("계정 규칙", notes))));
        break;
      case "templates":
      case "notices": {
        const notices = page === "notices";
        const editor = stackOf();
        const edit = record => editor.replaceChildren(messageEditor(notices, record, data.options, notes));
        edit(data.selected);
        const list = grid(0, row => edit(row.record));
        if (notices) root.replaceChildren(header(btn("새 글 쓰기", "primary", () => edit())), tabs(),
          columnsOf(420, stackOf(list, card("FAQ 정책 확인", [grid(1), ...notes])), editor));
        else root.replaceChildren(header(), columnsOf(440, list, editor));
        break;
      }
      case "contest":
        root.replaceChildren(...contestEditor(id, data, notes));
        break;
      case "post":
      case "evidence":
        root.replaceChildren(...reviewPage(page, data, notes, header, info, grid));
        break;
    }
  }
  refresh();
  return root;
}

function messageEditor(notices, record = {}, options, notes) {
  const title = h("input", { class: "input", value: record.title });
  const body = h("textarea", { class: "textarea", style: notices ? "height:160px" : "height:90px" }, record.body);
  const preview = card("미리보기", [h("strong"), h("p", { class: "wrap-text" })], [], { class: "card message-preview" });
  function update() {
    preview.querySelector("strong").textContent = title.value;
    preview.querySelector("p").textContent = body.value;
  }
  update();
  title.oninput = body.oninput = update;
  const fields = [field("제목", title), field("본문", body)];
  if (notices) {
    preview.hidden = true;
    fields.push(field("노출 대상", selectEl([["", "전체 회원"], ...(options?.audience ?? [])], record.audience ?? "")),
      h("div", { class: "field-row" },
        field("게시 시작", h("input", { class: "input", type: "datetime-local", value: record.start })),
        field("종료", h("input", { class: "input", type: "datetime-local", value: record.end }))),
      checkOption("상단 고정", record.pinned ?? true),
      checkOption("푸시 알림 보내기 (알림 동의 회원)", record.push ?? true),
      preview, lineOf(space(), btn("미리보기", "secondary", () => { preview.hidden = !preview.hidden; }),
        soonBtn("예약 저장", "primary")));
  } else {
    fields.push(h("div", { class: "field" }, h("span", {}, "사용 가능한 변수"),
      lineOf((record.variables ?? []).map(variable => btn(variable, "sm", () => {
        body.setRangeText(variable, body.selectionStart, body.selectionEnd, "end");
        body.focus();
        update();
      })))), preview, ...notes, lineOf(space(), soonBtn("테스트 발송 · 내 계정"), soonBtn("저장", "primary")));
  }
  return card(record.title ? "편집 · " + record.title : "편집", fields);
}

function contestEditor(id, data, notes) {
  const record = data.record ?? {};
  const controls = {};
  const error = note("", "red");
  error.hidden = true;
  const preview = h("div", { class: "media-slot contest-preview" }, record.name || "공모전 상세 미리보기");
  function input(key, label, type = "text", required = false) {
    const control = type === "select"
      ? selectEl([["", ""], ...(data.options?.[key] ?? [])], record[key] ?? "")
      : h("input", { type, class: "input", value: record[key] });
    control.required = required;
    control.name = key;
    controls[key] = control;
    const wrapper = field(label + (required ? " · 필수" : ""), control);
    wrapper.append(h("small", { hidden: true }));
    return wrapper;
  }
  const row = (...items) => h("div", { class: "field-row" }, items);
  const file = h("input", { type: "file", accept: "image/*", class: "sr-only" });
  const poster = h("span", { class: "media-slot poster" }, "포스터 이미지 · 업로드");
  file.onchange = () => {
    const selected = file.files[0];
    if (!selected) return;
    const reader = new FileReader();
    reader.onload = () => poster.replaceChildren(h("img", { src: reader.result, alt: selected.name }));
    reader.readAsDataURL(selected);
  };
  const basic = card("기본 정보", [
    input("name", "공모전명", "text", true),
    row(input("host", "주최·주관", "text", true), input("category", "분야", "select", true)),
    row(input("benefit", "혜택", "select"), input("scale", "규모", "select"), input("target", "참가 대상", "select")),
    row(input("start", "접수 시작", "date", true), input("end", "접수 마감", "date", true), input("result", "결과 발표", "date")),
    input("url", "원문 링크", "url", true),
    field("상세 설명", h("textarea", { class: "textarea", style: "height:100px;max-width:600px" }, record.description)),
    h("label", { class: "field" }, h("span", {}, "대표 이미지"), file, poster,
      h("small", { class: "source-hint" }, "원문 포스터는 출처를 표시해 사용하고, 없으면 분야별 기본 이미지를 써요 (P12).")),
  ]);
  function validate() {
    const invalid = [];
    for (const [key, control] of Object.entries(controls)) {
      let message = "";
      if (key === "end" && control.value && control.value < controls.start.value)
        message = "마감일이 시작일보다 빨라요";
      if (key === "url" && control.value && (!/^https?:\/\//i.test(control.value) || !control.validity.valid))
        message = "http:// 또는 https://로 시작하는 주소를 입력해 주세요";
      const hint = control.nextElementSibling;
      hint.hidden = !message;
      hint.textContent = message;
      control.setAttribute("aria-invalid", String(Boolean(message)));
      if (message) invalid.push(key === "end" ? "접수 마감일" : "원문 링크");
    }
    error.hidden = !invalid.length;
    error.textContent = "필수 항목 " + invalid.length + "개를 확인해 주세요 · " + invalid.join(", ");
    preview.textContent = controls.name.value || "공모전 상세 미리보기";
  }
  basic.oninput = validate;
  validate();
  const header = pageHeader(id === "new" ? "공모전 등록" : "공모전 수정", data.description,
    [goToPage("← 목록", "contests"), soonBtn("임시 저장"), soonBtn("저장", "primary")]);
  return [header, error, columnsOf(420, basic, stackOf(card("상세 미리보기", preview),
    card("수정 영향", [note(data.impact ?? NA, "purple"),
      checkOption("마감일이 바뀌면 추가한 회원에게 알림 보내기", true),
      checkOption("회원 캘린더의 일정도 함께 바꾸기", false), ...notes]),
    card("중복 확인", [note(data.duplicateStatus ?? NA, "grn"),
      h("p", { class: "text-muted" }, "중복이면 이미 등록된 공모전을 표시하고 저장 전 확인을 받아요.")])))];
}

function reviewPage(page, data, notes, header, info, grid) {
  const evidence = page === "evidence";
  const labels = evidence ? ["승인", "보완 요청", "반려", "승인 철회 · 승인된 건만"]
    : ["유지 · 신고 기각", "숨김 · 작성자에게 사유 알림", "삭제 · 복구 불가, 최고관리자만"];
  const reason = h("textarea", { class: "textarea", style: "height:70px", required: !evidence,
    placeholder: evidence ? "예: 증빙 사진이 흐려요. 다시 첨부해 주세요." : "" });
  const apply = soonBtn(evidence ? "처리 완료" : "숨김 처리", evidence ? "primary" : "danger");
  const choices = labels.map((label, index) => h("label", { class: "choice" },
    h("input", { type: "radio", name: "decision", value: index, checked: index === (evidence ? 0 : 1),
      disabled: evidence ? index === 3 && !data.approved : index === 2 && !data.canDelete,
      onchange: () => {
        reason.required = !evidence || index !== 0;
        if (!evidence) apply.textContent = ["유지", "숨김 처리", "삭제"][index];
      } }), label));
  const decision = card(evidence ? "처리 결과 선택" : "조치", [choices,
    field(evidence ? "사유 · 보완 요청·반려·철회 시 필수" : "사유 · 필수", reason), notes[1], apply]);
  if (!evidence) return [header(goToPage("← 목록", "posts")), columnsOf(430,
    stackOf(card("게시글 원문", [h("p", { class: "wrap-text" }, data.body), info(["필요한 역할", "조건", "외부 링크"])]),
      card("지원 현황", [grid(), notes[0]])),
    stackOf(card("신고", infoList(data.reports ?? []), goToPage("신고 처리", "reports", "sm")), decision))];
  const adjacent = (label, id) => id ? goToPage(label, "certificates/" + encodeURIComponent(id), "ghost") : soonBtn(label, "ghost");
  const image = data.image ? h("img", { src: data.image, alt: "제출 증빙" }) : null;
  let scale = 1, angle = 0;
  const tool = (label, zoom, turn) => image ? btn(label, "sm", () => {
    scale = Math.max(0.25, Math.min(4, scale + zoom));
    angle += turn;
    image.style.transform = "rotate(" + angle + "deg) scale(" + scale + ")";
  }) : soonBtn(label, "sm");
  return [header(goToPage("← 목록", "certificates"), adjacent("이전 건", data.previous), adjacent("다음 건", data.next)),
    columnsOf(450, card("제출 증빙", [h("div", { class: "media-slot proof" }, image ?? data.filename),
      lineOf(tool("확대 +", .25, 0), tool("축소 −", -.25, 0), tool("회전 ↻", 0, 90),
        space(), soonBtn("원본 다운로드 · 사유 기록", "sm")), notes[0]]),
    stackOf(card("자격증 정보", info(["자격증", "분류", "취득연도", "유효기간", "이전 처리"])),
      decision, card("이 회원의 다른 자격증", infoList(data.others ?? []))))];
}

// AD-00A. 실제 인증 챌린지가 발급된 경우에만 로그인 카드 자리에 표시한다.
function verificationCard({ remaining, resend, confirm }) {
  const code = h("input", { class: "input", inputmode: "numeric", autocomplete: "one-time-code",
    maxlength: 6, pattern: "[0-9]{6}", required: true });
  const input = field("인증번호", code);
  input.append(h("small", { class: "hint" }, "남은 시간 ", remaining, " · 3회 틀리면 처음부터 다시 로그인해요"));
  return h("form", { class: "login-card", onsubmit: e => { e.preventDefault(); confirm(code.value); } },
    h("div", { class: "head" }, h("h1", {}, "2단계 인증"),
      h("p", {}, "등록된 관리자 휴대폰으로 받은 6자리 인증번호를 입력해 주세요.")),
    input, note('예외 · 인증번호 만료: "인증 시간이 지났어요. 다시 받아 주세요." / 3회 오류: 로그인 화면으로 돌아감'),
    lineOf(btn("인증번호 다시 받기", "secondary", resend), space(), h("button", { class: "btn btn-primary" }, "확인")));
}
