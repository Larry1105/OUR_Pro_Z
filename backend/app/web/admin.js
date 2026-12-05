"use strict";

const $ = id => document.getElementById(id);
const sessionKey = "proz-admin-token";
const tabs = [...$("tabs").querySelectorAll('[role="tab"]')];

const kstFormat = new Intl.DateTimeFormat("ko-KR", {
  dateStyle: "medium",
  timeStyle: "short",
  hourCycle: "h23",
  timeZone: "Asia/Seoul",
});
const scoreFormat = new Intl.NumberFormat("ko-KR", { maximumFractionDigits: 2 });

const labels = {
  ENROLLED: "재학",
  LEAVE_OF_ABSENCE: "휴학",
  GRADUATED: "졸업",
  PENDING: "검수 대기",
  APPROVED: "승인",
  REJECTED: "반려",
  RECEIVED: "접수",
  IN_REVIEW: "검토 중",
  RESOLVED: "조치 완료",
  DISMISSED: "기각",
  REPORTED: "미처리 신고",
  ACTIVE: "활동 중",
  QUIET: "대화 없음",
};

const errors = {
  email_login_failed: "이메일과 비밀번호를 확인해 주세요.",
  reviewer_required: "관리자(검수자) 권한이 있는 계정만 접속할 수 있습니다.",
  invalid_access_token: "로그인 세션이 만료되었습니다. 다시 로그인해 주세요.",
  authentication_required: "다시 로그인해 주세요.",
  invalid_date_range: "종료일은 시작일과 같거나 이후여야 합니다.",
  verification_already_reviewed: "이미 처리된 학교 인증 신청입니다.",
  self_review_forbidden: "본인의 학교 인증 신청은 검수할 수 없습니다.",
  user_not_found: "해당 사용자를 찾을 수 없습니다.",
  team_not_found: "해당 팀을 찾을 수 없습니다.",
  report_not_found: "해당 신고를 찾을 수 없습니다.",
  invalid_report_status: "유효하지 않은 신고 상태입니다.",
};

let token = null;
let busy = false;
let activeTab = tabs[0];
let activeReport = null;

function el(parent, tag, text = "", className = "") {
  const node = document.createElement(tag);
  if (text !== "" && text !== null && text !== undefined) {
    node.textContent = String(text);
  }
  if (className) node.className = className;
  if (parent) parent.append(node);
  return node;
}

const val = item => (item === null || item === undefined || item === "" ? "—" : String(item));
const ts = item => (item ? kstFormat.format(new Date(item)) : "—");
const num = item => (item === null || item === undefined ? "—" : scoreFormat.format(item));
const lbl = item => labels[item] ?? val(item);

function badgeClass(status) {
  if (status === "RECEIVED" || status === "REPORTED" || status === "REJECTED") return "badge badge-danger";
  if (status === "IN_REVIEW" || status === "PENDING") return "badge badge-warn";
  if (status === "RESOLVED" || status === "APPROVED" || status === "ACTIVE") return "badge badge-ok";
  return "badge";
}

function queryUrl(path, params) {
  const sp = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v !== null && v !== undefined && v !== "" && v !== false) {
      sp.set(k, String(v));
    }
  }
  return sp.size ? `${path}?${sp}` : path;
}

function setNotice(text, isError = false) {
  const target = token ? $("notice") : $("login-notice");
  target.textContent = text;
  target.dataset.error = String(isError);
}

async function api(path, { method = "GET", body, accessToken = token, download = false } = {}) {
  const headers = {};
  if (accessToken) headers.Authorization = `Bearer ${accessToken}`;
  if (body !== undefined) headers["Content-Type"] = "application/json";

  const response = await fetch(`/v1${path}`, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : undefined,
    cache: "no-store",
  });

  if (!response.ok) {
    const data = await response.json().catch(() => ({}));
    const code = typeof data.detail === "string" ? data.detail : "";
    const err = new Error(errors[code] ?? `요청을 처리할 수 없습니다. (${response.status})`);
    err.code = code;
    err.status = response.status;
    throw err;
  }
  return download ? response.blob() : response.json();
}

