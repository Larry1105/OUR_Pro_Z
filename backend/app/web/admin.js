"use strict";

const $ = id => document.getElementById(id);
const sessionKey = "dalrigi-operator-token";
const tabs = [...$("tabs").querySelectorAll('[role="tab"]')];
const dateTime = new Intl.DateTimeFormat("ko-KR", {
  dateStyle: "medium", timeStyle: "medium", hourCycle: "h23", timeZone: "UTC",
});
const scoreFormat = new Intl.NumberFormat("ko-KR", { maximumFractionDigits: 2 });
const labels = {
  ENROLLED: "재학", LEAVE_OF_ABSENCE: "휴학", GRADUATED: "졸업",
  PENDING: "검수 대기", APPROVED: "승인", REJECTED: "반려", RECEIVED: "접수",
};
const errors = {
  email_login_failed: "이메일과 비밀번호를 확인해 주세요.",
  reviewer_required: "검수자 권한이 있는 계정으로 로그인해 주세요.",
  invalid_access_token: "로그인 세션이 만료되었습니다. 다시 로그인해 주세요.",
  authentication_required: "다시 로그인해 주세요.",
  invalid_date_range: "종료일은 시작일과 같거나 이후여야 합니다.",
  verification_already_reviewed: "이미 처리된 신청입니다. 검수 목록을 다시 조회해 주세요.",
  self_review_forbidden: "본인의 학교 인증 신청은 검수할 수 없습니다.",
  user_not_found: "해당 사용자를 찾을 수 없습니다.",
};
let token = null;
let busy = false;
let activeTab = tabs[0];
let detailTrigger = null;

function element(parent, tag, text = "", className = "") {
  const node = document.createElement(tag);
  node.textContent = text;
  node.className = className;
  parent.append(node);
  return node;
}

const value = item => item ?? "—";
const timestamp = item => item ? dateTime.format(new Date(item)) : "—";
const score = item => item == null ? "—" : scoreFormat.format(item);
const label = item => labels[item] ?? value(item);
const query = (path, params) => {
  const search = new URLSearchParams(Object.entries(params).filter(([, item]) => item));
  return search.size ? `${path}?${search}` : path;
};

function notice(text, error = false) {
  $("notice").textContent = text;
  $("notice").dataset.error = String(error);
}

async function request(path, {method = "GET", body, accessToken = token, download = false} = {}) {
  const headers = {};
  if (accessToken) headers.Authorization = `Bearer ${accessToken}`;
  if (body !== undefined) headers["Content-Type"] = "application/json";
  const response = await fetch(`/v1${path}`, {
    method, headers, body: JSON.stringify(body), cache: "no-store",
  });
  if (!response.ok) {
    const data = await response.json().catch(() => ({}));
    const code = typeof data.detail === "string" ? data.detail : "";
    const error = new Error(errors[code] ?? `요청을 처리할 수 없습니다. (${response.status})`);
    error.code = code;
    error.status = response.status;
    throw error;
  }
  return download ? response.blob() : response.json();
}

async function run(task) {
  if (busy) return;
  busy = true;
  notice("요청을 처리하는 중입니다.");
  try {
    notice(await task() ?? "");
  } catch (error) {
    if (error.status === 401 || error.code === "reviewer_required") {
      const hadSession = token !== null;
      setSession(null);
      if (hadSession) $("password").focus();
    }
    notice(error instanceof TypeError ? "서버에 연결할 수 없습니다. 다시 시도해 주세요." : error.message, true);
  } finally {
    busy = false;
  }
}

function closeDetail(restoreFocus = false) {
  $("user-detail").hidden = true;
  $("user-detail-title").textContent = "";
  $("user-detail-content").replaceChildren();
  if (restoreFocus && detailTrigger?.isConnected) detailTrigger.focus();
  detailTrigger = null;
}

