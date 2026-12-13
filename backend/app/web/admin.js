"use strict";

/* PRO Z 관리자 콘솔 · 피그마 "ProZ 관리자 프로토타입" 화면 구조
   기존 API(/v1/admin/*, /v1/auth/token, /v1/me)만 사용하고, 백엔드에 없는 항목은 "—"·비활성으로 둔다. */

const $ = id => document.getElementById(id);
const sessionKey = "proz-admin-token";
const NA = "—";
const SOON = "준비 중인 기능이에요";

const labels = {
  ENROLLED: "재학",
  LEAVE_OF_ABSENCE: "휴학",
  GRADUATED: "졸업",
  PENDING: "심사 대기",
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
  reviewer_protected: "관리자 계정은 제재할 수 없어요.",
  already_suspended: "이미 이용 제한 중이에요. 기존 제재를 연장하거나 해제해 주세요.",
  sanction_inactive: "이미 종료된 제재예요. 새로고침해 주세요.",
  report_already_sanctioned: "이미 제재가 등록된 신고예요.",
  report_closed: "이미 처리된 신고예요.",
  email_login_failed: "이메일과 비밀번호를 확인해 주세요.",
  reviewer_required: "관리자(검수자) 권한이 있는 계정만 접속할 수 있습니다.",
  invalid_access_token: "로그인 세션이 만료되었습니다. 다시 로그인해 주세요.",
  authentication_required: "다시 로그인해 주세요.",
  invalid_date_range: "종료일은 시작일과 같거나 이후여야 합니다.",
  verification_already_reviewed: "이미 처리된 학교 인증 신청입니다.",
  verification_not_found: "해당 학교 인증 신청을 찾을 수 없습니다.",
  self_review_forbidden: "본인의 학교 인증 신청은 검수할 수 없습니다.",
  user_not_found: "해당 사용자를 찾을 수 없습니다.",
  team_not_found: "해당 팀을 찾을 수 없습니다.",
  report_not_found: "해당 신고를 찾을 수 없습니다.",
  invalid_report_status: "유효하지 않은 신고 상태입니다.",
};

let token = null;
let profile = null;
let busy = false;
let pendingRender = false;
let flash = null;
let evidenceUrl = null;
let overview = null;

/* 목록 화면별 필터·탭·페이지 상태 (상세에서 "← 목록"으로 돌아와도 유지) */
const ui = {
  users: { q: "", hasReports: false, verify: "", tab: "ALL", page: 1, size: 20 },
  schools: { tab: "PENDING", school: "", q: "", page: 1, size: 20 },
  reports: { tab: "RECEIVED", reason: "", q: "", page: 1, size: 20 },
  teams: { q: "", status: "ALL", from: "", to: "", page: 1, size: 20 },
};

/* ==================== 공통 헬퍼 ==================== */
function append(node, kids) {
  for (const kid of kids.flat(Infinity)) {
    if (kid === null || kid === undefined || kid === false) continue;
    node.append(kid instanceof Node ? kid : String(kid));
  }
  return node;
}

function h(tag, props, ...kids) {
  const node = document.createElement(tag);
  for (const [key, value] of Object.entries(props ?? {})) {
    if (value === null || value === undefined || value === false) continue;
    if (key === "class") node.className = value;
    else if (key === "text") node.textContent = String(value);
    else if (key.startsWith("on")) node.addEventListener(key.slice(2), value);
    else node.setAttribute(key, value === true ? "" : String(value));
  }
  return append(node, kids);
}

const kstParts = new Intl.DateTimeFormat("en-CA", {
  timeZone: "Asia/Seoul",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  hourCycle: "h23",
});
function parts(value) {
  return Object.fromEntries(kstParts.formatToParts(new Date(value)).map(p => [p.type, p.value]));
}
const short = v => (v ? (p => `${p.month}.${p.day} ${p.hour}:${p.minute}`)(parts(v)) : NA);
const full = v => (v ? (p => `${p.year}.${p.month}.${p.day} ${p.hour}:${p.minute}`)(parts(v)) : NA);
const day = v => (v ? (p => `${p.year}.${p.month}.${p.day}`)(parts(v)) : NA);
const time = v => (v ? (p => `${p.hour}:${p.minute}`)(parts(v)) : NA);
const isToday = v => Boolean(v) && day(v) === day(new Date());
const hoursSince = v => Math.max(0, Math.floor((Date.now() - new Date(v).getTime()) / 3_600_000));

const scoreFormat = new Intl.NumberFormat("ko-KR", { maximumFractionDigits: 2 });
const num = v => (v === null || v === undefined ? NA : scoreFormat.format(v));
const val = v => (v === null || v === undefined || v === "" ? NA : String(v));
const lbl = v => labels[v] ?? val(v);
const shortId = (prefix, id) => `${prefix}${String(id).replace(/-/g, "").slice(0, 8).toUpperCase()}`;
const reportNo = id => shortId("R-", id);
const schoolNo = id => shortId("SV-", id);
const userNo = id => shortId("U-", id);

function maskEmail(email) {
  if (!email || !email.includes("@")) return val(email);
  const [local, domain] = email.split("@");
  return `${local.slice(0, 2)}***@${domain}`;
}

function badge(text, tone = "gray") {
  return h("span", { class: `badge badge-${tone}`, text });
}

const schoolTone = { PENDING: "amb", APPROVED: "grn", REJECTED: "red" };
const reportTone = { RECEIVED: "red", IN_REVIEW: "amb", RESOLVED: "grn", DISMISSED: "gray" };

function schoolBadge(status) {
  return status ? badge(lbl(status), schoolTone[status] ?? "gray") : badge("미신청", "gray");
}
function reportBadge(status) {
  return badge(lbl(status), reportTone[status] ?? "gray");
}
function reasonBadge(reason) {
  const tone = /욕설|괴롭힘|폭언|비하/.test(reason) ? "red" : /부적절|허위/.test(reason) ? "amb" : "gray";
  return badge(reason, tone);
}
function teamBadge(team) {
  if (team.open_report_count > 0) return badge(`미처리 신고 ${team.open_report_count}건`, "red");
  if (team.activity_status === "ACTIVE") return badge(lbl("ACTIVE"), "grn");
  return badge(lbl(team.activity_status), "gray");
}

function waitText(hours) {
  const cls = hours >= 24 ? "text-red" : hours >= 12 ? "text-amb" : "";
  return h("span", { class: cls, text: `${hours}시간` });
}

function btn(text, kind, onclick, extra = {}) {
  return h("button", { class: `btn btn-${kind}`, type: "button", onclick, ...extra }, text);
}
function soonBtn(text, kind = "secondary") {
  return h("button", { class: `btn btn-${kind}`, type: "button", disabled: true, title: SOON }, text);
}
function linkTo(text, hash) {
  return h("button", {
    class: "link",
    type: "button",
    onclick: event => {
      event.stopPropagation();
      navigate(hash);
    },
  }, text);
}
function sub(text) {
  return h("span", { class: "sub", text });
}

function pageHeader(title, desc, actions = []) {
  return h("div", { class: "page-header" },
    h("div", { class: "title" }, h("h1", { tabindex: "-1", text: title }), desc ? h("p", { class: "desc", text: desc }) : null),
    h("span", { class: "spacer" }),
    h("div", { class: "actions" }, actions),
  );
}

function card(title, body, headerExtra = [], props = {}) {
  return h("section", { class: "card", ...props },
    h("div", { class: "card-header" }, h("h2", { text: title }), h("span", { class: "spacer" }), headerExtra),
    body,
  );
}

function kpi(label, value, subText, tone = "", onclick = null) {
  const kids = [
    h("span", { class: "label", text: label }),
    h("strong", { class: `value ${tone}`, text: value }),
    h("span", { class: "sub", text: subText }),
  ];
  return onclick ? h("button", { class: "kpi", type: "button", onclick }, kids) : h("div", { class: "kpi" }, kids);
}

function infoList(rows, narrow = false) {
  return h("dl", { class: `info-list${narrow ? " narrow" : ""}` },
    rows.map(([k, v]) => h("div", { class: "row" }, h("dt", { text: k }), h("dd", {}, v ?? NA))),
  );
}

function note(text, tone = "") {
  return h("p", { class: `note${tone ? ` note-${tone}` : ""}`, text });
}

function field(label, control, width) {
  return h("label", { class: "field", style: width ? `width:${width}px` : null }, h("span", { text: label }), control);
}

function selectEl(options, value, props = {}) {
  const sel = h("select", { class: "select", ...props },
    options.map(([v, t]) => h("option", { value: v, text: t })),
  );
  sel.value = value;
  return sel;
}

function soonSelect(text) {
  return selectEl([["", text]], "", { disabled: true, title: SOON });
}

/* 표: columns = [제목 | [제목, 클래스]], renderRow(item) => 셀 배열 */
function table(columns, rows, renderRow, opts = {}) {
  const wrap = h("div", { class: `table-wrap${opts.raised ? " raised" : ""}` });
  if (!rows.length) {
    wrap.append(h("p", { class: "table-empty", text: opts.empty ?? "표시할 항목이 없어요." }));
    return wrap;
  }
  const tbl = h("table", { "aria-label": opts.label ?? null },
    h("thead", {}, h("tr", {}, columns.map(c => (Array.isArray(c) ? h("th", { scope: "col", class: c[1] }, c[0]) : h("th", { scope: "col" }, c))))),
  );
  const body = h("tbody");
  for (const item of rows) {
    const tr = h("tr", { class: opts.rowClass?.(item) ?? null });
    if (opts.onRow) {
      tr.classList.add("clickable");
      tr.addEventListener("click", () => opts.onRow(item));
    }
    for (const cell of renderRow(item)) {
      if (cell && typeof cell === "object" && !(cell instanceof Node) && !Array.isArray(cell)) {
        tr.append(h("td", { class: cell.cls ?? null }, cell.c));
      } else {
        tr.append(h("td", {}, cell));
      }
    }
    body.append(tr);
  }
  tbl.append(body);
  wrap.append(tbl);
  return wrap;
}