async function run(task) {
  if (busy) return;
  busy = true;
  setNotice("요청을 처리하는 중입니다...");
  try {
    const message = await task();
    setNotice(message ?? "");
  } catch (err) {
    if (err.status === 401 || err.code === "reviewer_required") {
      setSession(null);
    }
    setNotice(
      err instanceof TypeError ? "서버에 연결할 수 없습니다. 잠시 후 다시 시도해 주세요." : err.message,
      true,
    );
  } finally {
    busy = false;
  }
}

function setSession(accessToken, profile = null) {
  token = accessToken;
  if (token) {
    sessionStorage.setItem(sessionKey, token);
  } else {
    sessionStorage.removeItem(sessionKey);
  }

  $("login-gate").hidden = Boolean(token);
  $("console-app").hidden = !token;
  $("reviewer").textContent = profile ? `${profile.name} (${profile.email})` : "";
  if (!token) {
    $("notice").textContent = "";
    document.querySelectorAll(".results").forEach(node => node.replaceChildren());
    closeUserDetail();
    closeTeamDetail();
    closeReportAction();
  } else {
    $("login-notice").textContent = "";
  }
}

async function verifyAndEnter(accessToken) {
  const profile = await api("/me", { accessToken });
  if (profile.is_reviewer !== true) {
    const err = new Error(errors.reviewer_required);
    err.code = "reviewer_required";
    throw err;
  }
  setSession(accessToken, profile);
  await Promise.all([loadOverview(), loadActiveTab()]);
}

function renderTable(parent, title, columns, rows, renderRow, emptyText) {
  parent.replaceChildren();
  if (!rows.length) {
    el(parent, "p", emptyText, "empty");
    return;
  }
  el(parent, "p", `총 ${rows.length}건`, "result-count");
  const wrap = el(parent, "div", "", "table-wrap");
  const table = el(wrap, "table");
  table.setAttribute("aria-label", title);
  const headRow = el(el(table, "thead"), "tr");
  for (const [heading, cls] of columns) {
    const th = el(headRow, "th", heading, cls ?? "");
    th.scope = "col";
  }
  const tbody = el(table, "tbody");
  for (const item of rows) {
    renderRow(el(tbody, "tr"), item);
  }
}

function linkButton(parent, text, onClick) {
  const btn = el(parent, "button", text, "text-button");
  btn.type = "button";
  btn.addEventListener("click", event => {
    event.stopPropagation();
    onClick();
  });
  return btn;
}

/* ==================== 요약 대시보드 ==================== */
async function loadOverview() {
  const data = await api("/admin/overview");
  const openEl = $("kpi-open-reports");
  openEl.textContent = String(data.open_reports);
  openEl.className = data.open_reports > 0 ? "summary-value alert" : "summary-value";
  $("kpi-total-reports").textContent = `전체 ${data.total_reports}건`;
  $("kpi-users").textContent = String(data.total_users);
  $("kpi-teams").textContent = String(data.total_teams);
  $("kpi-pending-schools").textContent = String(data.pending_school_verifications);
  $("reports-tab").textContent = data.open_reports > 0 ? `신고 처리 (${data.open_reports})` : "신고 처리";
}

/* ==================== 교차 탐색 헬퍼 ==================== */
function openUserProfile(userId) {
  switchTab($("users-tab"), false);
  run(async () => {
    const detail = await api(`/admin/users/${userId}`);
    if (!$("users-results").hasChildNodes()) {
      await loadUsers(false);
    }
    renderUserDetail(detail);
    return `${detail.name} 프로필을 불러왔습니다.`;
  });
}

