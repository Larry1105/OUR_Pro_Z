"use strict";
const $ = id => document.getElementById(id);
const numbers = Array.from({length: 8}, (_, i) => String(i + 1).padStart(2, "0"));
const students = numbers.map(n => "portfolio" + n + "@dalrigi.example");
const sessions = new Map();
const records = new Map();
const proposals = new Map();
let run = JSON.parse(sessionStorage.getItem("dalrigi-demo-run") || "null");
let busy = false;
let polling = false;
let pollTask = null;

function node(tag, text, parent) {
  const el = document.createElement(tag);
  el.textContent = text;
  parent.append(el);
  return el;
}
function notice(text) { $("status").textContent = text; }
function log(text) {
  const li = document.createElement("li");
  li.textContent = new Date().toLocaleTimeString() + "  " + text;
  $("log").prepend(li);
  if ($("log").children.length > 60) $("log").lastChild.remove();
}
async function action(task) {
  if (busy) return;
  busy = true;
  document.querySelectorAll("button").forEach(b => b.disabled = true);
  try {
    if (pollTask) await pollTask;
    await task();
    notice("완료");
  }
  catch (err) { notice(err.message); log(err.message); }
  finally { busy = false; document.querySelectorAll("button").forEach(b => b.disabled = false); }
}
async function api(email, method, path, body) {
  const headers = {};
  if (email) {
    const token = sessions.get(email);
    if (!token) throw Error(email + " 로그인 필요");
    headers.Authorization = "Bearer " + token;
  }
  if (body !== undefined) headers["Content-Type"] = "application/json";
  const res = await fetch("/v1" + path, {method, headers, body: JSON.stringify(body), cache:"no-store"});
  log([email?.split("@")[0] || "로그인", method, path, res.status].join(" "));
  if (!res.ok) {
    const error = await res.json().catch(() => ({}));
    if (email && res.status === 401) sessions.delete(email);
    const failure = Error(res.status + " " + JSON.stringify(error.detail || res.statusText));
    failure.status = res.status;
    throw failure;
  }
  if (res.status === 204) return null;
  return res.headers.get("content-type")?.includes("application/json") ? res.json() : res.blob();
}
async function login(email) {
  const data = await api(null, "POST", "/auth/token", {email,password:$("password").value});
  sessions.set(email, data.access_token);
  $("session").textContent = students.filter(e => sessions.has(e)).length + " / 8명 로그인";
}
function requireStudents() {
  if (students.some(e => !sessions.has(e))) throw Error("먼저 8명 로그인을 완료하세요.");
}
const title = i => "웹 시연 · " + numbers[i] + ".txt";
async function readItem(i) {
  const items = await api(students[i], "GET", "/me/portfolio-items");
  const item = items.find(x => x.title === title(i));
  records.set(students[i], item);
  drawProjects();
  return item;
}
function drawProjects() {
  $("projects").replaceChildren();
  for (const [i, email] of students.entries()) {
    if (!records.has(email)) continue;
    const box = node("article", "", $("projects"));
    const filename = numbers[i] + ".txt";
    node("h3", filename, box);
    const item = records.get(email);
    const data = item?.normalized_text;
    if (!data) { node("p", item ? "정제 결과 없음 · 다시 등록할 수 있습니다." : "등록 전", box); continue; }

    const table = node("table", "", box);
    table.className = "portfolio-details";
    table.setAttribute("aria-label", filename + " 정제 포트폴리오");
    const rows = node("tbody", "", table);
    for (const [key, label] of [["role", "역할"], ["contribution", "직접 기여"], ["result", "결과"], ["keywords", "키워드"]]) {
      const row = node("tr", "", rows);
      node("th", label, row).scope = "row";
      if (key === "keywords" && Array.isArray(data.keywords) && data.keywords.length) {
        const cell = node("td", "", row);
        const list = node("ul", "", cell);
        list.className = "portfolio-keywords";
        list.setAttribute("role", "list");
        for (const keyword of data.keywords) node("li", keyword, list);
      } else {
        node("td", key === "keywords" ? "없음" : data[key] || "없음", row);
      }
    }
  }
}
async function saveFiles() {
  requireStudents();
  const files = Array.from($("files").files);
  const texts = [];
  if (files.length !== 8) throw Error("01.txt부터 08.txt까지 8개를 모두 선택하세요.");
  for (const n of numbers) {
    const file = files.find(f => f.name === n + ".txt");
    if (!file) throw Error(n + ".txt 파일이 필요합니다.");
    const text = (await file.text()).trim();
    if (!text || [...text].length > 8000) throw Error(file.name + "에 1~8,000자를 입력하세요.");
    texts.push(text);
  }
  for (const [i, text] of texts.entries()) {
    notice(numbers[i] + ".txt 정제 중");
    const item = await readItem(i);
    if (item?.raw_text === text && item.normalized_text) continue;
    if (item) await api(students[i], "PATCH", "/me/portfolio-items/" + item.item_id, {raw_text:text});
    else await api(students[i], "POST", "/me/portfolio-items", {title:title(i),raw_text:text});
    if (!(await readItem(i))?.normalized_text) throw Error(numbers[i] + ".txt 정제 결과가 없습니다. 다시 등록하세요.");
  }
}
function remember() { sessionStorage.setItem("dalrigi-demo-run", JSON.stringify(run)); }
const activeStatuses = new Set(["DRAFT", "QUEUED", "PROCESSING", "PROPOSED"]);