function setSession(accessToken, profile) {
  token = accessToken;
  if (token) sessionStorage.setItem(sessionKey, token);
  else sessionStorage.removeItem(sessionKey);

  $("login-form").hidden = Boolean(token);
  $("session").hidden = !token;
  $("reviewer").textContent = profile ? `${profile.name} · ${profile.email}` : "";
  document.querySelectorAll(".filters").forEach(fieldset => { fieldset.disabled = !token; });
  if (!token) {
    document.querySelectorAll(".results").forEach(result => result.replaceChildren());
    closeDetail();
  }
}

async function verifySession(accessToken) {
  const profile = await request("/me", {accessToken});
  if (profile.is_reviewer !== true) {
    const error = new Error(errors.reviewer_required);
    error.code = "reviewer_required";
    throw error;
  }
  setSession(accessToken, profile);
  await loadActiveTab();
}

function renderTable(parent, title, columns, rows, renderRow, emptyMessage, className = "") {
  parent.replaceChildren();
  if (!rows.length) {
    element(parent, "p", emptyMessage, "empty");
    return;
  }
  element(parent, "p", `${rows.length}건`, "result-count");
  const wrap = element(parent, "div", "", "table-wrap");
  wrap.tabIndex = 0;
  wrap.setAttribute("role", "region");
  wrap.setAttribute("aria-label", `${title} 표`);
  const table = element(wrap, "table", "", className);
  table.setAttribute("aria-label", title);
  const head = element(element(table, "thead"), "tr");
  for (const [heading, style] of columns) {
    element(head, "th", heading, style).scope = "col";
  }
  const tbody = element(table, "tbody");
  for (const item of rows) renderRow(element(tbody, "tr"), item);
}

function identifiedCell(row, name, id) {
  const cell = element(row, "td", "", "identified");
  element(cell, "span", name, "name");
  element(cell, "small", id, "subtext id");
  return cell;
}

function renderReports(parent, reports) {
  renderTable(parent, "신고 내역", [["접수 시각 (UTC)"], ["신고자"], ["신고 대상"], ["팀"], ["내용"], ["상태"]],
    reports, (row, report) => {
      element(row, "td", timestamp(report.created_at), "timestamp");
      identifiedCell(row, report.reporter_name, report.reporter_user_id);
      identifiedCell(row, report.reported_name, report.reported_user_id);
      identifiedCell(row, report.team_name, report.team_id);
      const content = element(row, "td", "", "report-text");
      element(content, "span", report.reason, "name");
      if (report.keywords.length) element(content, "small", report.keywords.join(" · "), "subtext");
      element(content, "div", report.description, "text-block");
      element(row, "td", label(report.status), "report-status");
    }, "조건에 맞는 신고가 없습니다.");
}

async function loadReports() {
  const path = query("/admin/reports", {reported_user_id: $("reported-user-id").value.trim()});
  renderReports($("reports-results"), await request(path));
}

async function loadUsers() {
  const users = await request(query("/admin/users", {q: $("user-query").value.trim()}));
  closeDetail();
  renderTable($("users-results"), "사용자 검색 결과",
    [["사용자"], ["학교 · 학과"], ["대표 역할"], ["개인 점수", "number"], ["팀원 별점", "number"],
     ["경험", "number"], ["자격증", "number"], ["받은 신고", "number"]], users, (row, user) => {
      row.dataset.user = user.user_id;
      const cell = element(row, "td");
      const button = element(cell, "button", user.name, "text-button");
      button.type = "button";
      button.setAttribute("aria-label", `${user.name} 상세 보기`);
      element(cell, "small", user.email, "subtext");
      row.addEventListener("click", () => run(async () => {
        const detail = await request(`/admin/users/${user.user_id}`);
        detailTrigger = button;
        renderUser(detail);
      }));
      const school = element(row, "td", value(user.school));
      if (user.department) element(school, "small", user.department, "subtext");
      element(row, "td", value(user.primary_role));
      element(row, "td", score(user.personal_score), "number");
      element(row, "td", score(user.peer_rating), "number");
      element(row, "td", user.portfolio_count, "number");
      element(row, "td", user.certification_count, "number");
      element(row, "td", user.report_count, "number");
    }, "검색 조건에 맞는 사용자가 없습니다.");
}