/* 클라이언트 페이지네이션 */
function pageSlice(list, st) {
  const pages = Math.max(1, Math.ceil(list.length / st.size));
  st.page = Math.min(Math.max(1, st.page), pages);
  return list.slice((st.page - 1) * st.size, st.page * st.size);
}

function pager(total, st, unit, rerender) {
  const pages = Math.max(1, Math.ceil(total / st.size));
  const go = page => {
    st.page = page;
    rerender();
  };
  const nums = [];
  const start = Math.max(1, Math.min(st.page - 2, pages - 4));
  const end = Math.min(pages, start + 4);
  for (let p = start; p <= end; p += 1) {
    nums.push(h("button", { class: "page-btn", type: "button", "aria-current": p === st.page ? "page" : null, onclick: () => go(p) }, String(p)));
  }
  if (end < pages) nums.push(h("span", { class: "page-btn", text: "…" }));
  const size = selectEl([["10", "10개씩"], ["20", "20개씩"], ["50", "50개씩"]], String(st.size), {
    "aria-label": "페이지당 개수",
    onchange: event => {
      st.size = Number(event.target.value);
      go(1);
    },
  });
  return h("div", { class: "pager" },
    h("span", { class: "total", text: `총 ${total.toLocaleString("ko-KR")}${unit}` }),
    h("span", { class: "spacer" }),
    h("button", { class: "page-btn", type: "button", "aria-label": "이전 페이지", disabled: st.page <= 1, onclick: () => go(st.page - 1) }, "‹"),
    nums,
    h("button", { class: "page-btn", type: "button", "aria-label": "다음 페이지", disabled: st.page >= pages, onclick: () => go(st.page + 1) }, "›"),
    size,
  );
}

function tabsEl(items, selected, onSelect) {
  return h("div", { class: "tabs", role: "tablist" },
    items.map(([key, text, enabled = true]) =>
      h("button", {
        class: "tab",
        type: "button",
        role: "tab",
        "aria-selected": String(key === selected),
        disabled: !enabled,
        title: enabled ? null : SOON,
        onclick: () => onSelect(key),
      }, text),
    ),
  );
}

function queryUrl(path, params) {
  const sp = new URLSearchParams();
  for (const [k, v] of Object.entries(params)) {
    if (v !== null && v !== undefined && v !== "" && v !== false) sp.set(k, String(v));
  }
  return sp.size ? `${path}?${sp}` : path;
}

/* ==================== API · 세션 ==================== */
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
  if (busy) return false;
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
  if (pendingRender) {
    pendingRender = false;
    renderRoute();
  }
  return true;
}

function setSession(accessToken, me = null) {
  token = accessToken;
  profile = me;
  if (token) {
    sessionStorage.setItem(sessionKey, token);
  } else {
    sessionStorage.removeItem(sessionKey);
  }

  $("login-gate").hidden = Boolean(token);
  $("console-app").hidden = !token;
  $("reviewer").textContent = me ? me.name : "";
  $("reviewer").title = me ? me.email : "";
  $("reviewer-avatar").textContent = me?.name ? me.name.slice(0, 1) : "";
  if (!token) {
    $("notice").textContent = "";
    $("view").replaceChildren();
    overview = null;
  } else {
    $("login-notice").textContent = "";
  }
}

async function verifyAndEnter(accessToken) {
  const me = await api("/me", { accessToken });
  if (me.is_reviewer !== true) {
    const err = new Error(errors.reviewer_required);
    err.code = "reviewer_required";
    throw err;
  }
  setSession(accessToken, me);
  await loadOverview();
}

/* ==================== 데이터 로더 ==================== */
function setNavCount(id, n) {
  $(id).textContent = String(n);
  $(id).hidden = !(n > 0);
}

async function loadOverview() {
  overview = await api("/admin/overview");
  setNavCount("nav-count-schools", overview.pending_school_verifications);
  setNavCount("nav-count-reports", overview.open_reports);
  return overview;
}

async function loadUsersMap() {
  const list = await api("/admin/users");
  return new Map(list.map(u => [u.user_id, u]));
}

async function loadSchoolsAll() {
  const [pending, approved, rejected] = await Promise.all(
    ["PENDING", "APPROVED", "REJECTED"].map(status => api(queryUrl("/admin/school-verifications", { status }))),
  );
  setNavCount("nav-count-schools", pending.length);
  return { PENDING: pending, APPROVED: approved, REJECTED: rejected, all: [...pending, ...approved, ...rejected] };
}

const loadReportsAll = () => api(queryUrl("/admin/reports", { limit: 500 }));