function openTeamDetail(teamId) {
  switchTab($("teams-tab"), false);
  run(async () => {
    const detail = await api(`/admin/teams/${teamId}`);
    if (!$("teams-results").hasChildNodes()) {
      await loadTeams(false);
    }
    renderTeamDetail(detail);
    return `${detail.name} 팀 상세 현황을 불러왔습니다.`;
  });
}

/* ==================== 탭 1: 신고 처리 ==================== */
function closeReportAction() {
  activeReport = null;
  $("report-action-panel").hidden = true;
  $("report-action-summary").replaceChildren();
  $("resolve-note").value = "";
}

function openReportAction(report) {
  switchTab($("reports-tab"), false);
  activeReport = report;
  const summary = $("report-action-summary");
  summary.replaceChildren();

  el(summary, "div", `신고 대상: ${report.reported_name}  |  신고자: ${report.reporter_name}  |  팀: ${report.team_name}`, "name");
  el(summary, "div", `사유: ${report.reason}${report.keywords.length ? ` (${report.keywords.join(" · ")})` : ""}`, "subtext");
  el(summary, "div", report.description, "text-block");

  $("resolve-status").value = report.status === "RECEIVED" ? "RESOLVED" : report.status;
  $("resolve-note").value = report.resolution_note ?? "";
  $("report-action-panel").hidden = false;
  $("report-action-title").focus();
}

function renderReportsTable(parent, items) {
  renderTable(
    parent,
    "신고 목록",
    [
      ["접수 시각 (KST)"],
      ["상태"],
      ["신고자"],
      ["신고 대상"],
      ["팀"],
      ["신고 내용"],
      ["처리 내역"],
      ["관리"],
    ],
    items,
    (row, report) => {
      el(row, "td", ts(report.created_at), "timestamp");

      const statusTd = el(row, "td");
      el(statusTd, "span", lbl(report.status), badgeClass(report.status));

      const reporterTd = el(row, "td");
      linkButton(reporterTd, report.reporter_name, () => openUserProfile(report.reporter_user_id));
      el(reporterTd, "small", report.reporter_user_id, "subtext id");

      const reportedTd = el(row, "td");
      linkButton(reportedTd, report.reported_name, () => openUserProfile(report.reported_user_id));
      el(reportedTd, "small", report.reported_user_id, "subtext id");

      const teamTd = el(row, "td");
      linkButton(teamTd, report.team_name, () => openTeamDetail(report.team_id));
      el(teamTd, "small", report.team_id, "subtext id");

      const bodyTd = el(row, "td");
      el(bodyTd, "span", report.reason, "name");
      if (report.keywords.length) {
        el(bodyTd, "small", report.keywords.join(" · "), "subtext");
      }
      el(bodyTd, "div", report.description, "text-block");

      const resTd = el(row, "td");
      if (report.reviewer_name || report.resolution_note || report.resolved_at) {
        if (report.reviewer_name) el(resTd, "span", `처리자: ${report.reviewer_name}`, "subtext");
        if (report.resolved_at) el(resTd, "span", ts(report.resolved_at), "subtext");
        if (report.resolution_note) el(resTd, "div", report.resolution_note, "text-block");
      } else {
        el(resTd, "span", "—", "subtext");
      }

      const actTd = el(row, "td");
      const actions = el(actTd, "div", "", "actions");
      const btn = el(actions, "button", report.status === "RECEIVED" ? "처리하기" : "상태 변경");
      btn.type = "button";
      btn.addEventListener("click", () => openReportAction(report));
    },
    "조건에 맞는 신고가 없습니다.",
  );
}

async function loadReports() {
  const path = queryUrl("/admin/reports", {
    status: $("report-status-filter").value,
    q: $("report-query").value.trim(),
  });
  const items = await api(path);
  renderReportsTable($("reports-results"), items);
}

/* ==================== 탭 2: 개인 프로필 조회 ==================== */
function closeUserDetail() {
  $("user-detail").hidden = true;
  $("user-detail-title").textContent = "";
  $("user-detail-content").replaceChildren();
}