function showSubmitLabel() {
  $("submit").textContent = run?.done ? "8명 다시 매칭" : run ? "현재 시연 종료 후 다시 매칭" : "8명 매칭 신청";
}

async function previousDemoRequests() {
  const lists = await Promise.all(students.map(email => api(email, "GET", "/match-requests")));
  const byKeyword = new Map();
  for (const [index, rows] of lists.entries()) {
    const email = students[index];
    for (const request of rows) {
      const [keyword] = request.keywords;
      const isCurrentRun = run?.ids[email] === request.request_id || run?.keywords[0] === keyword;
      const isSoloDemo = request.keywords.length === 1 && /-[0-9a-f]{8}$/.test(keyword)
        && request.region_filter === "SAME_REGION" && request.grade_filter.join(",") === "2"
        && request.min_team_size === 4 && request.max_team_size === 4
        && request.member_ids.length === 1 && request.member_ids[0] === request.requester_user_id;
      if (!isCurrentRun && !isSoloDemo) continue;
      if (!byKeyword.has(keyword)) byKeyword.set(keyword, []);
      byKeyword.get(keyword).push({email, request, isCurrentRun});
    }
  }
  return [...byKeyword.entries()].flatMap(([keyword, entries]) => {
    const isWebDemo = /-web-demo-[0-9a-f]{8}$/.test(keyword);
    // Older versions had an unmarked suffix but always created requests for all eight accounts.
    const isLegacyDemo = !/-demo-[0-9a-f]{8}$/.test(keyword)
      && new Set(entries.map(entry => entry.email)).size === students.length;
    return entries.filter(entry => activeStatuses.has(entry.request.status)
      && (entry.isCurrentRun || isWebDemo || isLegacyDemo));
  });
}

async function ignoreTransitionConflict(task) {
  try {
    await task();
  } catch (error) {
    if (error.status !== 409) throw error;
  }
}

async function closePreviousDemos() {
  let entries = await previousDemoRequests();
  const deadline = Date.now() + 80000;
  while (entries.length) {
    notice("이전 시연의 신청과 미확정 제안을 종료하는 중");
    const closedProposals = new Set();
    for (const {email, request} of entries) {
      if (request.status === "DRAFT" || request.status === "QUEUED") {
        await ignoreTransitionConflict(() => api(email, "POST", "/match-requests/" + request.request_id + "/cancel"));
      } else if (request.status === "PROPOSED" && request.proposal_id && !closedProposals.has(request.proposal_id)) {
        const path = "/match-proposals/" + request.proposal_id;
        const proposal = await api(email, "GET", path);
        if (proposal.can_respond) {
          await ignoreTransitionConflict(() => api(email, "PUT", path + "/response", {status: "REJECTED"}));
          closedProposals.add(request.proposal_id);
        }
      }
    }
    entries = (await Promise.all(entries.map(async ({email, request}) => ({
      email, request: await api(email, "GET", "/match-requests/" + request.request_id)
    })))).filter(entry => activeStatuses.has(entry.request.status));
    if (entries.length) {
      if (Date.now() >= deadline) throw Error("이전 매칭을 처리 중입니다. 잠시 후 다시 매칭을 눌러 주세요.");
      await new Promise(resolve => setTimeout(resolve, 800));
    }
  }
}