function renderUser(user) {
  const parent = $("user-detail-content");
  parent.replaceChildren();
  $("user-detail-title").textContent = user.name;
  const fields = element(parent, "dl", "", "profile-fields");
  for (const [heading, text] of [
    ["사용자 ID", user.user_id], ["이메일", user.email], ["학교", user.school], ["학과", user.department],
    ["학년", user.grade], ["학적 상태", label(user.academic_status)], ["대표 역할", user.primary_role],
    ["학교 인증", label(user.school_verification_status)], ["개인 점수 (100점 만점)", score(user.personal_score)],
    ["팀원 별점 (5점 만점)", user.peer_rating == null ? "평가 없음" : score(user.peer_rating)],
    ["키워드", user.keywords.join(" · ") || "—"], ["자기소개", user.bio],
  ]) {
    const group = element(fields, "div");
    element(group, "dt", heading);
    element(group, "dd", value(text), heading === "사용자 ID" ? "id" : "text-block");
  }

  element(parent, "h3", "포트폴리오");
  renderTable(element(parent, "div"), "포트폴리오", [["제목"], ["정제 경험"], ["원문"], ["수정 시각 (UTC)"]],
    user.portfolio_items, (row, item) => {
      element(row, "td", item.title, "name");
      const project = item.normalized_text;
      const normalized = element(row, "td");
      if (project) {
        for (const [key, heading] of [["role", "역할"], ["contribution", "직접 기여"], ["result", "결과"]]) {
          if (project[key]) element(normalized, "div", `${heading} · ${project[key]}`, "text-block");
        }
        if (project.keywords?.length) element(normalized, "small", project.keywords.join(" · "), "subtext");
      }
      if (!normalized.hasChildNodes()) normalized.textContent = "정제 결과 없음";
      const raw = element(row, "td");
      const details = element(raw, "details");
      element(details, "summary", "원문 보기");
      element(details, "p", item.raw_text, "text-block");
      element(row, "td", timestamp(item.updated_at), "timestamp");
    }, "등록한 포트폴리오가 없습니다.", "portfolio-table");

  element(parent, "h3", "자격증");
  renderTable(element(parent, "div"), "자격증", [["자격증명"], ["분류"], ["취득일"], ["난이도", "number"]],
    user.certifications, (row, certification) => {
      element(row, "td", certification.name);
      element(row, "td", certification.category);
      element(row, "td", value(certification.acquired_at));
      element(row, "td", score(certification.difficulty_score), "number");
    }, "등록한 자격증이 없습니다.");

  element(parent, "h3", "받은 신고");
  renderReports(element(parent, "div"), user.received_reports);
  $("user-detail").hidden = false;
  $("user-detail-title").focus();
}

async function loadTeams() {
  const teams = await request(query("/admin/teams", {date_from: $("date-from").value, date_to: $("date-to").value}));
  renderTable($("teams-results"), "확정 팀", [["팀"], ["확정 시각 (UTC)"], ["팀원"]], teams, (row, team) => {
    const cell = identifiedCell(row, team.name, team.team_id);
    element(cell, "small", `제안 ID ${team.proposal_id}`, "subtext id");
    element(row, "td", timestamp(team.created_at), "timestamp");
    const members = element(row, "td");
    if (!team.members.length) members.textContent = "—";
    else {
      const list = element(members, "ul", "", "member-list");
      for (const member of team.members) {
        const item = element(list, "li", member.name);
        element(item, "small", [member.email, member.school, member.department, member.primary_role].filter(Boolean).join(" · "), "subtext");
      }
    }
  }, "이 날짜 범위에 확정된 팀이 없습니다.");
}