async function loadUsers(clearDetail = true) {
  if (clearDetail) closeUserDetail();
  const path = queryUrl("/admin/users", {
    q: $("user-query").value.trim(),
    has_reports: $("user-has-reports").checked,
  });
  const list = await api(path);
  renderTable(
    $("users-results"),
    "사용자 목록",
    [
      ["사용자"],
      ["학교 · 학과 · 학년"],
      ["대표 역할"],
      ["학교 인증"],
      ["개인 점수", "number"],
      ["팀원 별점", "number"],
      ["참여 팀", "number"],
      ["경험/자격증", "number"],
      ["받은 신고", "number"],
    ],
    list,
    (row, user) => {
      row.className = "clickable";
      row.addEventListener("click", () =>
        run(async () => {
          const detail = await api(`/admin/users/${user.user_id}`);
          renderUserDetail(detail);
        }),
      );

      const userTd = el(row, "td");
      linkButton(userTd, user.name, () => openUserProfile(user.user_id));
      el(userTd, "small", user.email, "subtext");

      const schoolTd = el(row, "td");
      el(schoolTd, "span", val(user.school));
      const subParts = [
        user.department,
        user.grade != null ? `${user.grade}학년` : null,
        user.academic_status ? lbl(user.academic_status) : null,
      ].filter(Boolean);
      if (subParts.length) el(schoolTd, "small", subParts.join(" · "), "subtext");

      el(row, "td", val(user.primary_role));

      const verifyTd = el(row, "td");
      if (user.school_verification_status) {
        el(verifyTd, "span", lbl(user.school_verification_status), badgeClass(user.school_verification_status));
      } else {
        el(verifyTd, "span", "미신청", "badge");
      }

      el(row, "td", `${num(user.personal_score)} / 100`, "number");
      el(row, "td", user.peer_rating == null ? "—" : `${num(user.peer_rating)} / 5`, "number");
      el(row, "td", `${user.team_count}개`, "number");
      el(row, "td", `${user.portfolio_count} / ${user.certification_count}`, "number");

      const repTd = el(row, "td", "", "number");
      if (user.report_count > 0) {
        el(repTd, "span", `${user.report_count}건`, "badge badge-danger");
      } else {
        el(repTd, "span", "0건");
      }
    },
    "조건에 맞는 사용자가 없습니다.",
  );
}