async function submitAll() {
  requireStudents();
  await Promise.all(students.map((_, index) => readItem(index)));
  if (students.some(e => !records.get(e)?.normalized_text)) throw Error("먼저 포트폴리오를 등록하거나 DB 저장본을 조회하세요.");
  const keyword = $("keyword").value.trim();
  if (!keyword || [...keyword].length > 40) throw Error("프로젝트 키워드를 1~40자로 입력하세요.");
  await closePreviousDemos();
  run = {keywords: [keyword + "-web-demo-" + crypto.randomUUID().slice(0, 8)], ids: {}, done: false};
  proposals.clear();
  $("teams").replaceChildren();
  $("progress").textContent = "새 매칭 신청 준비 중";
  remember();
  showSubmitLabel();
  for (const email of students) {
    const row = await api(email, "POST", "/match-requests", {
      keywords: run.keywords, grade_filter: [2], min_team_size: 4, max_team_size: 4
    });
    run.ids[email] = row.request_id;
    remember();
  }
  const submissions = await Promise.allSettled(students.map(email =>
    api(email, "POST", "/match-requests/" + run.ids[email] + "/submit")
  ));
  await refresh();
  const failure = submissions.find(r => r.status === "rejected");
  if (failure) throw failure.reason;
}
async function refresh() {
  requireStudents();
  if (!run) throw Error("아직 이 탭에서 시작한 매칭이 없습니다.");
  proposals.clear();
  const counts = {};
  for (const [email,id] of Object.entries(run.ids)) {
    const r = await api(email,"GET","/match-requests/" + id);
    counts[r.status] = (counts[r.status] || 0) + 1;
    if (!r.proposal_id) continue;
    const p = await api(email,"GET","/match-proposals/" + r.proposal_id);
    const group = proposals.get(p.proposal_id) || {voters:[], emails:[]};
    group.detail = p;
    group.emails.push(email);
    if (p.can_respond) group.voters.push(email);
    if (p.team_id && !group.team) group.team = await api(email,"GET","/teams/" + p.team_id);
    proposals.set(p.proposal_id, group);
  }
  const active = Object.keys(counts).some(status => activeStatuses.has(status));
  run.done = !active && Object.keys(run.ids).length === 8;
  remember();
  showSubmitLabel();
  $("progress").textContent = Object.entries(counts).map(([s,n]) => s + " " + n + "명").join(" · ");
  $("teams").replaceChildren();
  for (const [id,group] of proposals) {
    const box = node("article","",$("teams"));
    node("h3",group.team ? "확정 팀" : "팀 제안 · " + group.detail.status,box);
    node("div",group.detail.parties.flatMap(p => p.members.map(m => m.name)).join(" · "),box);
    node("p",group.detail.reason,box);
    node("small",group.team ? "팀 ID " + group.team.team_id : "제안 ID " + id,box);
    for (const email of group.voters) {
      const b = node("button",email.slice(9,11) + "번 수락",box);
      b.onclick = () => action(async () => {await vote(id,email); await refresh();});
    }
  }
  polling = Boolean(counts.QUEUED || counts.PROCESSING);
}
function vote(id,email) { return api(email,"PUT","/match-proposals/" + id + "/response",{status:"ACCEPTED"}); }
$("login").onclick = () => action(async () => {
  for (const email of students) await login(email);
  if (run) await refresh();
});
$("save").onclick = () => action(saveFiles);
$("load").onclick = () => action(async () => {requireStudents(); for (const i of students.keys()) await readItem(i);});
$("submit").onclick = () => action(submitAll);
showSubmitLabel();
$("refresh").onclick = () => action(refresh);
$("history").onclick = () => action(async () => {
  requireStudents();
  const seen = new Set();
  const output = $("previous");
  output.replaceChildren();
  for (const email of students) {
    const [team] = await api(email,"GET","/teams");
    if (!team || seen.has(team.team_id)) continue;
    seen.add(team.team_id);
    const proposal = await api(email,"GET","/match-proposals/" + team.proposal_id);
    const box = node("article","",output);
    node("h3",new Date(team.confirmed_at).toLocaleString("ko-KR"),box);
    node("div",team.members.map(member => member.name).join(" · "),box);
    node("p",proposal.reason,box);
    node("small","팀 ID " + team.team_id,box);
  }
  if (!seen.size) node("p","확정된 팀이 없습니다.",output);
});
$("vote").onclick = () => action(async () => {
  await refresh();
  for (const [id,group] of proposals) for (const email of group.voters) await vote(id,email);
  await refresh();
});
setInterval(() => {
  if (polling && !busy && !pollTask && !document.hidden) {
    pollTask = refresh().catch(error => {
      polling = false;
      notice(error.message);
      log(error.message);
    }).finally(() => { pollTask = null; });
  }
}, 2500);