/* ==================== 라우터 ==================== */
function parseRoute() {
  const segs = location.hash.replace(/^#\/?/, "").split("/").filter(Boolean);
  return { base: segs[0] || "dashboard", id: segs[1] ? decodeURIComponent(segs[1]) : null };
}

function navigate(hash) {
  if (location.hash === hash) renderRoute();
  else location.hash = hash;
}

const views = {
  ...adminPageViews,
  dashboard: renderDashboard,
  users: id => (id ? renderUserDetail(id) : renderUsers()),
  schools: id => (id ? renderSchoolDetail(id) : renderSchools()),
  reports: id => (id ? renderReportDetail(id) : renderReports()),
  teams: id => (id ? renderTeamDetail(id) : renderTeams()),
};

function setCrumb(...items) {
  $("crumb").textContent = items.join(" › ");
}

function renderRoute() {
  if (!token) return;
  if (busy) {
    pendingRender = true;
    return;
  }
  const route = parseRoute();
  const view = Object.hasOwn(views, route.base) ? views[route.base] : views.dashboard;
  for (const item of document.querySelectorAll(".nav-item[data-route]")) {
    item.setAttribute("aria-current", item.dataset.route === route.base ? "page" : "false");
  }
  if (evidenceUrl) {
    URL.revokeObjectURL(evidenceUrl);
    evidenceUrl = null;
  }
  run(async () => {
    const nodes = await view(route.id);
    $("view").classList.toggle("admin-page", Object.hasOwn(adminPageViews, route.base));
    $("view").replaceChildren(...[nodes].flat());
    $("view").querySelector("h1")?.focus({ preventScroll: true });
    window.scrollTo(0, 0);
    const message = flash;
    flash = null;
    return message;
  });
}

/* 목록 화면에서 필터·탭만 바뀔 때 (데이터는 다시 받지 않음) */
function rerenderInto(container, build) {
  return () => container.replaceChildren(...[build()].flat());
}

/* ==================== AD-01 · 대시보드 ==================== */
async function renderDashboard() {
  setCrumb("대시보드");
  const [ov, reports, schools, users] = await Promise.all([
    loadOverview(),
    loadReportsAll(),
    loadSchoolsAll(),
    loadUsersMap(),
  ]);
  // Keep the badge and dashboard on the same snapshot if the two requests finish out of order.
  setNavCount("nav-count-schools", schools.PENDING.length);
  const nameOf = id => users.get(id)?.name ?? NA;

  const openReports = reports.filter(r => r.status === "RECEIVED");
  const queue = [
    ...schools.PENDING.map(s => ({ kind: "school", at: s.requested_at, item: s })),
    ...openReports.map(r => ({ kind: "report", at: r.created_at, item: r })),
  ].sort((a, b) => new Date(a.at) - new Date(b.at));
  const waiting = ov.open_reports + schools.PENDING.length;
  const oldest = queue.length ? hoursSince(queue[0].at) : 0;
  const lateSchools = schools.PENDING.filter(s => hoursSince(s.requested_at) >= 24).length;
  const lateReports = openReports.filter(r => hoursSince(r.created_at) >= 24).length;

  const headline = queue.length ? `처리 대기 ${waiting}건 · 가장 오래된 건 ${oldest}시간` : `처리 대기 ${waiting}건`;
  const bannerSub = lateSchools
    ? `24시간 넘은 학교 인증 ${lateSchools}건부터 확인해 주세요.`
    : lateReports
      ? `24시간 넘은 신고 ${lateReports}건부터 확인해 주세요.`
      : "24시간을 넘긴 대기 건은 없어요.";

  const queueTable = table(
    ["유형", "대상", "접수", "경과", "담당", ""],
    queue.slice(0, 5),
    ({ kind, at, item }) => {
      const hours = hoursSince(at);
      if (kind === "school") {
        const u = users.get(item.user_id);
        return [
          badge("학교 인증", "outline"),
          [h("span", { class: "strong", text: u?.name ?? userNo(item.user_id) }), sub(`${item.school} · 학교 인증 신청`)],
          { c: short(at), cls: "num" },
          waitText(hours),
          NA,
          { c: h("button", { class: "btn btn-sm", type: "button", onclick: () => navigate(`#/schools/${item.verification_id}`) }, "심사하기"), cls: "actions-cell" },
        ];
      }
      return [
        badge("신고", "red"),
        [h("span", { class: "strong", text: item.reported_name }), sub(`${item.reason} · ${item.team_name}`)],
        { c: short(at), cls: "num" },
        waitText(hours),
        NA,
        { c: h("button", { class: "btn btn-sm", type: "button", onclick: () => navigate(`#/reports/${item.report_id}`) }, "처리하기"), cls: "actions-cell" },
      ];
    },
    { empty: "처리 대기 중인 건이 없어요.", rowClass: q => (hoursSince(q.at) >= 24 ? "hot" : null) },
  );

  const history = [
    ...reports
      .filter(r => r.resolved_at && r.status !== "RECEIVED")
      .map(r => ({
        at: r.resolved_at,
        who: r.reviewer_name ?? NA,
        action: reportBadge(r.status),
        target: `신고 · ${r.reported_name}`,
        reason: r.resolution_note,
      })),
    ...[...schools.APPROVED, ...schools.REJECTED]
      .filter(s => s.reviewed_at)
      .map(s => ({
        at: s.reviewed_at,
        who: s.reviewer_id ? nameOf(s.reviewer_id) : NA,
        action: schoolBadge(s.status),
        target: `학교 인증 · ${users.get(s.user_id)?.name ?? userNo(s.user_id)}`,
        reason: s.review_note,
      })),
  ].sort((a, b) => new Date(b.at) - new Date(a.at)).slice(0, 5);

  return [
    pageHeader("대시보드", "오늘 처리해야 할 심사·신고와 서비스 상태를 한눈에 확인해요.", [
      h("label", { class: "field", style: "width:190px" },
        h("span", { class: "sr-only", text: "기준일" }),
        selectEl([["today", `오늘 · ${day(new Date())}`]], "today", { disabled: true, title: SOON }),
      ),
      btn("새로고침", "secondary", () => renderRoute(), { id: "refresh-all" }),
    ]),
    h("div", { class: "banner" },
      h("div", { class: "col" },
        h("span", { class: "eyebrow", text: "오늘의 운영" }),
        h("strong", { class: "headline", text: headline }),
        h("span", { class: "sub", text: bannerSub }),
      ),
      h("span", { class: "spacer" }),
      btn("대기 목록 보기", "secondary", () => navigate(lateSchools || !openReports.length ? "#/schools" : "#/reports")),
    ),
    h("div", { class: "kpi-row" },
      kpi("학교 인증 대기", `${schools.PENDING.length}건`, `24시간 초과 ${lateSchools}건`, "amb", () => {
        Object.assign(ui.schools, { tab: "PENDING", q: "", school: "", page: 1 });
        navigate("#/schools");
      }),
      kpi("자격증 심사 대기", NA, NA, "muted"),
      kpi("신고 처리 대기", `${ov.open_reports}건`, `전체 ${ov.total_reports}건`, "red", () => navigate("#/reports")),
      kpi("이용 제한 중 회원", [...users.values()].filter(u => u.restricted).length + "명", "제재 회원", "red", () => navigate("#/sanctions")),
    ),
    h("div", { class: "kpi-row" },
      kpi("오늘 신규 가입", NA, NA, "muted"),
      kpi("확정 전 대화 진행", NA, NA, "muted"),
      kpi("결원 발생 팀", NA, NA, "muted"),
      kpi("평가 미제출 팀", NA, NA, "muted"),
    ),
    h("div", { class: "split" },
      card("처리 대기 · 오래 기다린 순", queueTable, [btn("전체 보기", "ghost", () => navigate("#/schools"))]),
      card("정책 경고", [note(`정책 경고는 ${SOON}.`)], [], {}),
    ),
    card("최근 처리 이력",
      table(["시간", "관리자", "처리", "대상", "사유"], history, r => [
        { c: isToday(r.at) ? time(r.at) : short(r.at), cls: "num" },
        r.who,
        r.action,
        r.target,
        h("span", { class: "wrap-text", text: val(r.reason) }),
      ], { empty: "아직 처리한 신고·학교 인증이 없어요." }),
      [soonBtn("처리 이력 전체", "ghost")],
    ),
  ];
}

/* ==================== AD-02 · 회원 관리 ==================== */
async function renderUsers() {
  setCrumb("회원", "회원 관리");
  const st = ui.users;
  const list = await api(queryUrl("/admin/users", { q: st.q.trim(), has_reports: st.hasReports }));

  const container = h("div", { class: "stack" });
  const build = () => {
    const byVerify = st.verify ? list.filter(u => (u.school_verification_status ?? "NONE") === st.verify) : list;
    const count = status => byVerify.filter(u => u.school_verification_status === status).length;
    const limited = byVerify.filter(u => u.restricted);
    const rows = st.tab === "ALL" ? byVerify : st.tab === "LIMITED" ? limited : byVerify.filter(u => u.school_verification_status === st.tab);
    const pageRows = pageSlice(rows, st);
    const rerender = rerenderInto(container, build);
    return [
      tabsEl([
        ["ALL", `전체 ${byVerify.length.toLocaleString("ko-KR")}`],
        ["PENDING", `인증 대기 ${count("PENDING")}`],
        ["APPROVED", `인증 완료 ${count("APPROVED")}`],
        ["REJECTED", `반려·재제출 필요 ${count("REJECTED")}`],
        ["LIMITED", `이용 제한 ${limited.length}`],
        ["LEFT", `탈퇴 ${NA}`, false],
      ], st.tab, key => {
        st.tab = key;
        st.page = 1;
        rerender();
      }),
      table(
        ["회원", "소속", "학교 인증", "자기소개", "경험치", "평가", "팀", "계정 상태", "가입일", ""],
        pageRows,
        u => [
          [
            h("span", { class: "strong", text: u.name }),
            sub(maskEmail(u.email)),
            u.report_count > 0 ? h("span", { class: "sub" }, badge(`받은 신고 ${u.report_count}건`, "red")) : null,
          ],
          [u.school ?? NA, [u.department, u.grade != null ? `${u.grade}학년` : null].filter(Boolean).length
            ? sub([u.department, u.grade != null ? `${u.grade}학년` : null, u.academic_status ? lbl(u.academic_status) : null].filter(Boolean).join(" · "))
            : null],
          schoolBadge(u.school_verification_status),
          NA,
          NA,
          { c: u.peer_rating == null ? NA : num(u.peer_rating), cls: "num" },
          { c: String(u.team_count), cls: "num" },
          u.restricted ? badge("이용 제한", "red") : badge("정상", "grn"),
          NA,
          { c: h("button", { class: "btn btn-sm", type: "button", onclick: e => { e.stopPropagation(); navigate(`#/users/${u.user_id}`); } }, "상세"), cls: "actions-cell" },
        ],
        { raised: true, label: "회원 목록", empty: "조건에 맞는 회원이 없어요. 검색어나 필터를 바꿔 보세요.", onRow: u => navigate(`#/users/${u.user_id}`) },
      ),
      note("개인정보 보호 · 회원끼리는 각자 설정한 공개 범위까지만 보여요(P08). 관리자는 상세 화면에서 열람 사유를 입력해야 전체가 보이고, 열람 기록은 처리 이력에 남아요."),
      pager(rows.length, st, "명", rerender),
    ];
  };
  container.replaceChildren(...build());

  const query = h("input", { id: "user-query", class: "input", type: "search", placeholder: "닉네임 · 이메일 · 학번", value: st.q });
  const verify = selectEl([["", "전체"], ["PENDING", "심사 대기"], ["APPROVED", "승인"], ["REJECTED", "반려"], ["NONE", "미신청"]], st.verify, { id: "user-verify-filter" });
  const hasReports = h("input", { id: "user-has-reports", type: "checkbox", checked: st.hasReports });
  const submit = () => {
    st.q = query.value;
    st.verify = verify.value;
    st.hasReports = hasReports.checked;
    st.page = 1;
    renderRoute();
  };
  verify.addEventListener("change", () => {
    st.verify = verify.value;
    st.page = 1;
    container.replaceChildren(...build());
  });
  hasReports.addEventListener("change", submit);

  return [
    pageHeader("회원 관리", "가입한 모든 회원의 인증·활동·제재 상태를 확인해요.", [soonBtn("엑셀 내보내기")]),
    h("form", {
      id: "users-form",
      class: "filter-bar",
      onsubmit: event => {
        event.preventDefault();
        submit();
      },
    },
      field("검색", query, 220),
      field("학교 인증", verify, 130),
      field("계정 상태", soonSelect("전체"), 130),
      field("AI 분석 동의", soonSelect("전체"), 130),
      field("가입일", soonSelect("전체"), 130),
      h("div", { class: "field" }, h("span", { class: "field-label", text: "신고 이력" }),
        h("label", { class: "check check-field" }, hasReports, "있는 회원만")),
      h("span", { class: "spacer" }),
      btn("초기화", "ghost", () => {
        Object.assign(st, { q: "", hasReports: false, verify: "", tab: "ALL", page: 1 });
        renderRoute();
      }, { id: "reset-users" }),
      h("button", { class: "btn btn-primary", type: "submit" }, "검색"),
    ),
    container,
  ];
}

/* ==================== AD-03 · 회원 상세 ==================== */
function consentRows(consents) {
  const latest = {};
  for (const [key, value] of Object.entries(consents ?? {})) {
    const m = /^([a-z_]+):([^/]+)\/(.+)$/.exec(key);
    if (!m) continue;
    const [, type, version, at] = m;
    if (!latest[type] || latest[type].at < at) latest[type] = { version, at, accepted: value?.accepted };
  }
  const show = type => {
    const c = latest[type];
    if (!c) return NA;
    const when = Number.isNaN(new Date(c.at).getTime()) ? "" : ` · ${short(c.at).slice(0, 5)}`;
    return `${c.version} ${c.accepted === false ? "미동의" : "동의"}${when}`;
  };
  return [
    ["서비스 약관", show("terms")],
    ["개인정보", show("privacy")],
    ["매칭 알림", show("matching_notifications")],
    ["AI 분석", NA],
    ["마케팅 알림", NA],
  ];
}

function reportsTable(items, empty) {
  return table(
    ["신고번호", "유형", "신고 대상", "신고자", "팀", "접수", "상태", ""],
    items,
    r => [
      { c: reportNo(r.report_id), cls: "num" },
      reasonBadge(r.reason),
      linkTo(r.reported_name, `#/users/${r.reported_user_id}`),
      linkTo(r.reporter_name, `#/users/${r.reporter_user_id}`),
      linkTo(r.team_name, `#/teams/${r.team_id}`),
      { c: short(r.created_at), cls: "num" },
      reportBadge(r.status),
      { c: h("button", { class: "btn btn-sm", type: "button", onclick: () => navigate(`#/reports/${r.report_id}`) }, r.status === "RECEIVED" ? "처리하기" : "확인하기"), cls: "actions-cell" },
    ],
    { empty, label: "신고 목록" },
  );
}

async function renderUserDetail(userId) {
  const [user, schools, users] = await Promise.all([
    api(`/admin/users/${userId}`),
    loadSchoolsAll(),
    loadUsersMap(),
  ]);
  setCrumb("회원", "회원 관리", user.name);
  const current = user.sanctions.find(r => r.active);
  const impose = kind => user.is_reviewer ? null : current ? sanctionActions(current)
    : btn("이용 제한", kind, () => sanctionDialog({ user }));
  const verifications = schools.all
    .filter(s => s.user_id === user.user_id)
    .sort((a, b) => new Date(b.requested_at) - new Date(a.requested_at));
  const pendingVerification = verifications.find(s => s.status === "PENDING");
  const summary = users.get(user.user_id);
  const openReceived = user.received_reports.filter(r => r.status === "RECEIVED").length;

  const emailDd = h("span", { text: maskEmail(user.email) });
  const reveal = h("button", {
    class: "btn btn-sm",
    type: "button",
    onclick: () => {
      emailDd.textContent = user.email;
      reveal.remove();
    },
  }, "전체 보기 · 사유 입력");

  const scrollTo = id => () => $(id)?.scrollIntoView({ behavior: "smooth", block: "start" });

  const left = h("div", { class: "stack" },
    card("기본 · 학적 정보", infoList([
      ["회원 ID", h("span", { class: "mono", text: user.user_id })],
      ["친구 코드", h("span", { class: "mono", text: user.friend_code })],
      ["이메일", [emailDd, reveal]],
      ["학교 · 학과", [user.school, user.department, user.grade != null ? `${user.grade}학년` : null, user.academic_status ? lbl(user.academic_status) : null].filter(Boolean).join(" · ") || NA],
      ["변경 요청", pendingVerification ? `${pendingVerification.school} (학교 인증 심사 대기)` : NA],
      ["역할", val(user.primary_role)],
      ["관심 키워드", user.keywords.length ? user.keywords.join(", ") : NA],
      ["자기소개", user.bio ? `작성 · ${user.bio.length}자\n${user.bio}` : "미작성"],
      ["프로필 공개 범위", NA],
    ])),
    card("학교 인증 이력",
      [
        table(["일시", "유형", "결과", "처리자", "사유"], verifications, s => [
          { c: short(s.requested_at), cls: "num" },
          s.school,
          schoolBadge(s.status),
          s.reviewer_id ? users.get(s.reviewer_id)?.name ?? NA : NA,
          h("span", { class: "wrap-text", text: val(s.review_note) }),
        ], { empty: "학교 인증 신청 이력이 없어요." }),
        note("승인 전까지 이전 정보가 프로필에 유지돼요 · P04"),
      ],
      [h("button", { class: "btn btn-sm", type: "button", onclick: () => navigate(pendingVerification ? `#/schools/${pendingVerification.verification_id}` : "#/schools") }, "심사 화면으로")],
      { id: "sec-verify" },
    ),
    card("자격증",
      table(["자격증", "취득", "상태", "최근 사유"], user.certifications, c => [
        [h("span", { text: c.name }), sub(`${c.category} · 난이도 ${num(c.difficulty_score)}`)],
        val(c.acquired_at),
        NA,
        NA,
      ], { empty: "등록된 자격증이 없어요." }),
      [soonBtn("자격증 심사로", "sm")],
      { id: "sec-certs" },
    ),
    card("팀 · 활동",
      table(["구분", "팀", "상태", ""], user.teams, t => [
        "확정 팀",
        `${t.name} (${t.member_count}명)`,
        [badge("확정", "blu"), sub(`합류 ${short(t.joined_at)}`)],
        { c: h("button", { class: "btn btn-sm", type: "button", onclick: () => navigate(`#/teams/${t.team_id}`) }, "팀 보기"), cls: "actions-cell" },
      ], { empty: "참여 중인 확정 팀이 없어요." }),
      [],
      { id: "sec-teams" },
    ),
    card(`포트폴리오 · 활동 이력 (${user.portfolio_items.length}건)`,
      table(["제목", "AI 정제 결과", "원문", "수정"], user.portfolio_items, item => {
        const norm = item.normalized_text;
        const lines = [];
        if (norm) {
          for (const [key, title] of [["role", "역할"], ["contribution", "기여"], ["result", "결과"]]) {
            if (norm[key]) lines.push(h("div", { class: "wrap-text", text: `${title} · ${norm[key]}` }));
          }
          if (norm.keywords?.length) lines.push(sub(norm.keywords.join(" · ")));
        }
        return [
          h("span", { class: "strong", text: item.title }),
          lines.length ? lines : h("span", { class: "text-muted", text: "정제 결과 없음" }),
          h("details", {}, h("summary", { text: "원문 보기" }), h("p", { class: "wrap-text", text: item.raw_text })),
          { c: short(item.updated_at), cls: "num" },
        ];
      }, { empty: "등록된 포트폴리오가 없어요." }),
    ),
    card(`받은 신고 이력 (${user.received_reports.length}건)`, reportsTable(user.received_reports, "받은 신고가 없어요."), [], { id: "sec-reports" }),
  );

  const right = h("div", { class: "stack" },
    card("경험치 · 신뢰", infoList([
      ["경험치", NA],
      ["개인 점수", `${num(user.personal_score)} / 100`],
      ["팀원 평가", user.peer_rating == null ? "평가 없음" : `평균 ${num(user.peer_rating)}`],
      ["AI 추천 등급", NA],
    ], true), [], { id: "sec-score" }),
    card("신고 · 제재", infoList([
      ["받은 신고", `${user.received_reports.length}건${openReceived ? ` · 미처리 ${openReceived}건` : ""}`],
      ["한 신고", NA],
      ["제재 이력", sanctionHistory(user.sanctions)],
    ], true), [impose("danger-line")]),
    card("동의 현황", infoList(consentRows(user.consents), true), [soonBtn("버전 관리", "sm")], { id: "sec-consent" }),
    card("관리자 메모", [
      h("textarea", { class: "textarea", rows: "4", disabled: true, placeholder: "관리자끼리만 보는 메모예요", title: SOON }),
      h("div", { class: "memo-actions" }, soonBtn("메모 저장", "sm")),
    ]),
  );

  return [
    pageHeader(user.name, `회원 ID ${user.user_id} · 가입 ${NA} · 최근 로그인 ${NA}`, [
      btn("← 목록", "secondary", () => navigate("#/users")),
      soonBtn("강제 탈퇴", "ghost"),
      impose("danger"),
    ]),
    h("div", { class: "badge-row" },
      h("span", { class: `badge badge-${schoolTone[summary?.school_verification_status] ?? "gray"}`, text: `학교 인증 ${summary?.school_verification_status ? lbl(summary.school_verification_status) : "미신청"}` }),
      badge(user.bio ? "자기소개 작성" : "자기소개 미작성", user.bio ? "blu" : "gray"),
      user.is_reviewer ? badge("관리자", "dark") : null,
      current ? badge(sanctionLabels[current.sanction_type], "red") : null,
      user.received_reports.length ? badge(`받은 신고 ${user.received_reports.length}건`, "red") : null,
    ),
    tabsEl([
      ["summary", "전체 요약"],
      ["verify", "인증"],
      ["certs", "자격증"],
      ["teams", "팀·활동"],
      ["score", "평가·경험치"],
      ["reports", "신고·제재"],
      ["consent", "동의"],
      ["login", "로그인 기록", false],
    ], "summary", key => (key === "summary" ? window.scrollTo({ top: 0, behavior: "smooth" }) : scrollTo(`sec-${key}`)())),
    h("div", { class: "split split-wide" }, left, right),
  ];
}

/* ==================== AD-04 · 학교 인증 심사 목록 ==================== */
async function renderSchools() {
  setCrumb("심사", "학교 인증 심사");
  const st = ui.schools;
  const [schools, users] = await Promise.all([loadSchoolsAll(), loadUsersMap()]);

  const reviewed = [...schools.APPROVED, ...schools.REJECTED].filter(s => s.reviewed_at);
  const today = reviewed.filter(s => isToday(s.reviewed_at));
  const avgHours = reviewed.length
    ? reviewed.reduce((sum, s) => sum + (new Date(s.reviewed_at) - new Date(s.requested_at)), 0) / reviewed.length / 3_600_000
    : null;
  const late = schools.PENDING.filter(s => hoursSince(s.requested_at) >= 24).length;
  const schoolNames = [...new Set(schools.all.map(s => s.school))].sort((a, b) => a.localeCompare(b, "ko"));

  const container = h("div", { class: "stack" });
  const build = () => {
    const term = st.q.trim().toLowerCase();
    const matches = s => {
      if (st.school && s.school !== st.school) return false;
      if (!term) return true;
      const u = users.get(s.user_id);
      return [schoolNo(s.verification_id), userNo(s.user_id), s.user_id, s.verification_id, u?.name, u?.email]
        .some(v => v && String(v).toLowerCase().includes(term));
    };
    const pool = { PENDING: schools.PENDING, APPROVED: schools.APPROVED, REJECTED: schools.REJECTED, ALL: schools.all };
    const filtered = key => pool[key].filter(matches);
    const rows = filtered(st.tab).sort((a, b) => new Date(a.requested_at) - new Date(b.requested_at));
    const rerender = rerenderInto(container, build);
    return [
      tabsEl([
        ["PENDING", `심사 대기 ${filtered("PENDING").length}`],
        ["MINE", `내가 심사 중 ${NA}`, false],
        ["APPROVED", `승인 ${filtered("APPROVED").length}`],
        ["REJECTED", `반려 ${filtered("REJECTED").length}`],
        ["ALL", "전체"],
      ], st.tab, key => {
        st.tab = key;
        st.page = 1;
        rerender();
      }),
      table(
        ["접수번호", "신청자", "신청 유형", "신청 소속", "증빙", "접수", "대기", "담당", ""],
        pageSlice(rows, st),
        s => {
          const u = users.get(s.user_id);
          const pending = s.status === "PENDING";
          return [
            { c: schoolNo(s.verification_id), cls: "num" },
            [linkTo(u?.name ?? userNo(s.user_id), `#/users/${s.user_id}`), sub(userNo(s.user_id))],
            pending ? NA : schoolBadge(s.status),
            [h("span", { text: s.school }), u && (u.department || u.grade != null) ? sub([u.department, u.grade != null ? `${u.grade}학년` : null].filter(Boolean).join(" · ")) : null],
            NA,
            { c: short(s.requested_at), cls: "num" },
            pending ? waitText(hoursSince(s.requested_at)) : NA,
            s.reviewer_id ? users.get(s.reviewer_id)?.name ?? NA : NA,
            { c: h("button", { class: "btn btn-sm", type: "button", onclick: e => { e.stopPropagation(); navigate(`#/schools/${s.verification_id}`); } }, pending ? "심사하기" : "열람"), cls: "actions-cell" },
          ];
        },
        {
          raised: true,
          label: "학교 인증 신청",
          empty: "해당 상태의 학교 인증 신청이 없어요.",
          rowClass: s => (s.status === "PENDING" && hoursSince(s.requested_at) >= 24 ? "hot" : null),
          onRow: s => navigate(`#/schools/${s.verification_id}`),
        },
      ),
      note("증빙 이미지는 처리 후 30일 뒤 자동 삭제돼요. 원본 다운로드는 최고관리자·심사 담당만, 사유 입력 후 가능하며 기록이 남아요 (P04).", "grn"),
      pager(rows.length, st, "건", rerender),
    ];
  };
  container.replaceChildren(...build());

  const schoolSel = selectEl([["", "전체"], ...schoolNames.map(n => [n, n])], st.school, { id: "school-filter" });
  const query = h("input", { id: "school-query", class: "input", type: "search", placeholder: "신청자 · 접수번호", value: st.q });
  schoolSel.addEventListener("change", () => {
    st.school = schoolSel.value;
    st.page = 1;
    container.replaceChildren(...build());
  });

  return [
    pageHeader("학교 인증 심사", "학생증·합격증을 확인해 승인하거나 반려해요. 승인 전 회원은 글 작성·매칭을 할 수 없어요 (P04).", [soonBtn("나에게 자동 배정")]),
    h("div", { class: "kpi-row" },
      kpi("심사 대기", `${schools.PENDING.length}건`, `24시간 초과 ${late}건`, "amb"),
      kpi("오늘 처리", `${today.length}건`, `승인 ${today.filter(s => s.status === "APPROVED").length} · 반려 ${today.filter(s => s.status === "REJECTED").length}`),
      kpi("평균 처리 시간", avgHours == null ? NA : `${avgHours.toFixed(1)}시간`, "목표 24시간 이내", avgHours == null ? "muted" : ""),
      kpi("반려 후 재제출", NA, NA, "muted"),
    ),
    h("form", {
      id: "schools-form",
      class: "filter-bar",
      onsubmit: event => {
        event.preventDefault();
        st.q = query.value;
        st.school = schoolSel.value;
        st.page = 1;
        container.replaceChildren(...build());
      },
    },
      field("신청 유형", soonSelect("전체"), 170),
      field("증빙 종류", soonSelect("전체"), 150),
      field("학교", schoolSel, 170),
      field("담당자", soonSelect("전체"), 140),
      field("검색", query, 200),
      h("span", { class: "spacer" }),
      h("button", { class: "btn btn-primary", type: "submit" }, "검색"),
    ),
    container,
  ];
}

/* ==================== AD-05 · 학교 인증 심사 상세 ==================== */
function sniffImage(bytes) {
  const b = [...bytes];
  if (b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47) return "image/png";
  if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff) return "image/jpeg";
  if (b[0] === 0x47 && b[1] === 0x49 && b[2] === 0x46) return "image/gif";
  if (b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 && b[8] === 0x57 && b[9] === 0x45) return "image/webp";
  return null;
}