async function downloadEvidence(verificationId) {
  const file = await request(`/me/school-verifications/${verificationId}/evidence`, {download: true});
  const url = URL.createObjectURL(file);
  const link = element(document.body, "a");
  link.href = url;
  link.download = `school-evidence-${verificationId}.bin`;
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10000);
  return "증빙 파일 다운로드를 시작했습니다.";
}

async function loadSchools() {
  const records = await request(query("/admin/school-verifications", {status: $("school-status").value}));
  renderTable($("schools-results"), "학교 인증 신청",
    [["신청자 ID"], ["학교"], ["신청 시각 (UTC)"], ["상태"], ["검수"]], records, (row, record) => {
      element(row, "td", record.user_id, "id");
      element(row, "td", record.school);
      element(row, "td", timestamp(record.requested_at), "timestamp");
      const state = element(row, "td", label(record.status));
      if (record.reviewed_at) element(state, "small", timestamp(record.reviewed_at), "subtext");
      if (record.review_note) element(state, "small", record.review_note, "subtext");

      const actions = element(element(row, "td"), "div", "", "actions");
      const evidence = element(actions, "button", "증빙 받기");
      evidence.type = "button";
      evidence.addEventListener("click", () => run(() => downloadEvidence(record.verification_id)));
      if (record.status !== "PENDING") return;
      for (const decision of ["APPROVED", "REJECTED"]) {
        const button = element(actions, "button", label(decision));
        button.type = "button";
        button.addEventListener("click", () => run(async () => {
          await request(`/admin/school-verifications/${record.verification_id}/response`, {
            method: "PUT", body: {status: decision},
          });
          await loadSchools();
          return `학교 인증을 ${label(decision)}했습니다.`;
        }));
      }
    }, "이 상태의 학교 인증 신청이 없습니다.");
}

const loaders = {"reports-tab": loadReports, "users-tab": loadUsers, "teams-tab": loadTeams, "schools-tab": loadSchools};
const loadActiveTab = () => loaders[activeTab.id]();

function selectTab(tab) {
  if (busy || tab === activeTab) return;
  activeTab = tab;
  for (const item of tabs) {
    const selected = item === tab;
    item.setAttribute("aria-selected", String(selected));
    item.tabIndex = selected ? 0 : -1;
    $(item.getAttribute("aria-controls")).hidden = !selected;
  }
  tab.focus();
  if (token) run(loadActiveTab);
}

for (const tab of tabs) tab.addEventListener("click", () => selectTab(tab));
$("tabs").addEventListener("keydown", event => {
  const index = tabs.indexOf(event.target);
  if (index < 0) return;
  const next = {ArrowLeft: index - 1, ArrowRight: index + 1, Home: 0, End: tabs.length - 1}[event.key];
  if (next === undefined) return;
  event.preventDefault();
  selectTab(tabs[(next + tabs.length) % tabs.length]);
});

function submit(id, task) {
  $(id).addEventListener("submit", event => {
    event.preventDefault();
    run(task);
  });
}

submit("login-form", async () => {
  const body = {email: $("email").value.trim(), password: $("password").value};
  $("password").value = "";
  const result = await request("/auth/token", {method: "POST", body, accessToken: null});
  await verifySession(result.access_token);
  activeTab.focus();
  return "검수자 계정으로 로그인했습니다.";
});
$("logout").addEventListener("click", () => {
  if (busy) return;
  setSession(null);
  notice("로그아웃했습니다.");
  $("email").focus();
});
submit("reports-form", loadReports);
$("all-reports").addEventListener("click", () => run(() => {
  $("reported-user-id").value = "";
  return loadReports();
}));
submit("users-form", loadUsers);
$("close-detail").addEventListener("click", () => closeDetail(true));
submit("teams-form", loadTeams);
submit("schools-form", loadSchools);
$("school-status").addEventListener("change", () => run(loadSchools));

const savedToken = sessionStorage.getItem(sessionKey);
if (savedToken) run(() => verifySession(savedToken));
