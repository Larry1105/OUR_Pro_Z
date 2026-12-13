"use strict";

const sanctionLabels = { WARNING: "경고", TEMPORARY: "이용 제한", PERMANENT: "영구 정지" };

function sanctionPeriod(row) {
  if (row.sanction_type === "WARNING") return full(row.starts_at);
  return day(row.starts_at) + " ~ " + (day(row.revoked_at || row.ends_at));
}

function sanctionHistory(rows) {
  return rows.length ? h("div", { class: "timeline" }, rows.map(row =>
    h("div", { class: "wrap-text" },
      sanctionLabels[row.sanction_type], " · ", sanctionPeriod(row), " · ", row.admin_name,
      sub(row.reason), row.revoked_at ? sub("해제 · " + row.revoke_reason) : null))) : "없음";
}

function sanctionActions(row) {
  return lineOf(row.ends_at && btn("연장", "sm", () => sanctionDialog({ row, action: "extend" })),
    btn("해제", "sm", () => sanctionDialog({ row, action: "revoke" })));
}

async function renderSanctions() {
  const rows = await api("/admin/sanctions");
  const layout = adminLayouts.sanctions;
  setCrumb(...layout.crumb);
  const groups = [
    rows.filter(r => r.active),
    rows.filter(r => r.sanction_type === "WARNING"),
    [],
    rows.filter(r => !r.active && r.sanction_type !== "WARNING"),
  ];
  let selected = 0;
  const container = stackOf();
  function draw() {
    const items = groups[selected].map(row => {
      const days = row.active && row.ends_at
        ? Math.ceil((Date.parse(row.ends_at) - Date.now()) / 86400000) : null;
      return { cells: [
        [linkTo(row.user_name, "#/users/" + row.user_id), sub(userNo(row.user_id))],
        badge(sanctionLabels[row.sanction_type], row.active ? "red" : selected === 1 ? "amb" : "gray"),
        sanctionPeriod(row),
        days == null ? NA : days > 0 ? days + "일" : "오늘 해제",
        [row.reason, row.revoked_at ? sub("해제 · " + row.revoke_reason) : null],
        row.report_id ? linkTo(reportNo(row.report_id), "#/reports/" + row.report_id) : "직접 처리",
        row.admin_name, row.active ? sanctionActions(row) : null,
      ] };
    });
    container.replaceChildren(
      tabsEl(layout.tabs.map((title, i) => [i, i === 2 ? title : title + " " + groups[i].length, i !== 2]),
        selected, index => { selected = index; draw(); }),
      operationsTable(layout.tables[0], items));
  }
  draw();
  return [pageHeader(layout.title, "이용 제한·경고 중인 회원을 관리해요. 기간이 끝나면 자동 해제돼요."),
    container, card("이의신청", [operationsTable(layout.tables[1]), note("이의신청은 준비 중이에요.")])];
}

function sanctionDialog({ user, row, action = "issue", report, memo, type = "TEMPORARY" }) {
  const issuing = action === "issue";
  const extending = action === "extend";
  const dialog = h("dialog", { class: "sanction-dialog", "aria-labelledby": "sanction-heading" });
  const kind = selectEl(Object.entries(sanctionLabels), type);
  const duration = selectEl([1, 3, 7, 30].map(n => [String(n), n + "일"]), "7");
  const reason = h("textarea", { class: "textarea", maxlength: 500, required: !extending });
  const category = selectEl(["욕설·괴롭힘", "허위 정보", "광고·스팸", "기타"].map(t => [t,t]), "욕설·괴롭힘");
  const durationField = field(extending ? "연장 기간" : "제한 기간", duration);
  const scope = h("div", { class: "field" }, h("span", {}, "제한 범위"),
    h("label", { class: "check" }, h("input", { type: "checkbox", checked: true, disabled: true }), "전체 서비스"));
  const submit = h("button", { type: "submit", class: "btn btn-primary" });
  const error = h("p", { class: "toast", role: "alert", "data-error": "true" });
  const target = row?.user_name ?? report?.reported_name ?? user?.name;
  function update() {
    durationField.hidden = issuing && kind.value !== "TEMPORARY";
    scope.hidden = issuing && kind.value === "WARNING";
    submit.textContent = issuing ? { WARNING: "경고하기", TEMPORARY: "제한하기", PERMANENT: "영구 정지" }[kind.value]
      : extending ? "연장하기" : "해제하기";
    submit.disabled = !extending && !reason.value.trim();
    reason.maxLength = issuing ? 500 - category.value.length - 3 : 500;
  }
  reason.oninput = kind.onchange = category.onchange = update;
  update();
  const form = h("form", {},
    h("h2", { id: "sanction-heading" }, issuing ? "이용 제한 설정" : extending ? "이용 제한 연장" : "이용 제한 해제"),
    h("p", { class: "text-sub" }, target, row ? " · " + sanctionPeriod(row) : ""),
    issuing && field("조치", kind), (issuing || extending) && durationField, issuing && scope,
    issuing && field("사유 유형", category),
    !extending && field(issuing ? "상세 사유 · 회원에게 보여요" : "해제 사유", reason),
    issuing && note("이미 제한 중인 회원은 제재 회원 메뉴에서 기간을 연장하거나 해제할 수 있어요."),
    error, lineOf(space(), btn("취소", "secondary", () => dialog.close()), submit));
  form.onsubmit = async event => {
    event.preventDefault();
    if (submit.disabled) return;
    const days = Number(duration.value);
    const decision = { sanction_type: kind.value, reason: category.value + " · " + reason.value.trim() };
    if (kind.value === "TEMPORARY") decision.days = days;
    if (issuing && decision.reason.length > 500) {
      error.textContent = "사유 유형을 포함해 500자 이내로 입력해 주세요.";
      return;
    }
    submit.disabled = true;
    try {
      if (report) {
        await api("/admin/reports/" + report.report_id, { method: "PUT",
          body: { status: "RESOLVED", resolution_note: memo || null, sanction: decision } });
      } else if (issuing) {
        await api("/admin/sanctions", { method: "POST", body: { user_id: user.user_id, ...decision } });
      } else {
        await api("/admin/sanctions/" + row.sanction_id + (extending ? "" : "/revoke"),
          { method: extending ? "PATCH" : "POST", body: extending ? { days } : { reason: reason.value.trim() } });
      }
      dialog.close();
      flash = "제재 정보를 저장했습니다.";
      if (report) {
        await loadOverview().catch(() => {});
        navigate("#/reports");
      } else renderRoute();
    } catch (err) {
      error.textContent = err.message;
      if (err.status === 401) {
        dialog.close();
        setSession(null);
      }
    } finally {
      update();
    }
  };
  dialog.append(form);
  document.body.append(dialog);
  const close = () => dialog.close();
  window.addEventListener("hashchange", close);
  dialog.onclose = () => {
    window.removeEventListener("hashchange", close);
    dialog.remove();
  };
  dialog.showModal();
}