async function downloadEvidence(verificationId) {
  const file = await api(`/me/school-verifications/${verificationId}/evidence`, { download: true });
  const url = URL.createObjectURL(file);
  const link = h("a", { href: url, download: `school-evidence-${verificationId}.bin` });
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10000);
  return "증빙 파일 다운로드를 시작했습니다.";
}

async function renderSchoolDetail(verificationId) {
  const [schools, users] = await Promise.all([loadSchoolsAll(), loadUsersMap()]);
  const record = schools.all.find(s => s.verification_id === verificationId);
  if (!record) {
    const err = new Error(errors.verification_not_found);
    err.status = 404;
    throw err;
  }
  setCrumb("심사", "학교 인증 심사", schoolNo(record.verification_id));
  const u = users.get(record.user_id);
  const pending = record.status === "PENDING";
  const siblings = schools[record.status].slice().sort((a, b) => new Date(a.requested_at) - new Date(b.requested_at));
  const index = siblings.findIndex(s => s.verification_id === record.verification_id);
  const prev = siblings[index - 1];
  const next = siblings[index + 1];
  const history = schools.all.filter(s => s.user_id === record.user_id && s.verification_id !== record.verification_id);
  const lastReviewed = history.filter(s => s.reviewed_at).sort((a, b) => new Date(b.reviewed_at) - new Date(a.reviewed_at))[0];
  const rejectedCount = schools.REJECTED.filter(s => s.user_id === record.user_id).length;

  /* 증빙 미리보기: 이미지 파일이면 화면에 띄우고, 아니면 다운로드 안내 */
  const viewer = h("div", { class: "evidence-view" });
  let img = null;
  try {
    const blob = await api(`/me/school-verifications/${record.verification_id}/evidence`, { download: true });
    const type = sniffImage(new Uint8Array(await blob.slice(0, 12).arrayBuffer()));
    if (type) {
      evidenceUrl = URL.createObjectURL(new Blob([blob], { type }));
      img = h("img", { src: evidenceUrl, alt: "제출 증빙 이미지" });
      viewer.append(img);
    } else {
      viewer.append("이미지로 미리 볼 수 없는 파일이에요 · 원본 다운로드로 확인해 주세요.");
    }
  } catch {
    viewer.append("증빙 파일을 불러올 수 없어요 · 원본 다운로드를 다시 시도해 주세요.");
  }
  let zoom = 1;
  let turn = 0;
  const apply = () => {
    if (img) img.style.transform = `scale(${zoom}) rotate(${turn}deg)`;
  };

  const checkRow = (label, value) => [label, value, { c: h("input", { type: "checkbox", "aria-label": `${label} 확인`, disabled: !pending }), cls: "check-cell" }];

  /* 처리 카드 */
  let decisionCard;
  if (pending) {
    const radio = (value, text, checked) =>
      h("label", { class: "choice" }, h("input", { type: "radio", name: "school-decision", value, checked }), text);
    const approve = radio("APPROVED", "승인", true);
    const reject = radio("REJECTED", "반려", false);
    const noteInput = h("textarea", { id: "school-review-note", class: "textarea", maxlength: "500", placeholder: "예: 학생증 확인 완료 / 학교명 식별 불가" });
    const info = note("", "");
    const submitBtn = h("button", { class: "btn btn-primary btn-block", type: "submit" });
    const switchBtn = h("button", { class: "btn btn-secondary btn-block", type: "button" });
    const decision = () => (reject.querySelector("input").checked ? "REJECTED" : "APPROVED");
    const sync = () => {
      const d = decision();
      info.textContent = d === "APPROVED"
        ? "승인하면 회원에게 인증 완료 알림이 가고 글 작성·매칭 제한이 풀려요. 학교 변경 재인증이면 프로필이 새 소속으로 바뀌어요."
        : "반려하면 검수 메모가 반려 사유로 함께 저장돼요. 회원은 증빙을 다시 제출할 수 있어요.";
      submitBtn.textContent = `${lbl(d)} 처리`;
      submitBtn.className = `btn btn-${d === "APPROVED" ? "primary" : "danger"} btn-block`;
      switchBtn.textContent = d === "APPROVED" ? "반려로 바꾸기" : "승인으로 바꾸기";
    };
    for (const r of [approve, reject]) r.querySelector("input").addEventListener("change", sync);
    switchBtn.addEventListener("click", () => {
      (decision() === "APPROVED" ? reject : approve).querySelector("input").checked = true;
      sync();
    });
    sync();
    decisionCard = card("처리", h("form", {
      id: "school-decision-form",
      class: "stack",
      style: "gap:12px",
      onsubmit: event => {
        event.preventDefault();
        const status = decision();
        run(async () => {
          await api(`/admin/school-verifications/${record.verification_id}/response`, {
            method: "PUT",
            body: { status, note: noteInput.value.trim() || null },
          });
          await loadOverview();
          flash = `학교 인증을 ${lbl(status)} 처리했습니다.`;
          setTimeout(() => navigate("#/schools"));
        });
      },
    },
      approve,
      reject,
      field("검수 메모 (선택, 최대 500자)", noteInput),
      info,
      submitBtn,
      switchBtn,
    ));
  } else {
    decisionCard = card("처리", [
      infoList([
        ["결과", schoolBadge(record.status)],
        ["처리 시각", full(record.reviewed_at)],
        ["처리자", record.reviewer_id ? users.get(record.reviewer_id)?.name ?? NA : NA],
        ["검수 메모", val(record.review_note)],
      ], true),
      h("button", { class: "btn btn-primary btn-block", type: "button", disabled: true }, "이미 처리된 신청이에요"),
    ]);
  }

  const descParts = [u?.name ?? userNo(record.user_id), `신청 유형 ${NA}`, `접수 ${full(record.requested_at)}`];
  descParts.push(pending ? `대기 ${hoursSince(record.requested_at)}시간` : lbl(record.status));

  return [
    pageHeader(`학교 인증 심사 · ${schoolNo(record.verification_id)}`, descParts.join(" · "), [
      btn("← 목록", "secondary", () => navigate("#/schools")),
      btn("이전 건", "ghost", () => navigate(`#/schools/${prev.verification_id}`), { disabled: !prev }),
      btn("다음 건", "ghost", () => navigate(`#/schools/${next.verification_id}`), { disabled: !next }),
    ]),
    note(`심사 잠금(내가 심사 중 표시)은 ${SOON}. 다른 관리자와 같은 건을 동시에 처리하지 않도록 확인해 주세요.`, "purple"),
    h("div", { class: "split split-wide" },
      card("제출 증빙", [
        viewer,
        h("div", { class: "tool-row" },
          h("button", { class: "btn btn-sm", type: "button", disabled: !img, onclick: () => { zoom = Math.min(3, zoom + 0.25); apply(); } }, "확대 +"),
          h("button", { class: "btn btn-sm", type: "button", disabled: !img, onclick: () => { zoom = Math.max(0.5, zoom - 0.25); apply(); } }, "축소 −"),
          h("button", { class: "btn btn-sm", type: "button", disabled: !img, onclick: () => { turn = (turn + 90) % 360; apply(); } }, "회전 ↻"),
          soonBtn("뒷면 보기", "sm"),
          h("span", { class: "spacer" }),
          h("button", { class: "btn btn-sm", type: "button", onclick: () => run(() => downloadEvidence(record.verification_id)) }, "원본 다운로드 · 사유 기록"),
        ),
        note('주민등록번호·얼굴 사진 등 민감한 정보가 가려졌는지 확인해 주세요. 가려지지 않았으면 "개인정보 미가림"으로 반려해요.', "amb"),
      ]),
      h("div", { class: "stack" },
        card("신청 정보 대조", [
          h("div", { class: "compare-table" },
            table(["항목", "회원 입력", "확인"], [
              checkRow("학교", record.school),
              checkRow("학과", val(u?.department)),
              checkRow("학년·학적", [u?.grade != null ? `${u.grade}학년` : null, u?.academic_status ? lbl(u.academic_status) : null].filter(Boolean).join(" · ") || NA),
              checkRow("증빙 이름", NA),
              checkRow("유효 학기", NA),
            ], row => row),
          ),
          h("p", { class: "subtext", text: "모든 항목을 확인해야 승인할 수 있어요." }),
        ]),
        card("현재 정보 · 이력", infoList([
          ["현재 프로필", [u?.school, u?.department].filter(Boolean).join(" · ") || NA],
          ["이전 심사", lastReviewed ? `${short(lastReviewed.reviewed_at)} ${lbl(lastReviewed.status)} · ${lastReviewed.reviewer_id ? users.get(lastReviewed.reviewer_id)?.name ?? NA : NA}` : "없음"],
          ["반려 횟수", `${rejectedCount}회`],
          ["동일 학번", NA],
        ], true)),
        decisionCard,
      ),
    ),
  ];
}