function renderUserDetail(user) {
  const container = $("user-detail-content");
  container.replaceChildren();
  $("user-detail-title").textContent = `${user.name} (${user.email})${user.is_reviewer ? " · 관리자" : ""}`;

  const dl = el(container, "dl", "", "profile-fields");
  const fields = [
    ["사용자 ID", user.user_id, true],
    ["친구 코드", user.friend_code, true],
    ["학교", val(user.school)],
    ["학과", val(user.department)],
    ["학년 / 학적 상태", `${user.grade != null ? `${user.grade}학년` : "—"} · ${lbl(user.academic_status)}`],
    ["대표 역할", val(user.primary_role)],
    ["학교 인증", user.school_verification_status ? lbl(user.school_verification_status) : "미신청"],
    ["개인 점수 (100점 만점)", `${num(user.personal_score)} / 100`],
    ["팀원 별점 (5점 만점)", user.peer_rating == null ? "평가 없음" : `${num(user.peer_rating)} / 5`],
    ["키워드", user.keywords.length ? user.keywords.join(" · ") : "—"],
    ["자기소개", val(user.bio)],
  ];
  for (const [k, v, isCode] of fields) {
    const wrap = el(dl, "div");
    el(wrap, "dt", k);
    el(wrap, "dd", v, isCode ? "id" : "text-block");
  }

  // 참여 팀 목록
  el(container, "h3", `참여 중인 확정 팀 (${user.teams.length}개)`);
  renderTable(
    el(container, "div"),
    "참여 팀",
    [["팀명"], ["인원", "number"], ["팀 확정 시각 (KST)"], ["합류 시각 (KST)"]],
    user.teams,
    (row, team) => {
      row.className = "clickable";
      row.addEventListener("click", () => openTeamDetail(team.team_id));
      const td = el(row, "td");
      linkButton(td, team.name, () => openTeamDetail(team.team_id));
      el(td, "small", team.team_id, "subtext id");
      el(row, "td", `${team.member_count}명`, "number");
      el(row, "td", ts(team.created_at), "timestamp");
      el(row, "td", ts(team.joined_at), "timestamp");
    },
    "참여 중인 확정 팀이 없습니다.",
  );

  // 포트폴리오
  el(container, "h3", `포트폴리오 / 활동 이력 (${user.portfolio_items.length}건)`);
  renderTable(
    el(container, "div"),
    "포트폴리오",
    [["제목"], ["AI 정제 결과"], ["원문"], ["수정 시각 (KST)"]],
    user.portfolio_items,
    (row, item) => {
      el(row, "td", item.title, "name");
      const normTd = el(row, "td");
      const norm = item.normalized_text;
      if (norm) {
        for (const [key, title] of [["role", "역할"], ["contribution", "기여"], ["result", "결과"]]) {
          if (norm[key]) el(normTd, "div", `${title} · ${norm[key]}`, "text-block");
        }
        if (norm.keywords?.length) el(normTd, "small", norm.keywords.join(" · "), "subtext");
      }
      if (!normTd.hasChildNodes()) normTd.textContent = "정제 결과 없음";

      const rawTd = el(row, "td");
      const details = el(rawTd, "details");
      el(details, "summary", "원문 보기");
      el(details, "p", item.raw_text, "text-block");
      el(row, "td", ts(item.updated_at), "timestamp");
    },
    "등록된 포트폴리오가 없습니다.",
  );

  // 자격증
  el(container, "h3", `자격증 (${user.certifications.length}건)`);
  renderTable(
    el(container, "div"),
    "자격증",
    [["자격증명"], ["분류"], ["취득일"], ["난이도", "number"]],
    user.certifications,
    (row, cert) => {
      el(row, "td", cert.name, "name");
      el(row, "td", cert.category);
      el(row, "td", val(cert.acquired_at));
      el(row, "td", num(cert.difficulty_score), "number");
    },
    "등록된 자격증이 없습니다.",
  );

  // 받은 신고
  el(container, "h3", `받은 신고 이력 (${user.received_reports.length}건)`);
  renderReportsTable(el(container, "div"), user.received_reports);

  $("user-detail").hidden = false;
  $("user-detail-title").focus();
}

/* ==================== 탭 3: 팀 조회 및 상황 ==================== */
function closeTeamDetail() {
  $("team-detail").hidden = true;
  $("team-detail-title").textContent = "";
  $("team-detail-content").replaceChildren();
}