const target = {user_id:""};
const accept = {status:"ACCEPTED"};
const req = "/match-requests/{request_id}";
const prop = "/match-proposals/{proposal_id}";
const ops = [
 ["내 프로필","GET","/me"],["프로필·동의 수정","PATCH","/me",{grade:2,consent:{policy_version:"v1",accepted:true}}],
 ["내 학교 인증","GET","/me/school-verifications"],["학교 인증 신청","POST","/me/school-verifications",{school:"hanbit",evidence_base64:""}],
 ["증빙 다운로드","GET","/me/school-verifications/{verification_id}/evidence"],
 ["검수 대기 목록","GET","/admin/school-verifications"],["학교 인증 검수","PUT","/admin/school-verifications/{verification_id}/response",{status:"APPROVED",note:""}],
 ["내 포트폴리오","GET","/me/portfolio-items"],["경험 등록","POST","/me/portfolio-items",{title:"",raw_text:""}],
 ["경험 수정","PATCH","/me/portfolio-items/{item_id}",{raw_text:""}],["경험 삭제","DELETE","/me/portfolio-items/{item_id}"],
 ["친구 코드 검색","GET","/users/by-friend-code/{code}"],["친구 목록","GET","/friendships"],["친구 요청","POST","/friendships",target],
 ["친구 요청 응답","PUT","/friendships/{other_user_id}/response",accept],
 ["내 신청 목록","GET","/match-requests"],["파티 만들기","POST","/match-requests",{grade_filter:[2,3],keywords:["campus-map"],min_team_size:4,max_team_size:4}],
 ["신청 상세","GET",req],["파티 초대","POST",req+"/invites",target],["보낸 초대 목록","GET",req+"/invites"],
 ["받은 초대 목록","GET","/match-requests/invites/incoming"],["초대 응답","PUT",req+"/invites/response",accept],
 ["신청 제출","POST",req+"/submit"],["신청 취소","POST",req+"/cancel"],["제안 상세·점수","GET",prop],
 ["제안 수락·거절","PUT",prop+"/response",accept],["내 팀","GET","/teams"],["팀 상세","GET","/teams/{team_id}"],["내 알림","GET","/notifications"]
];
for (const email of [...students,...[1,2,3,4].map(n => "student"+n+"@dalrigi.example"),"reviewer@dalrigi.example"]) {
  $("actor").add(new Option(email,email));
}
ops.forEach(([name,method],i) => $("operation").add(new Option(name+" · "+method,i)));
function showOperation() {
  const [,method,path,body] = ops[$("operation").selectedIndex];
  $("params").replaceChildren();
  node("code",method+" /v1"+path,$("params"));
  for (const [,key] of path.matchAll(/\{(\w+)\}/g)) {
    const label = node("label",key,$("params"));
    const input = document.createElement("input");
    input.name = key;
    label.append(input);
  }
  if (body?.evidence_base64 === "") {
    const label = node("label","증빙 파일 (최대 2 MiB)",$("params"));
    const input = document.createElement("input"); input.type="file"; input.id="evidence"; label.append(input);
  }
  $("bodyLabel").style.display = body ? "block" : "none";
  $("body").value = body ? JSON.stringify(body,null,2) : "";
}
$("operation").onchange = showOperation;
showOperation();
$("actor").onchange = () => { $("response").textContent = "선택한 계정으로 요청을 보내세요."; };
$("actorLogin").onclick = () => action(async () => {
  await login($("actor").value);
  $("response").textContent = JSON.stringify(await api($("actor").value,"GET","/me"),null,2);
});
$("send").onclick = () => action(async () => {
  const email = $("actor").value;
  const [,method,template,sample] = ops[$("operation").selectedIndex];
  const path = template.replace(/\{(\w+)\}/g,(_,key) => {
    const value = $("params").querySelector('[name="'+key+'"]').value.trim();
    if (!value) throw Error(key+" 값을 입력하세요.");
    return encodeURIComponent(value);
  });
  const body = sample ? JSON.parse($("body").value) : undefined;
  const evidence = $("evidence")?.files[0];
  if (evidence) {
    if (evidence.size > 2097152) throw Error("증빙은 2 MiB까지 등록할 수 있습니다.");
    const bytes = new Uint8Array(await evidence.arrayBuffer());
    let binary = "";
    for (const byte of bytes) binary += String.fromCharCode(byte);
    body.evidence_base64 = btoa(binary);
  }
  if (method === "DELETE" && !confirm("선택한 포트폴리오 항목을 삭제할까요?")) return;
  const result = await api(email,method,path,body);
  if (result instanceof Blob) {
    const url = URL.createObjectURL(result);
    const a = document.createElement("a"); a.href=url; a.download="school-evidence.bin"; a.click();
    setTimeout(() => URL.revokeObjectURL(url),10000);
    $("response").textContent = "증빙 파일 다운로드 완료";
  } else $("response").textContent = result === null ? "204 · 삭제 완료" : JSON.stringify(result,null,2);
});