/* ==================== AD-10 · 신고 처리 목록 ==================== */
async function renderReports() {
  setCrumb("신고·게시물", "신고 처리");
  const st = ui.reports;
  const term = st.q.trim();
  const byNumber = /^r-?[0-9a-f]{1,8}$/i.test(term);
  const list = await api(queryUrl("/admin/reports", { limit: 500, q: byNumber ? "" : term }));
  const all = byNumber
    ? list.filter(r => reportNo(r.report_id).toLowerCase().startsWith(`r-${term.replace(/^r-?/i, "").toLowerCase()}`))
    : list;

  const perTarget = new Map();
  for (const r of all) perTarget.set(r.reported_user_id, (perTarget.get(r.reported_user_id) ?? 0) + 1);
  const monthAgo = Date.now() - 30 * 86_400_000;
  const recentPerTarget = new Map();
  for (const r of all.filter(x => new Date(x.created_at).getTime() >= monthAgo)) {
    recentPerTarget.set(r.reported_user_id, (recentPerTarget.get(r.reported_user_id) ?? 0) + 1);
  }
  const repeat = [...recentPerTarget.values()].filter(n => n >= 3).length;
  const handledToday = all.filter(r => r.status !== "RECEIVED" && isToday(r.resolved_at));
  const reasons = [...new Set(all.map(r => r.reason))].sort((a, b) => a.localeCompare(b, "ko"));
  const count = status => all.filter(r => r.status === status && (!st.reason || r.reason === st.reason)).length;

  const container = h("div", { class: "stack" });
  const build = () => {
    const rows = all.filter(r => (st.tab === "ALL" || r.status === st.tab) && (!st.reason || r.reason === st.reason));
    const rerender = rerenderInto(container, build);
    return [
      table(
        ["신고번호", "유형", "신고 대상", "신고자", "접수", "누적", "우선순위", "확인 필요", ""],
        pageSlice(rows, st),
        r => [
          { c: reportNo(r.report_id), cls: "num" },
          reasonBadge(r.reason),
          [
            h("span", { class: "strong" }, linkTo(r.reported_name, `#/users/${r.reported_user_id}`)),
            h("span", { class: "sub" }, linkTo(`${r.team_name} · 팀`, `#/teams/${r.team_id}`)),
          ],
          linkTo(r.reporter_name, `#/users/${r.reporter_user_id}`),
          { c: short(r.created_at), cls: "num" },
          { c: `${perTarget.get(r.reported_user_id) ?? 1}건`, cls: "num" },
          NA,
          NA,
          { c: h("button", { class: "btn btn-sm", type: "button", onclick: e => { e.stopPropagation(); navigate(`#/reports/${r.report_id}`); } }, r.status === "RECEIVED" ? "처리하기" : "확인하기"), cls: "actions-cell" },
        ],
        {
          raised: true,
          label: "신고 목록",
          empty: "조건에 맞는 신고가 없어요.",
          rowClass: r => (r.status === "RECEIVED" && (perTarget.get(r.reported_user_id) ?? 0) >= 3 ? "hot" : null),
          onRow: r => navigate(`#/reports/${r.report_id}`),
        },
      ),
      pager(rows.length, st, "건", rerender),
    ];
  };
  container.replaceChildren(...build());

  const reasonSel = selectEl([["", "전체"], ...reasons.map(r => [r, r])], st.reason, { id: "report-reason-filter" });
  const query = h("input", { id: "report-query", class: "input", type: "search", placeholder: "신고번호 · 대상 · 신고자", value: st.q });
  const tabs = () => tabsEl([
    ["RECEIVED", `처리 대기 ${count("RECEIVED")}`],
    ["IN_REVIEW", `처리 중 ${count("IN_REVIEW")}`],
    ["RESOLVED", `처리 완료 ${count("RESOLVED")}`],
    ["DISMISSED", `기각 ${count("DISMISSED")}`],
    ["ALL", "전체"],
  ], st.tab, key => {
    st.tab = key;
    st.page = 1;
    tabHolder.replaceChildren(tabs());
    container.replaceChildren(...build());
  });
  const tabHolder = h("div", {}, tabs());
  reasonSel.addEventListener("change", () => {
    st.reason = reasonSel.value;
    st.page = 1;
    tabHolder.replaceChildren(tabs());
    container.replaceChildren(...build());
  });

  return [
    pageHeader("신고 처리", "회원·채팅·게시물 신고를 확인해 경고·이용 제한·콘텐츠 숨김·기각으로 처리해요 (P11)."),
    h("div", { class: "kpi-row" },
      kpi("처리 대기", `${all.filter(r => r.status === "RECEIVED").length}건`, `전체 ${all.length}건`, "red", () => {
        st.tab = "RECEIVED";
        renderRoute();
      }),
      kpi("처리 중", `${all.filter(r => r.status === "IN_REVIEW").length}건`, `내 담당 ${NA}`),
      kpi("오늘 처리", `${handledToday.length}건`, `기각 ${handledToday.filter(r => r.status === "DISMISSED").length}건`),
      kpi("반복 신고 대상", `${repeat}명`, "30일 내 3건 이상", "amb"),
    ),
    tabHolder,
    h("form", {
      id: "reports-form",
      class: "filter-bar",
      onsubmit: event => {
        event.preventDefault();
        st.q = query.value;
        st.reason = reasonSel.value;
        st.page = 1;
        renderRoute();
      },
    },
      field("신고 유형", reasonSel, 300),
      field("대상 유형", soonSelect("전체"), 170),
      field("우선순위", soonSelect("전체"), 130),
      field("검색", query, 210),
      h("span", { class: "spacer" }),
      btn("초기화", "ghost", () => {
        Object.assign(st, { tab: "RECEIVED", reason: "", q: "", page: 1 });
        renderRoute();
      }, { id: "reset-reports" }),
      h("button", { class: "btn btn-primary", type: "submit" }, "검색"),
    ),
    container,
  ];
}