async function loadTeams(clearDetail = true) {
  if (clearDetail) closeTeamDetail();
  const path = queryUrl("/admin/teams", {
    q: $("team-query").value.trim(),
    status_filter: $("team-status-filter").value,
    date_from: $("date-from").value,
    date_to: $("date-to").value,
  });
  const list = await api(path);
  renderTable(
    $("teams-results"),
    "팀 목록",
    [
      ["팀명 (키워드)"],
      ["상황"],
      ["확정 시각 (KST)"],
      ["팀원"],
      ["채팅 활동"],
      ["별점 평가"],
      ["신고"],
      ["상세"],
    ],
    list,
    (row, team) => {
      row.className = "clickable";
      row.addEventListener("click", () =>
        run(async () => {
          const detail = await api(`/admin/teams/${team.team_id}`);
          renderTeamDetail(detail);
        }),
      );

      const nameTd = el(row, "td");
      linkButton(nameTd, team.name, () => openTeamDetail(team.team_id));
      el(nameTd, "small", team.team_id, "subtext id");

      const statusTd = el(row, "td");
      const statusText =
        team.open_report_count > 0
          ? `미처리 신고 ${team.open_report_count}건`
          : lbl(team.activity_status);
      el(statusTd, "span", statusText, badgeClass(team.activity_status));

      el(row, "td", ts(team.created_at), "timestamp");

      const membersTd = el(row, "td");
      const ul = el(membersTd, "ul", "", "member-list");
      for (const m of team.members) {
        const li = el(ul, "li");
        linkButton(li, m.name, () => openUserProfile(m.user_id));
        const meta = [m.school, m.primary_role].filter(Boolean).join(" · ");
        if (meta) el(li, "small", meta, "subtext");
      }

      const chatTd = el(row, "td");
      el(chatTd, "span", `${team.message_count}건`, "name");
      el(chatTd, "small", team.last_message_at ? `최근 ${ts(team.last_message_at)}` : "대화 없음", "subtext");

      const ratingTd = el(row, "td");
      el(ratingTd, "span", `${team.rating_count} / ${team.expected_rating_count}건`);
      el(ratingTd, "small", team.average_rating != null ? `평균 ★ ${num(team.average_rating)}` : "평가 없음", "subtext");

      const reportTd = el(row, "td");
      if (team.report_count > 0) {
        el(
          reportTd,
          "span",
          `전체 ${team.report_count} (미처리 ${team.open_report_count})`,
          team.open_report_count > 0 ? "badge badge-danger" : "badge",
        );
      } else {
        el(reportTd, "span", "없음", "subtext");
      }

      const actTd = el(row, "td");
      const btn = el(el(actTd, "div", "", "actions"), "button", "상황 보기");
      btn.type = "button";
      btn.addEventListener("click", event => {
        event.stopPropagation();
        openTeamDetail(team.team_id);
      });
    },
    "조건에 맞는 확정 팀이 없습니다.",
  );
}

function renderTeamDetail(team) {
  const container = $("team-detail-content");
  container.replaceChildren();
  $("team-detail-title").textContent = `${team.name} · 팀원 ${team.members.length}명`;

  const dl = el(container, "dl", "", "profile-fields");
  const summaryFields = [
    ["팀 ID", team.team_id, true],
    ["제안 ID", team.proposal_id, true],
    ["확정 시각 (KST)", ts(team.created_at)],
    ["팀 상황", team.open_report_count > 0 ? `미처리 신고 ${team.open_report_count}건` : lbl(team.activity_status)],
    ["AI 매칭 사유", val(team.match_reason)],
    ["채팅 현황", `${team.message_count}건${team.last_message_at ? ` (최근 ${ts(team.last_message_at)})` : ""}`],
    [
      "별점 평가 현황",
      `${team.rating_count} / ${team.expected_rating_count}건${team.average_rating != null ? ` · 평균 ★ ${num(team.average_rating)}` : ""}`,
    ],
    ["신고 현황", `전체 ${team.report_count}건 / 미처리 ${team.open_report_count}건`],
  ];
  for (const [k, v, isCode] of summaryFields) {
    const wrap = el(dl, "div");
    el(wrap, "dt", k);
    el(wrap, "dd", v, isCode ? "id" : "text-block");
  }

  // 팀원 목록
  el(container, "h3", `팀원 목록 (${team.members.length}명)`);
  renderTable(
    el(container, "div"),
    "팀원 목록",
    [["이름"], ["이메일"], ["학교 · 학과"], ["대표 역할"], ["합류 시각 (KST)"]],
    team.members,
    (row, m) => {
      const td = el(row, "td");
      linkButton(td, m.name, () => openUserProfile(m.user_id));
      el(row, "td", m.email);
      el(row, "td", [m.school, m.department].filter(Boolean).join(" · ") || "—");
      el(row, "td", val(m.primary_role));
      el(row, "td", ts(m.joined_at), "timestamp");
    },
    "팀원 정보가 없습니다.",
  );

  // 최근 팀 채팅
  el(container, "h3", `최근 팀 채팅 (최신 ${team.recent_messages.length}건 / 전체 ${team.message_count}건)`);
  if (!team.recent_messages.length) {
    el(container, "p", "아직 작성된 팀 채팅 메시지가 없습니다.", "empty");
  } else {
    const chatBox = el(container, "div", "", "chat-log");
    for (const msg of team.recent_messages) {
      const row = el(chatBox, "div", "", "chat-row");
      const meta = el(row, "div", "", "chat-meta");
      el(meta, "span", msg.sender_name, "chat-sender");
      el(meta, "span", ts(msg.created_at), "timestamp");
      el(row, "div", msg.content, "text-block");
    }
  }

  // 팀원 별점 평가 현황
  el(container, "h3", `팀원 별점 평가 (${team.ratings.length}건)`);
  renderTable(
    el(container, "div"),
    "팀원 별점",
    [["평가자"], ["대상자"], ["별점", "number"], ["코멘트"], ["작성 시각 (KST)"]],
    team.ratings,
    (row, r) => {
      el(row, "td", r.rater_name, "name");
      el(row, "td", r.ratee_name, "name");
      el(row, "td", `★ ${r.score} / 5`, "number");
      el(row, "td", val(r.comment), "text-block");
      el(row, "td", ts(r.created_at), "timestamp");
    },
    "아직 제출된 팀원 별점이 없습니다.",
  );

  // 팀 신고 내역
  el(container, "h3", `이 팀의 신고 내역 (${team.reports.length}건)`);
  renderReportsTable(el(container, "div"), team.reports);

  $("team-detail").hidden = false;
  $("team-detail-title").focus();
}

