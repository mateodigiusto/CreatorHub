// TheCreatorHub cloud editor: takes one cloud edit at a time from the server, runs Claude Code on it with the API key,
// and reports what it cost. It holds no prompts: the full instructions for each edit come from the server with the job.
import { spawn } from "node:child_process";
import { mkdir, rm, writeFile } from "node:fs/promises";
import path from "node:path";

const URL_ = (process.env.STUDIO_URL || "").replace(/\/$/, "");
const SECRET = process.env.STUDIO_WORKER_SECRET || "";
const MODEL = process.env.STUDIO_EDIT_MODEL || "claude-sonnet-5-5";
const MAX_TURNS = String(Number(process.env.STUDIO_MAX_TURNS) || 250);
const TIMEOUT_MS = (Number(process.env.STUDIO_JOB_MINUTES) || 90) * 60000;
const WORK = process.env.STUDIO_WORK_DIR || "/work";
if (!URL_ || SECRET.length < 24 || !process.env.ANTHROPIC_API_KEY) { console.error("Set STUDIO_URL, STUDIO_WORKER_SECRET (24+ characters) and ANTHROPIC_API_KEY."); process.exit(1); }

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function post(skill, vars) {
  const r = await fetch(URL_ + "/", { method: "POST", headers: { "content-type": "application/json", authorization: "Bearer " + SECRET }, body: JSON.stringify({ skill, vars: vars || {} }) });
  const j = await r.json().catch(() => ({}));
  if (!r.ok || !j.ok) throw new Error(skill + " " + r.status + " " + (j.message || ""));
  return j;
}
function runClaude(dir, prompt) {
  return new Promise((resolve) => {
    const args = ["-p", "--output-format", "json", "--model", MODEL, "--max-turns", MAX_TURNS, "--dangerously-skip-permissions", "--mcp-config", path.join(dir, "mcp.json"), "--strict-mcp-config"];
    const child = spawn("claude", args, { cwd: dir, env: { ...process.env, STUDIO_WORKER_SECRET: "" }, stdio: ["pipe", "pipe", "pipe"] });
    let out = "", err = "", done = false;
    const timer = setTimeout(() => { if (!done) { child.kill("SIGKILL"); } }, TIMEOUT_MS);
    child.stdout.on("data", (d) => { out += d; if (out.length > 4e6) out = out.slice(-2e6); });
    child.stderr.on("data", (d) => { err += d; if (err.length > 2e5) err = err.slice(-1e5); });
    child.on("error", (e) => { done = true; clearTimeout(timer); resolve({ code: -1, out, err: String(e) }); });
    child.on("close", (code) => { done = true; clearTimeout(timer); resolve({ code, out, err }); });
    child.stdin.end(prompt);
  });
}
function readCost(out) {
  try { const start = out.lastIndexOf('{"type":"result"'); const j = JSON.parse(start >= 0 ? out.slice(start) : out); const u = j.usage || {}; return { cents: Math.round((Number(j.total_cost_usd) || 0) * 100 * 100) / 100, inTok: (u.input_tokens || 0) + (u.cache_read_input_tokens || 0) + (u.cache_creation_input_tokens || 0), outTok: u.output_tokens || 0, failed: j.is_error === true }; }
  catch { return { cents: 0, inTok: 0, outTok: 0, failed: true }; }
}
async function one(job) {
  const dir = path.join(WORK, "job-" + job.id.slice(0, 8));
  await rm(dir, { recursive: true, force: true }); await mkdir(dir, { recursive: true });
  await writeFile(path.join(dir, "mcp.json"), JSON.stringify({ mcpServers: { creatorhub: { type: "http", url: URL_ + "/mcp", headers: { Authorization: "Bearer " + SECRET } } } }), { mode: 0o600 });
  let extra = "";
  for (const [i, im] of (job.images || []).entries()) { const f = "inspiration-" + (i + 1) + "." + (im.media_type === "image/png" ? "png" : "jpg"); await writeFile(path.join(dir, f), Buffer.from(im.data, "base64")); extra += "\n- " + f; }
  const prompt = job.brief + (extra ? "\n\nThe creator's inspiration screenshots are in this folder:" + extra : "") + "\n\nUse the creatorhub tools (job_progress, output_url, job_done, job_failed) for job_id \"" + job.id + "\".";
  console.log(new Date().toISOString(), "start", job.id.slice(0, 8), job.title || "");
  const res = await runClaude(dir, prompt);
  const cost = readCost(res.out);
  console.log(new Date().toISOString(), "end", job.id.slice(0, 8), "exit", res.code, "cents", cost.cents);
  // Report the cost. If the edit was not closed (no job_done or job_failed), the server marks it failed so nobody is left waiting.
  await post("worker_usage", { id: job.id, cents: cost.cents, model: MODEL, inTok: cost.inTok, outTok: cost.outTok, closed: false, reason: res.code === null ? "The edit took too long and was stopped. Try a shorter video, or press Run it again." : "" }).catch((e) => console.error("usage", String(e)));
  await rm(dir, { recursive: true, force: true });
}
console.log("TheCreatorHub cloud editor is up. Model:", MODEL);
for (;;) {
  try { const r = await post("worker_claim"); if (r.job) { await one(r.job); continue; } }
  catch (e) { console.error(new Date().toISOString(), "claim", String(e)); await sleep(20000); }
  await sleep(8000);
}