/* ==================== AD-11 · 신고 상세 · 처리 ==================== */
async function renderReportDetail(reportId) {
  const [list, users] = await Promise.all([loadReportsAll(), loadUsersMap()]);
  const report = list.find(r => r.report_id === reportId);
  if (!report) {
    const err = new Error(errors.report_not_found);
    err.status = 404;
    throw err;
  }
  setCrumb("신고·게시물", "신고 처리", reportNo(report.report_id));
  const team = await api(`/admin/teams/${report.team_id}`).catch(() => null);
  const target = users.get(report.reported_user_id);
  const history = await api("/admin/sanctions?user_id=" + report.reported_user_id);
  const issued = history.find(row => row.report_id === reportId);
  const againstTarget = list.filter(r => r.reported_user_id === report.reported_user_id);

  const context = (team?.recent_messages ?? [])
    .filter(m => new Date(m.created_at) <= new Date(report.created_at))
    .sort((a, b) => new Date(a.created_at) - new Date(b.created_at))
    .slice(-5);

  const radio = (value, text) =>
    h("label", { class: "choice" }, h("input", { type: "radio", name: "resolve-status", value }), text);
  const choices = [
    radio("IN_REVIEW", "검토 중"),
    ...(["RECEIVED", "IN_REVIEW"].includes(report.status)
      ? Object.entries(sanctionLabels).map(([value, label]) => radio(value, label)) : []),
    radio("RESOLVED", "조치 완료"),
    radio("DISMISSED", "신고 기각"),
    radio("RECEIVED", "접수로 되돌리기"),
  ];
  const initial = report.status === "RECEIVED" ? "RESOLVED" : report.status;
  for (const c of choices) {
    const input = c.querySelector("input");
    input.checked = input.value === initial;
  }
  const noteInput = h("textarea", { id: "resolve-note", class: "textarea", maxlength: "500", placeholder: "예: 경고 안내 발송 및 팀 채팅 확인 완료" });
  noteInput.value = report.resolution_note ?? "";

  const resolveForm = h("form", {
    id: "report-resolve-form",
    class: "stack",
    style: "gap:12px",
    onsubmit: event => {
      event.preventDefault();
      const status = choices.map(c => c.querySelector("input")).find(i => i.checked)?.value;
      if (!status) return;
      if (Object.hasOwn(sanctionLabels, status)) {
        sanctionDialog({ report, memo: noteInput.value.trim(), type: status });
        return;
      }
      run(async () => {
        await api(`/admin/reports/${report.report_id}`, {
          method: "PUT",
          body: { status, resolution_note: noteInput.value.trim() || null },
        });
        await loadOverview();
        flash = `신고 상태를 "${lbl(status)}"(으)로 저장했습니다.`;
        setTimeout(() => navigate("#/reports"));
      });
    },
  },
    choices,
    field("처리 사유 · 관리자만 봐요 (선택, 최대 500자)", noteInput),
    field("대상자에게 보낼 안내", h("textarea", { class: "textarea", disabled: true, placeholder: SOON, title: SOON })),
    h("label", { class: "check disabled", title: SOON }, h("input", { type: "checkbox", disabled: true }), "신고자에게 처리 결과 알림"),
    note("경고·이용 제한·영구 정지를 선택하면 회원에게 표시할 사유를 입력할 수 있어요."),
    h("button", { class: "btn btn-primary btn-block", type: "submit" }, "처리 완료"),
  );

  const descParts = [report.reason, `접수 ${full(report.created_at)}`];
  if (report.keywords.length) descParts.push(report.keywords.join(" · "));

  return [
    pageHeader(`신고 처리 · ${reportNo(report.report_id)}`, descParts.join(" · "), [
      btn("← 목록", "secondary", () => navigate("#/reports")),
    ]),
    h("div", { class: "split split-wide" },
      h("div", { class: "stack" },
        card("신고 내용", infoList([
          ["신고 대상", [linkTo(report.reported_name, `#/users/${report.reported_user_id}`), ` (${userNo(report.reported_user_id)})`]],
          ["위치", [linkTo(`${report.team_name} 팀`, `#/teams/${report.team_id}`), " · 팀 채팅"]],
          ["신고자", linkTo(report.reporter_name, `#/users/${report.reporter_user_id}`)],
          ["신고 유형", report.keywords.length ? `${report.reason} (${report.keywords.join(" · ")})` : report.reason],
          ["상세 내용", report.description],
          ["처리 상태", reportBadge(report.status)],
          ["처리자", val(report.reviewer_name)],
          ["처리 시각", full(report.resolved_at)],
          ["처리 메모", val(report.resolution_note)],
        ], true)),
        card("증거 · 채팅 원문 (앞뒤 맥락)", [
          context.length
            ? h("div", { class: "chat-log" }, context.map(m =>
              h("p", { class: `chat-line${m.sender_user_id === report.reported_user_id ? " by-target" : ""}` },
                h("span", { class: "time", text: short(m.created_at) }), `${m.sender_name} · ${m.content}`),
            ))
            : h("p", { class: "empty", text: "신고 시점 이전의 팀 채팅이 없어요." }),
          note("신고 접수 시점의 스냅샷이에요. 작성자가 메시지를 지워도 증거는 처리 후 1년 동안 남아요 (P11). 원문 열람은 처리 이력에 기록돼요."),
        ]),
      ),
      h("div", { class: "stack" },
        card("대상자 이력", infoList([
          ["받은 신고", `${againstTarget.length}건 (처리 완료 ${againstTarget.filter(r => r.status === "RESOLVED").length} · 기각 ${againstTarget.filter(r => r.status === "DISMISSED").length})`],
          ["제재 이력", sanctionHistory(history)],
          ["진행 중 팀", target ? `${target.team_count}개` : NA],
          ["팀원 평가", target?.peer_rating == null ? NA : num(target.peer_rating)],
        ], true), [h("button", { class: "btn btn-sm", type: "button", onclick: () => navigate(`#/users/${report.reported_user_id}`) }, "회원 상세")]),
        issued ? card("처리 결과", sanctionHistory([issued])) : card("처리 결과 선택", resolveForm),
      ),
    ),
  ];
}