/* ==================== 탭 4: 학교 인증 검수 ==================== */
async function downloadEvidence(verificationId) {
  const file = await api(`/me/school-verifications/${verificationId}/evidence`, { download: true });
  const url = URL.createObjectURL(file);
  const link = el(document.body, "a");
  link.href = url;
  link.download = `school-evidence-${verificationId}.bin`;
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10000);
  return "증빙 파일 다운로드를 시작했습니다.";
}

async function loadSchools() {
  const records = await api(queryUrl("/admin/school-verifications", { status: $("school-status").value }));
  renderTable(
    $("schools-results"),
    "학교 인증 신청",
    [["신청자 ID"], ["학교"], ["신청 시각 (KST)"], ["상태 / 메모"], ["검수"]],
    records,
    (row, record) => {
      const uidTd = el(row, "td");
      linkButton(uidTd, record.user_id, () => openUserProfile(record.user_id));

      el(row, "td", record.school, "name");
      el(row, "td", ts(record.requested_at), "timestamp");

      const stateTd = el(row, "td");
      el(stateTd, "span", lbl(record.status), badgeClass(record.status));
      if (record.reviewed_at) el(stateTd, "small", ts(record.reviewed_at), "subtext");
      if (record.review_note) el(stateTd, "div", record.review_note, "text-block");

      const actTd = el(row, "td");
      const actions = el(actTd, "div", "", "actions");
      const dlBtn = el(actions, "button", "증빙 받기");
      dlBtn.type = "button";
      dlBtn.addEventListener("click", () => run(() => downloadEvidence(record.verification_id)));

      if (record.status !== "PENDING") return;
      for (const decision of ["APPROVED", "REJECTED"]) {
        const btn = el(actions, "button", lbl(decision), decision === "APPROVED" ? "primary" : "");
        btn.type = "button";
        btn.addEventListener("click", () =>
          run(async () => {
            const note = $("school-review-note").value.trim() || null;
            await api(`/admin/school-verifications/${record.verification_id}/response`, {
              method: "PUT",
              body: { status: decision, note },
            });
            $("school-review-note").value = "";
            await Promise.all([loadOverview(), loadSchools()]);
            return `학교 인증을 ${lbl(decision)} 처리했습니다.`;
          }),
        );
      }
    },
    "해당 상태의 학교 인증 신청이 없습니다.",
  );
}

/* ==================== 탭 전환 & 이벤트 바인딩 ==================== */
const tabLoaders = {
  "reports-tab": loadReports,
  "users-tab": loadUsers,
  "teams-tab": loadTeams,
  "schools-tab": loadSchools,
};
const loadActiveTab = () => tabLoaders[activeTab.id]();

function switchTab(tab, shouldLoad = true) {
  if (tab === activeTab) {
    if (shouldLoad && token) run(loadActiveTab);
    return;
  }
  activeTab = tab;
  for (const item of tabs) {
    const selected = item === tab;
    item.setAttribute("aria-selected", String(selected));
    item.tabIndex = selected ? 0 : -1;
    $(item.getAttribute("aria-controls")).hidden = !selected;
  }
  if (shouldLoad && token) {
    run(loadActiveTab);
  }
}

for (const tab of tabs) {
  tab.addEventListener("click", () => switchTab(tab, true));
}
document.querySelectorAll("[data-jump]").forEach(card => {
  card.addEventListener("click", () => {
    const target = $(card.dataset.jump);
    if (target) switchTab(target, true);
  });
});

function onSubmit(id, task) {
  $(id).addEventListener("submit", event => {
    event.preventDefault();
    run(task);
  });
}

onSubmit("login-form", async () => {
  const email = $("email").value.trim();
  const password = $("password").value;
  $("password").value = "";
  const result = await api("/auth/token", {
    method: "POST",
    body: { email, password },
    accessToken: null,
  });
  await verifyAndEnter(result.access_token);
  return "관리자 계정으로 로그인했습니다.";
});

$("logout").addEventListener("click", () => {
  if (busy) return;
  setSession(null);
  setNotice("로그아웃했습니다.");
  $("email").focus();
});

$("refresh-all").addEventListener("click", () =>
  run(async () => {
    await Promise.all([loadOverview(), loadActiveTab()]);
    return "최신 데이터를 불러왔습니다.";
  }),
);

onSubmit("reports-form", loadReports);
$("report-status-filter").addEventListener("change", () => run(loadReports));
$("reset-reports").addEventListener("click", () =>
  run(async () => {
    $("report-status-filter").value = "";
    $("report-query").value = "";
    closeReportAction();
    await loadReports();
  }),
);
$("close-report-action").addEventListener("click", closeReportAction);

onSubmit("report-resolve-form", async () => {
  if (!activeReport) return;
  const status = $("resolve-status").value;
  const resolution_note = $("resolve-note").value.trim() || null;
  await api(`/admin/reports/${activeReport.report_id}`, {
    method: "PUT",
    body: { status, resolution_note },
  });
  closeReportAction();
  await Promise.all([loadOverview(), loadReports()]);
  return `신고 상태를 "${lbl(status)}"(으)로 저장했습니다.`;
});

onSubmit("users-form", () => loadUsers(true));
$("user-has-reports").addEventListener("change", () => run(() => loadUsers(true)));
$("reset-users").addEventListener("click", () =>
  run(async () => {
    $("user-query").value = "";
    $("user-has-reports").checked = false;
    await loadUsers(true);
  }),
);
$("close-user-detail").addEventListener("click", closeUserDetail);

onSubmit("teams-form", () => loadTeams(true));
$("team-status-filter").addEventListener("change", () => run(() => loadTeams(true)));
$("reset-teams").addEventListener("click", () =>
  run(async () => {
    $("team-query").value = "";
    $("team-status-filter").value = "ALL";
    $("date-from").value = "";
    $("date-to").value = "";
    await loadTeams(true);
  }),
);
$("close-team-detail").addEventListener("click", closeTeamDetail);

onSubmit("schools-form", loadSchools);
$("school-status").addEventListener("change", () => run(loadSchools));

const savedToken = sessionStorage.getItem(sessionKey);
if (savedToken) {
  run(() => verifyAndEnter(savedToken));
}