/* ==================== AD-16 · 팀 관리 ==================== */
async function renderTeams() {
  setCrumb("매칭·팀", "팀 관리");
  const st = ui.teams;
  const list = await api(queryUrl("/admin/teams", {
    q: st.q.trim(),
    status_filter: st.status,
    date_from: st.from,
    date_to: st.to,
  }));

  const container = h("div", { class: "stack" });
  const build = () => {
    const rerender = rerenderInto(container, build);
    return [
      table(
        ["팀", "경로", "인원", "상태", "남은 시간 · 결원", "평가", ""],
        pageSlice(list, st),
        t => [
          [
            h("span", { class: "strong", text: t.name }),
            h("span", { class: "sub" }, `${day(t.created_at)} 확정 · 팀원 `, t.members.flatMap((m, i) => [i ? ", " : null, linkTo(m.name, `#/users/${m.user_id}`)])),
          ],
          "AI 매칭",
          { c: `${t.members.length}명`, cls: "num" },
          [teamBadge(t), sub(t.message_count ? `메시지 ${t.message_count}건 · 최근 ${short(t.last_message_at)}` : "대화 없음")],
          NA,
          [h("span", { text: `${t.rating_count} / ${t.expected_rating_count} 제출` }), t.average_rating != null ? sub(`평균 ★ ${num(t.average_rating)}`) : null],
          { c: h("button", { class: "btn btn-sm", type: "button", onclick: e => { e.stopPropagation(); navigate(`#/teams/${t.team_id}`); } }, t.open_report_count > 0 ? "확인하기" : "보기"), cls: "actions-cell" },
        ],
        {
          raised: true,
          label: "팀 목록",
          empty: "조건에 맞는 확정 팀이 없어요.",
          rowClass: t => (t.open_report_count > 0 ? "hot" : null),
          onRow: t => navigate(`#/teams/${t.team_id}`),
        },
      ),
      pager(list.length, st, "팀", rerender),
    ];
  };
  container.replaceChildren(...build());

  const query = h("input", { id: "team-query", class: "input", type: "search", placeholder: "팀 이름 · 멤버", value: st.q });
  const status = selectEl([["ALL", "전체"], ["REPORTED", "미처리 신고 발생"], ["ACTIVE", "활동 중 (대화 있음)"], ["QUIET", "대화 없음"]], st.status, { id: "team-status-filter" });
  const from = h("input", { id: "date-from", class: "input", type: "date", value: st.from });
  const to = h("input", { id: "date-to", class: "input", type: "date", value: st.to });
  const submit = () => {
    Object.assign(st, { q: query.value, status: status.value, from: from.value, to: to.value, page: 1 });
    renderRoute();
  };
  status.addEventListener("change", submit);

  return [
    pageHeader("팀 관리", "확정 전 대화부터 팀 종료·평가까지 모든 팀의 상태를 확인해요 (P01 · P02)."),
    tabsEl([
      ["PRE", `확정 전 대화 ${NA}`, false],
      ["CONFIRMED", `확정·진행 중 ${list.length}`],
      ["VACANT", `결원 ${NA}`, false],
      ["RATING", `종료 · 평가 중 ${NA}`, false],
      ["DONE", `종료 완료 ${NA}`, false],
      ["DISBANDED", `해산 ${NA}`, false],
    ], "CONFIRMED", () => {}),
    h("form", {
      id: "teams-form",
      class: "filter-bar",
      onsubmit: event => {
        event.preventDefault();
        submit();
      },
    },
      field("검색", query, 200),
      field("생성 경로", soonSelect("전체 (AI 매칭 · 구인글)"), 200),
      field("경고", status, 160),
      field("확정 시작일", from, 140),
      field("확정 종료일", to, 140),
      h("span", { class: "spacer" }),
      btn("초기화", "ghost", () => {
        Object.assign(st, { q: "", status: "ALL", from: "", to: "", page: 1 });
        renderRoute();
      }, { id: "reset-teams" }),
      h("button", { class: "btn btn-primary", type: "submit" }, "검색"),
    ),
    container,
  ];
}

/* ==================== AD-17 · 팀 상세 ==================== */
async function renderTeamDetail(teamId) {
  const team = await api(`/admin/teams/${teamId}`);
  setCrumb("매칭·팀", "팀 관리", team.name);

  const events = [
    { at: team.created_at, text: `팀 확정 · 팀원 ${team.members.length}명 · 팀 채팅 열림` },
    ...team.members
      .filter(m => m.joined_at && new Date(m.joined_at).getTime() !== new Date(team.created_at).getTime())
      .map(m => ({ at: m.joined_at, text: `${m.name} 합류` })),
    ...team.ratings.map(r => ({ at: r.created_at, text: `${r.rater_name} → ${r.ratee_name} 별점 ${r.score}점` })),
    ...team.reports.map(r => ({ at: r.created_at, text: `${r.reporter_name} → ${r.reported_name} 신고 (${r.reason})` })),
    ...(team.last_message_at ? [{ at: team.last_message_at, text: `최근 팀 채팅 · 전체 ${team.message_count}건` }] : []),
  ].sort((a, b) => new Date(a.at) - new Date(b.at));

  return [
    pageHeader(team.name, `AI 매칭으로 생성 · ${day(team.created_at)} 확정 · 인원 ${team.members.length}명 · 팀장 ${NA}`, [
      btn("← 목록", "secondary", () => navigate("#/teams")),
    ]),
    h("div", { class: "badge-row" },
      teamBadge(team),
      team.report_count ? badge(`신고 ${team.report_count}건 · 미처리 ${team.open_report_count}건`, team.open_report_count ? "red" : "gray") : null,
      team.keywords.map(k => badge(k, "blu")),
    ),
    h("div", { class: "split split-wide" },
      h("div", { class: "stack" },
        card("멤버 · 응답 상태",
          table(["멤버", "역할", "합류 경로", "응답", "상태"], team.members, m => [
            [linkTo(m.name, `#/users/${m.user_id}`), sub([m.email, [m.school, m.department].filter(Boolean).join(" · ")].filter(Boolean).join(" · "))],
            { c: val(m.primary_role), cls: "num" },
            NA,
            NA,
            { c: [badge("확정", "grn"), sub(`합류 ${short(m.joined_at)}`)], cls: "num" },
          ], { empty: "팀원 정보가 없어요." }),
        ),
        card("타임라인", h("div", { class: "timeline" },
          events.map(e => h("div", { class: "row" }, h("span", { class: "when", text: short(e.at) }), h("span", { class: "wrap-text", text: e.text }))),
        )),
        card(`최근 팀 채팅 (최신 ${team.recent_messages.length}건 / 전체 ${team.message_count}건)`,
          team.recent_messages.length
            ? h("div", { class: "chat-log" }, team.recent_messages.map(m =>
              h("p", { class: "chat-line" }, h("span", { class: "time", text: short(m.created_at) }), h("strong", { text: m.sender_name }), ` · ${m.content}`),
            ))
            : h("p", { class: "empty", text: "아직 작성된 팀 채팅 메시지가 없어요." }),
          [],
          { id: "team-chat" },
        ),
        card(`팀원 별점 평가 (${team.ratings.length}건)`,
          table(["평가자", "대상자", "별점", "코멘트", "작성"], team.ratings, r => [
            h("span", { class: "strong", text: r.rater_name }),
            h("span", { class: "strong", text: r.ratee_name }),
            { c: `★ ${r.score} / 5`, cls: "num" },
            h("span", { class: "wrap-text", text: val(r.comment) }),
            { c: short(r.created_at), cls: "num" },
          ], { empty: "아직 제출된 팀원 별점이 없어요." }),
        ),
        card(`이 팀의 신고 내역 (${team.reports.length}건)`, reportsTable(team.reports, "이 팀에 접수된 신고가 없어요.")),
      ),
      h("div", { class: "stack" },
        card("정책 판정", infoList([
          ["최소 인원", NA],
          ["정원", NA],
          ["빈자리 모집", NA],
          ["새 멤버 합류", NA],
          ["채팅", team.message_count ? `메시지 ${team.message_count}건 · 최근 ${short(team.last_message_at)}` : "대화 없음"],
          ["별점 평가", `${team.rating_count} / ${team.expected_rating_count}건${team.average_rating != null ? ` · 평균 ★ ${num(team.average_rating)}` : ""}`],
        ], true)),
        card("팀 정보", infoList([
          ["팀 ID", h("span", { class: "mono", text: team.team_id })],
          ["제안 ID", h("span", { class: "mono", text: team.proposal_id })],
          ["AI 매칭 사유", val(team.match_reason)],
          ["키워드", team.keywords.length ? team.keywords.join(" · ") : NA],
        ], true)),
        card("관리자 조치", [
          note("관리자는 신고·분쟁이 있을 때만 개입해요. 모든 조치는 사유 필수 + 팀원 전원 알림이에요.", "purple"),
          btn("팀 채팅 열람 · 신고 건만, 사유 입력", "secondary", () => $("team-chat")?.scrollIntoView({ behavior: "smooth" }), { class: "btn btn-secondary btn-block" }),
          h("button", { class: "btn btn-secondary btn-block", type: "button", disabled: true, title: SOON }, "멤버 제외"),
          h("button", { class: "btn btn-danger-line btn-block", type: "button", disabled: true, title: SOON }, "팀 해산 처리"),
        ]),
      ),
    ),
  ];
}

/* ==================== 이벤트 바인딩 ==================== */
for (const item of document.querySelectorAll(".nav-item[data-route]")) {
  item.addEventListener("click", () => navigate(`#/${item.dataset.route}`));
}

window.addEventListener("hashchange", renderRoute);

$("login-form").addEventListener("submit", event => {
  event.preventDefault();
  run(async () => {
    const email = $("email").value.trim();
    const password = $("password").value;
    $("password").value = "";
    const result = await api("/auth/token", {
      method: "POST",
      body: { email, password },
      accessToken: null,
    });
    await verifyAndEnter(result.access_token);
    pendingRender = true;
    flash = "관리자 계정으로 로그인했습니다.";
    return "";
  });
});

$("logout").addEventListener("click", () => {
  if (busy) return;
  setSession(null);
  setNotice("로그아웃했습니다.");
  $("email").focus();
});

$("global-search").addEventListener("submit", event => {
  event.preventDefault();
  Object.assign(ui.users, { q: $("global-query").value, tab: "ALL", page: 1 });
  $("global-query").value = "";
  navigate("#/users");
});

const savedToken = sessionStorage.getItem(sessionKey);
if (savedToken) {
  run(async () => {
    await verifyAndEnter(savedToken);
    pendingRender = true;
  });
}
