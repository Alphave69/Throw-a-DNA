#!/usr/bin/env python3
"""Agent Bridge: GitHub Issues (label agent-task) -> Claude Code (headless) -> checks -> branch + PR -> report.

Only the Python standard library, the GitHub CLI (`gh`) and the Claude Code CLI (`claude`) are used.
Secrets never pass through this script: gh and claude keep their own logins.

  python agent_bridge/bridge.py doctor          # check tools, logins, repository access
  python agent_bridge/bridge.py setup-labels    # create the agent-* labels in the repository
  python agent_bridge/bridge.py run             # poll forever (stop: STOP file, Ctrl+C, issue with label agent-stop)
  python agent_bridge/bridge.py run --once      # one poll cycle, then exit
  python agent_bridge/bridge.py stop            # create the STOP file
"""
from __future__ import annotations

import argparse
import datetime as dt
import glob
import json
import logging
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.parse
from pathlib import Path

HERE = Path(__file__).resolve().parent
# Hard limits: not configurable, so a config edit cannot point the bridge at another repository or branch.
REPO = "VibeCodeMode/Roblox-core"
BASE_BRANCH = "claude/find-a-mutant"
BRANCH_RE = re.compile(r"agent/issue-(\d+)")
LABELS = {
    "agent-task": ("0e8a16", "Задание для Agent Bridge"),
    "agent-working": ("fbca04", "Agent Bridge выполняет задание"),
    "agent-done": ("1d76db", "Agent Bridge выполнил задание"),
    "agent-failed": ("d93f0b", "Agent Bridge: ошибка или проверки не прошли"),
    "agent-stop": ("b60205", "Открытый issue с этой меткой останавливает Agent Bridge"),
}
BUSY_LABELS = {"agent-working", "agent-done", "agent-failed"}
SECRET_RE = re.compile(
    r"(gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-ant-[A-Za-z0-9_\-]{10,}"
    r"|AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----)"
)
FIX_COMMAND = "/agent fix"

DEFAULTS: dict = {
    "allowed_authors": [],  # empty: only the GitHub account gh is logged in as
    "workdir": "",  # separate clone used only by the bridge; it is reset with git reset --hard
    "poll_seconds": 60,
    "model": "sonnet",
    "max_budget_usd_per_run": 2.0,
    "max_daily_usd": 10.0,
    "max_attempts_per_issue": 3,
    "claude_timeout_seconds": 1800,
    "check_timeout_seconds": 900,
    "claude_exe": "claude",
    "gh_exe": "gh",
    "git_exe": "git",
    "allowed_tools": [
        "Read", "Edit", "Write", "Glob", "Grep",
        "Bash(lune run:*)", "Bash(rojo build:*)", "Bash(rojo sourcemap:*)", "Bash(luau-lsp analyze:*)",
        "Bash(git status:*)", "Bash(git diff:*)", "Bash(git log:*)",
        "Bash(powershell -NoProfile -ExecutionPolicy Bypass -File blender/run.ps1:*)",
    ],
    "disallowed_tools": ["Bash(git push:*)", "Bash(git commit:*)", "Bash(git checkout:*)", "Bash(git reset:*)",
                         "Bash(gh:*)", "Bash(curl:*)", "WebFetch"],
    "checks": [
        {"name": "Тесты (lune)", "cmds": [["lune", "run", "tests/run.luau"]]},
        {"name": "Типы (luau-lsp)", "requires": ["globalTypes.d.luau"], "cmds": [
            ["rojo", "sourcemap", "default.project.json", "-o", "sourcemap.json"],
            ["luau-lsp", "analyze", "--definitions=globalTypes.d.luau", "--sourcemap=sourcemap.json",
             "--platform=roblox", "src"]]},
        {"name": "Сборка (rojo)", "cmds": [["rojo", "build", "default.project.json", "-o", "{tmp}/agent-check.rbxl"]]},
    ],
    "state_file": "state.json",
    "log_file": "logs/bridge.log",
    "stop_file": "STOP",
    "lock_file": "bridge.lock",
}

log = logging.getLogger("agent_bridge")


class Stop(Exception):
    """Raised when the bridge must stop now (STOP file, agent-stop issue, guard violation)."""


# ---------- pure helpers (unit-tested) ----------

def redact(text: str) -> str:
    return SECRET_RE.sub("[REDACTED]", text or "")


def check_branch(branch: str) -> str:
    if not BRANCH_RE.fullmatch(branch):
        raise Stop(f"refusing to touch branch {branch!r}: only agent/issue-N branches")
    return branch


def label_names(item: dict) -> set:
    return {l["name"] for l in item.get("labels", [])}


def pick_tasks(issues: list, allowed: set) -> list:
    """Open issues with agent-task, not yet taken, written by an allowed author (no pull requests)."""
    return [i for i in issues
            if "pull_request" not in i
            and "agent-task" in label_names(i)
            and not (label_names(i) & BUSY_LABELS)
            and i["user"]["login"] in allowed]


def stop_requested(issues: list, allowed: set) -> bool:
    return any("agent-stop" in label_names(i) and i["user"]["login"] in allowed for i in issues)


def select_feedback(comments: list, reviews: list, allowed: set, seen: set) -> list:
    """New '/agent fix' comments and change requests from allowed authors: [(key, text, review_id|None)]."""
    out = []
    for c in comments:
        key = f"c{c['id']}"
        if key not in seen and c["user"]["login"] in allowed and c.get("body", "").strip().startswith(FIX_COMMAND):
            out.append((key, c["body"].strip()[len(FIX_COMMAND):].strip(), None))
    for r in reviews:
        key = f"r{r['id']}"
        if key not in seen and r["user"]["login"] in allowed and r.get("state") == "CHANGES_REQUESTED":
            out.append((key, (r.get("body") or "").strip(), r["id"]))
    return out


def parse_claude(stdout: str) -> dict:
    """Read the JSON object `claude -p --output-format json` prints (last parseable line)."""
    for line in reversed((stdout or "").strip().splitlines()):
        try:
            data = json.loads(line)
        except ValueError:
            continue
        if isinstance(data, dict):
            return {
                "cost": float(data.get("total_cost_usd") or 0.0),
                "is_error": bool(data.get("is_error")),
                "subtype": data.get("subtype", ""),
                "result": data.get("result") or "",
                "denials": data.get("permission_denials") or [],
                "turns": data.get("num_turns", 0),
            }
    return {"cost": 0.0, "is_error": True, "subtype": "no_json_output", "result": "", "denials": [], "turns": 0}


def build_prompt(issue: dict, feedback: str | None) -> str:
    parts = [
        "Ты — разработчик Roblox-игры Find a Mutant (Luau, Rojo). Текущая папка — клон репозитория на рабочей ветке.",
        f"Задание из GitHub Issue #{issue['number']}: {issue['title']}",
        "", issue.get("body") or "(описание пустое)",
    ]
    if feedback:
        parts += ["", "Замечания ревьюера к Pull Request, которые нужно исправить:", feedback]
    parts += ["", "Правила:",
              "- Прочитай CLAUDE.md и следуй ему. Работай только в этой папке.",
              "- Не делай git commit/push/checkout и не создавай ветки: это сделает Agent Bridge.",
              "- Не публикуй игру, не выдумывай Asset/Game Pass/Product ID, не добавляй секреты, токены и пароли.",
              "- Не заявляй, что проверял в Roblox Studio: Studio здесь не запускается.",
              "- Если задание неясно или опасно, ничего не меняй и объясни почему.",
              "- В конце ответь кратко на русском: что сделано, какие файлы изменены, что не проверено."]
    return "\n".join(parts)


def today() -> str:
    return dt.date.today().isoformat()


def spent_today(state: dict) -> float:
    return float(state.get("spend", {}).get(today(), 0.0))


def add_spend(state: dict, cost: float) -> None:
    spend = state.setdefault("spend", {})
    spend[today()] = round(spent_today(state) + cost, 4)


# ---------- config, state, lock ----------

def load_config(path: Path) -> dict:
    cfg = dict(DEFAULTS)
    if path.exists():
        cfg.update(json.loads(path.read_text(encoding="utf-8")))
    for key in ("repo", "base_branch"):
        if key in cfg:
            raise SystemExit(f"config: '{key}' is fixed in bridge.py ({REPO}, {BASE_BRANCH}) and cannot be set")
    for key in ("state_file", "log_file", "stop_file", "lock_file"):
        cfg[key] = str((HERE / cfg[key]).resolve())
    return cfg


def load_state(cfg: dict) -> dict:
    p = Path(cfg["state_file"])
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {"issues": {}, "seen_feedback": [], "spend": {}}


def save_state(cfg: dict, state: dict) -> None:
    p = Path(cfg["state_file"])
    tmp = p.with_suffix(".tmp")
    tmp.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding="utf-8")
    os.replace(tmp, p)


def pid_alive(pid: int) -> bool:
    if os.name == "nt":
        r = subprocess.run(["tasklist", "/FI", f"PID eq {pid}", "/NH"], capture_output=True, text=True)
        return str(pid) in r.stdout
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def acquire_lock(path: str) -> None:
    p = Path(path)
    for _ in range(2):
        try:
            fd = os.open(p, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            os.write(fd, str(os.getpid()).encode())
            os.close(fd)
            return
        except FileExistsError:
            try:
                pid = int(p.read_text().strip() or 0)
            except (OSError, ValueError):
                pid = 0
            if pid and pid_alive(pid):
                raise SystemExit(f"Agent Bridge уже запущен (PID {pid}, {p}). Второй экземпляр не стартует.")
            p.unlink(missing_ok=True)  # stale lock from a crashed run
    raise SystemExit(f"cannot take lock {p}")


def check_stop(cfg: dict) -> None:
    if Path(cfg["stop_file"]).exists():
        raise Stop(f"STOP file found: {cfg['stop_file']}")


# ---------- process wrappers ----------

def run(args: list, cwd=None, input_text=None, timeout=600, env=None) -> subprocess.CompletedProcess:
    log.debug("run: %s (cwd=%s)", args[:6], cwd)
    return subprocess.run(args, cwd=cwd, input=input_text, capture_output=True, text=True,
                          encoding="utf-8", errors="replace", timeout=timeout, env=env)


def tools_env(cfg: dict) -> dict:
    """PATH plus the folders of check tools given by full path, so Claude can run lune/rojo/luau-lsp too."""
    dirs = {os.path.dirname(c[0]) for chk in cfg["checks"] for c in chk["cmds"] if os.path.isabs(c[0])}
    env = dict(os.environ)
    env["PATH"] = os.pathsep.join(sorted(dirs) + [env.get("PATH", "")])
    return env


def gh(cfg: dict, method: str, path: str, body=None):
    args = [cfg["gh_exe"], "api", "-X", method, path, "-H", "Accept: application/vnd.github+json"]
    if body is not None:
        args += ["--input", "-"]
    r = run(args, input_text=json.dumps(body) if body is not None else None, timeout=120)
    if r.returncode != 0:
        raise RuntimeError(f"gh api {method} {path}: {redact(r.stderr.strip())[:500]}")
    return json.loads(r.stdout) if r.stdout.strip() else None


def repo_path(suffix: str) -> str:
    return f"repos/{REPO}/{suffix}"


def git(cfg: dict, *args: str, check=True, timeout=600) -> str:
    r = run([cfg["git_exe"], *args], cwd=cfg["workdir"], timeout=timeout)
    if check and r.returncode != 0:
        raise RuntimeError(f"git {' '.join(args)}: {redact(r.stderr.strip())[:500]}")
    return r.stdout.strip()


def resolve_exe(name: str, cwd: str | None = None) -> str | None:
    if os.path.isabs(name) and os.path.isfile(name):
        return name
    if cwd and os.path.isfile(os.path.join(cwd, name)):
        return os.path.join(cwd, name)
    return shutil.which(name)


# ---------- GitHub actions ----------

def comment(cfg: dict, number: int, text: str) -> None:
    gh(cfg, "POST", repo_path(f"issues/{number}/comments"), {"body": redact(text)[:60000]})


def set_labels(cfg: dict, number: int, add: list, remove: list) -> None:
    for name in remove:
        try:
            gh(cfg, "DELETE", repo_path(f"issues/{number}/labels/{urllib.parse.quote(name)}"))
        except RuntimeError:
            pass  # label was not on the issue
    if add:
        gh(cfg, "POST", repo_path(f"issues/{number}/labels"), {"labels": add})


def ensure_pr(cfg: dict, branch: str, issue: dict, body: str) -> dict:
    owner = REPO.split("/")[0]
    found = gh(cfg, "GET", repo_path(f"pulls?state=open&head={owner}:{branch}&base={urllib.parse.quote(BASE_BRANCH)}"))
    if found:
        return found[0]
    return gh(cfg, "POST", repo_path("pulls"), {
        "title": f"agent: #{issue['number']} {issue['title']}"[:250],
        "head": branch, "base": BASE_BRANCH, "body": redact(body),
    })


# ---------- work ----------

def prepare_workdir(cfg: dict, branch: str) -> None:
    check_branch(branch)
    wd = Path(cfg["workdir"]).resolve()
    if wd == HERE.parent.resolve() or HERE.resolve().is_relative_to(wd):
        raise Stop("workdir must be a separate clone, not the checkout the bridge runs from")
    if not (wd / ".git").exists():
        wd.parent.mkdir(parents=True, exist_ok=True)
        r = run([cfg["git_exe"], "clone", "--single-branch", "--branch", BASE_BRANCH, f"https://github.com/{REPO}.git", str(wd)],
                timeout=1800)
        if r.returncode != 0:
            raise RuntimeError(f"git clone: {redact(r.stderr.strip())[:500]}")
    url = git(cfg, "remote", "get-url", "origin")
    if REPO.lower() not in url.lower():
        raise Stop(f"workdir origin is {url!r}, expected {REPO}")
    git(cfg, "fetch", "origin", f"+refs/heads/{BASE_BRANCH}:refs/remotes/origin/{BASE_BRANCH}", timeout=1800)
    remote_has = git(cfg, "ls-remote", "--heads", "origin", branch)
    if remote_has:
        git(cfg, "fetch", "origin", f"+refs/heads/{branch}:refs/remotes/origin/{branch}")
    git(cfg, "reset", "--hard")
    git(cfg, "clean", "-fd")
    git(cfg, "checkout", "-B", branch, f"origin/{branch}" if remote_has else f"origin/{BASE_BRANCH}")


def run_claude(cfg: dict, prompt: str) -> dict:
    exe = resolve_exe(cfg["claude_exe"])
    if not exe:
        raise RuntimeError(f"Claude Code CLI not found: {cfg['claude_exe']}")
    args = [exe, "-p", "--output-format", "json", "--model", cfg["model"],
            "--max-budget-usd", str(cfg["max_budget_usd_per_run"]),
            "--permission-mode", "acceptEdits", "--strict-mcp-config", "--no-session-persistence",
            "--allowedTools", *cfg["allowed_tools"], "--disallowedTools", *cfg["disallowed_tools"]]
    log.info("claude: model=%s budget=$%s", cfg["model"], cfg["max_budget_usd_per_run"])
    try:  # prompt goes through stdin: no quoting problems with claude.cmd on Windows
        r = run(args, cwd=cfg["workdir"], input_text=prompt, timeout=cfg["claude_timeout_seconds"],
                env=tools_env(cfg))
    except subprocess.TimeoutExpired:
        return {"cost": 0.0, "is_error": True, "subtype": "timeout", "result": "", "denials": [], "turns": 0}
    log.debug("claude stderr: %s", redact(r.stderr)[-2000:])
    out = parse_claude(r.stdout)
    if out["subtype"] == "no_json_output":
        out["result"] = redact((r.stdout + "\n" + r.stderr).strip())[-2000:]
    return out


def run_checks(cfg: dict) -> list:
    results = []
    with tempfile.TemporaryDirectory() as tmp:
        for chk in cfg["checks"]:
            status, output = "passed", []
            missing = [f for f in chk.get("requires", []) if not (Path(cfg["workdir"]) / f).exists()]
            if missing:
                results.append({"name": chk["name"], "status": "skipped", "output": f"нет файла: {', '.join(missing)}"})
                continue
            for cmd in chk["cmds"]:
                exe = resolve_exe(cmd[0], cfg["workdir"])
                if not exe:
                    status = "skipped"
                    output.append(f"не найдено: {cmd[0]}")
                    break
                argv = [exe] + [a.replace("{tmp}", tmp) for a in cmd[1:]]
                try:
                    r = run(argv, cwd=cfg["workdir"], timeout=cfg["check_timeout_seconds"])
                except subprocess.TimeoutExpired:
                    status = "failed"
                    output.append(f"timeout: {' '.join(cmd)}")
                    break
                output.append(f"$ {' '.join(cmd)}\n{(r.stdout + r.stderr).strip()[-3000:]}")
                if r.returncode != 0:
                    status = "failed"
                    break
            results.append({"name": chk["name"], "status": status, "output": redact("\n".join(output))})
            log.info("check %s: %s", chk["name"], status)
    return results


ICON = {"passed": "✅", "failed": "❌", "skipped": "⚠️ пропущено"}


def report(issue: dict, attempt: int, cfg: dict, state: dict, ai: dict, checks: list,
           branch: str, sha: str | None, pr: dict | None, note: str) -> str:
    lines = [f"### 🤖 Agent Bridge — отчёт по #{issue['number']} (попытка {attempt}/{cfg['max_attempts_per_issue']})",
             "", note, "",
             f"- Модель: `{cfg['model']}`, стоимость запуска: ${ai['cost']:.2f} "
             f"(за сегодня ${spent_today(state):.2f} из ${cfg['max_daily_usd']:.2f})",
             f"- Claude: {'ошибка' if ai['is_error'] else 'готово'} (`{ai['subtype']}`, ходов: {ai['turns']})",
             f"- Ветка: `{branch}`" + (f", коммит `{sha[:9]}`" if sha else ", изменений нет"),
             f"- PR: #{pr['number']}" if pr else "- PR: не создан",
             "- Roblox Studio: не запускался (автоматического теста в Studio нет).", "",
             "| Проверка | Результат |", "|---|---|"]
    lines += [f"| {c['name']} | {ICON[c['status']]} |" for c in checks] or ["| — | не запускались |"]
    if ai["denials"]:
        lines += ["", "Отклонённые разрешения: " + ", ".join(sorted({d.get('tool_name', '?') for d in ai['denials']}))]
    lines += ["", "<details><summary>Ответ Claude</summary>", "", ai["result"][-6000:] or "(пусто)", "", "</details>"]
    for c in checks:
        if c["status"] != "passed":
            lines += ["", f"<details><summary>{c['name']}</summary>", "", "```", c["output"][-4000:], "```", "",
                      "</details>"]
    return redact("\n".join(lines))


def process(cfg: dict, state: dict, issue: dict, feedback: str | None = None) -> None:
    n = issue["number"]
    branch = check_branch(f"agent/issue-{n}")
    rec = state["issues"].setdefault(str(n), {"attempts": 0})
    if rec["attempts"] >= cfg["max_attempts_per_issue"]:
        log.warning("#%s: attempt limit %s reached", n, cfg["max_attempts_per_issue"])
        if not rec.get("limit_reported"):
            comment(cfg, n, f"🤖 Agent Bridge: достигнут лимит попыток ({cfg['max_attempts_per_issue']}). "
                            "Нужно решение человека.")
            rec["limit_reported"] = True
            save_state(cfg, state)
        return
    if spent_today(state) >= cfg["max_daily_usd"]:
        raise Stop(f"daily budget reached: ${spent_today(state):.2f} >= ${cfg['max_daily_usd']:.2f}")
    check_stop(cfg)
    rec["attempts"] += 1
    save_state(cfg, state)
    set_labels(cfg, n, ["agent-working"], ["agent-done", "agent-failed"])
    log.info("#%s: attempt %s, %s", n, rec["attempts"], "fix" if feedback else "task")
    ai = {"cost": 0.0, "is_error": True, "subtype": "not_run", "result": "", "denials": [], "turns": 0}
    checks, sha, pr, ok = [], None, None, False
    note = "Прервано (Ctrl+C или сбой)."
    try:
        prepare_workdir(cfg, branch)
        check_stop(cfg)
        ai = run_claude(cfg, build_prompt(issue, feedback))
        add_spend(state, ai["cost"])
        save_state(cfg, state)
        check_stop(cfg)
        checks = run_checks(cfg)
        changed = git(cfg, "status", "--porcelain")
        if changed:
            git(cfg, "add", "-A")
            if SECRET_RE.search(git(cfg, "diff", "--cached")):
                git(cfg, "reset", "--hard")
                raise Stop(f"#{n}: the change looks like it contains a secret; nothing was committed")
            git(cfg, "commit", "-m", f"agent: #{n} {issue['title']}\n\nAgent Bridge, попытка {rec['attempts']}.")
            sha = git(cfg, "rev-parse", "HEAD")
            git(cfg, "push", "origin", f"HEAD:refs/heads/{check_branch(branch)}", timeout=1800)
            pr = ensure_pr(cfg, branch, issue, f"Задание: #{n}\n\nСоздано Agent Bridge. Отчёт о проверках — в #{n}.")
        failed = [c for c in checks if c["status"] == "failed"]
        ok = not ai["is_error"] and not failed and bool(changed)
        note = ("Задание выполнено, проверки прошли." if ok else
                "Изменений нет." if not changed and not ai["is_error"] else
                "Есть ошибки — смотрите детали ниже.")
    except Stop:
        note = "Agent Bridge остановлен во время задания."
        raise
    except Exception as e:  # report every failure to the issue instead of dying silently
        log.exception("#%s failed", n)
        note = f"Ошибка Agent Bridge: `{redact(str(e))[:500]}`"
    finally:
        body = report(issue, rec["attempts"], cfg, state, ai, checks, branch, sha, pr, note)
        try:
            comment(cfg, n, body)
            if pr:
                comment(cfg, pr["number"], body)
            set_labels(cfg, n, ["agent-done" if ok else "agent-failed"], ["agent-working"])
        except Exception:
            log.exception("#%s: could not post the report", n)
        rec.update({"last_ok": ok, "last_sha": sha, "pr": pr["number"] if pr else rec.get("pr")})
        save_state(cfg, state)
        log.info("#%s: %s, cost $%.2f, today $%.2f", n, "ok" if ok else "failed", ai["cost"], spent_today(state))


def poll_reviews(cfg: dict, state: dict, allowed: set) -> None:
    seen = set(state.setdefault("seen_feedback", []))
    for pr in gh(cfg, "GET", repo_path(f"pulls?state=open&base={urllib.parse.quote(BASE_BRANCH)}&per_page=100")) or []:
        m = BRANCH_RE.fullmatch(pr["head"]["ref"])
        if not m or pr["head"]["repo"]["full_name"] != REPO:
            continue
        comments = gh(cfg, "GET", repo_path(f"issues/{pr['number']}/comments?per_page=100")) or []
        reviews = gh(cfg, "GET", repo_path(f"pulls/{pr['number']}/reviews?per_page=100")) or []
        new = select_feedback(comments, reviews, allowed, seen)
        if not new:
            continue
        texts = []
        for key, text, review_id in new:
            if review_id:
                for rc in gh(cfg, "GET", repo_path(f"pulls/{pr['number']}/reviews/{review_id}/comments")) or []:
                    text += f"\n- {rc['path']}:{rc.get('line') or rc.get('original_line')}: {rc['body']}"
            texts.append(text or "(без текста)")
            seen.add(key)
        state["seen_feedback"] = sorted(seen)
        save_state(cfg, state)
        issue = gh(cfg, "GET", repo_path(f"issues/{m.group(1)}"))
        process(cfg, state, issue, "\n\n".join(texts))


def mark_existing_feedback_seen(cfg: dict, state: dict) -> None:
    """First start: old PR comments are not new instructions."""
    if state.get("feedback_initialized"):
        return
    seen = set(state.get("seen_feedback", []))
    for pr in gh(cfg, "GET", repo_path(f"pulls?state=open&base={urllib.parse.quote(BASE_BRANCH)}&per_page=100")) or []:
        seen |= {f"c{c['id']}" for c in gh(cfg, "GET", repo_path(f"issues/{pr['number']}/comments?per_page=100")) or []}
        seen |= {f"r{r['id']}" for r in gh(cfg, "GET", repo_path(f"pulls/{pr['number']}/reviews?per_page=100")) or []}
    state["seen_feedback"] = sorted(seen)
    state["feedback_initialized"] = True
    save_state(cfg, state)


def cycle(cfg: dict, state: dict, allowed: set) -> None:
    check_stop(cfg)
    # shortcut: one page of 100 issues/PRs per poll; paginate if the queue ever grows past that
    issues = gh(cfg, "GET", repo_path("issues?state=open&per_page=100&labels=agent-task")) or []
    stops = gh(cfg, "GET", repo_path("issues?state=open&per_page=100&labels=agent-stop")) or []
    if stop_requested(stops, allowed):
        raise Stop("open issue with label agent-stop")
    for issue in pick_tasks(issues, allowed):
        process(cfg, state, issue)
        check_stop(cfg)
    poll_reviews(cfg, state, allowed)


def gh_login(cfg: dict) -> str:
    return gh(cfg, "GET", "user")["login"]


def cmd_run(cfg: dict, once: bool) -> int:
    if not cfg["workdir"]:
        raise SystemExit("config.json: set \"workdir\" (a separate folder for the bridge's clone)")
    acquire_lock(cfg["lock_file"])
    try:
        state = load_state(cfg)
        allowed = set(cfg["allowed_authors"]) or {gh_login(cfg)}
        log.info("Agent Bridge started: repo=%s base=%s allowed=%s once=%s", REPO, BASE_BRANCH, sorted(allowed), once)
        mark_existing_feedback_seen(cfg, state)
        while True:
            try:
                cycle(cfg, state, allowed)
            except Stop:
                raise
            except Exception:
                log.exception("poll cycle failed; retry after pause")
            if once:
                return 0
            for _ in range(int(cfg["poll_seconds"])):
                check_stop(cfg)
                time.sleep(1)
    except Stop as e:
        log.warning("stopped: %s", e)
        return 0
    except KeyboardInterrupt:
        log.warning("stopped: Ctrl+C")
        return 0
    finally:
        Path(cfg["lock_file"]).unlink(missing_ok=True)


def cmd_setup_labels(cfg: dict) -> int:
    have = {l["name"] for l in gh(cfg, "GET", repo_path("labels?per_page=100")) or []}
    for name, (color, desc) in LABELS.items():
        if name not in have:
            gh(cfg, "POST", repo_path("labels"), {"name": name, "color": color, "description": desc})
            print(f"created label {name}")
    print("labels OK")
    return 0


def first_existing(patterns: list) -> str | None:
    for p in patterns:
        hits = sorted(glob.glob(os.path.expandvars(p)))
        if hits:
            return hits[-1]
    return None


def cmd_doctor(cfg: dict) -> int:
    rows, bad = [], 0

    def row(name, ok, info, required=True):
        nonlocal bad
        bad += (not ok) and required
        rows.append(f"{'OK  ' if ok else ('FAIL' if required else 'WARN')} {name}: {info}")

    def version(exe, *args):
        p = resolve_exe(exe)
        if not p:
            return None
        try:
            r = run([p, *args], timeout=60)
            return ((r.stdout or r.stderr).strip().splitlines() or ["?"])[0]
        except (OSError, subprocess.TimeoutExpired) as e:
            return f"error: {e}"

    row("Python", sys.version_info >= (3, 10), sys.version.split()[0])
    for name, exe, args in (("git", cfg["git_exe"], ["--version"]), ("GitHub CLI", cfg["gh_exe"], ["--version"]),
                            ("Claude Code CLI", cfg["claude_exe"], ["--version"])):
        v = version(exe, *args)
        row(name, bool(v), v or f"не найден ({exe})")
    try:
        login = gh_login(cfg)
        row("gh login", True, login)
        perms = gh(cfg, "GET", f"repos/{REPO}").get("permissions", {})
        row(f"доступ к {REPO}", perms.get("push", False), json.dumps(perms))
        gh(cfg, "GET", repo_path(f"branches/{urllib.parse.quote(BASE_BRANCH, safe='')}"))
        row(f"ветка {BASE_BRANCH}", True, "есть")
        have = {l["name"] for l in gh(cfg, "GET", repo_path("labels?per_page=100")) or []}
        missing = sorted(set(LABELS) - have)
        row("метки agent-*", not missing, "все есть" if not missing else f"нет: {missing} → setup-labels")
        row("allowed_authors", True, ", ".join(cfg["allowed_authors"]) or f"(пусто → только {login})")
    except Exception as e:
        row("GitHub", False, redact(str(e))[:300] + " → gh auth login")
    row("workdir", bool(cfg["workdir"]), cfg["workdir"] or "не задан в config.json")
    for chk in cfg["checks"]:
        for cmd in chk["cmds"]:
            p = resolve_exe(cmd[0], cfg["workdir"] or None)
            row(f"{chk['name']}: {cmd[0]}", bool(p), p or "не найден — проверка будет пропущена", required=False)
    blender = os.environ.get("BLENDER_EXE") or first_existing([
        r"%ProgramFiles%\Blender Foundation\*\blender.exe",
        r"%ProgramFiles(x86)%\Steam\steamapps\common\Blender\blender.exe",
    ]) or shutil.which("blender")
    row("Blender", bool(blender), blender or "не найден (blender/run.ps1 ищет и в других библиотеках Steam)", False)
    studio = first_existing([r"%LOCALAPPDATA%\Roblox\Versions\*\RobloxStudioBeta.exe",
                             r"%ProgramFiles(x86)%\Roblox\Versions\*\RobloxStudioBeta.exe",
                             "/Applications/RobloxStudio.app"])
    row("Roblox Studio", bool(studio), (studio or "не найден") + " (мост его не запускает)", False)
    print("\n".join(rows))
    print("\nИтог:", "всё нужное есть" if not bad else f"проблем: {bad}")
    return 1 if bad else 0


def setup_logging(cfg: dict) -> None:
    Path(cfg["log_file"]).parent.mkdir(parents=True, exist_ok=True)
    fmt = logging.Formatter("%(asctime)s %(levelname)s %(message)s")
    fh = logging.FileHandler(cfg["log_file"], encoding="utf-8")
    fh.setFormatter(fmt)
    fh.setLevel(logging.DEBUG)
    sh = logging.StreamHandler()
    sh.setFormatter(fmt)
    sh.setLevel(logging.INFO)
    log.setLevel(logging.DEBUG)
    log.handlers[:] = [fh, sh]


def main(argv=None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description="Agent Bridge for Find a Mutant")
    ap.add_argument("command", choices=["doctor", "setup-labels", "run", "stop"])
    ap.add_argument("--once", action="store_true", help="one poll cycle, then exit")
    ap.add_argument("--config", default=str(HERE / "config.json"))
    a = ap.parse_args(argv)
    cfg = load_config(Path(a.config))
    setup_logging(cfg)
    if a.command == "stop":
        Path(cfg["stop_file"]).write_text("stop\n")
        print(f"STOP file created: {cfg['stop_file']}")
        return 0
    if a.command == "doctor":
        return cmd_doctor(cfg)
    if a.command == "setup-labels":
        return cmd_setup_labels(cfg)
    return cmd_run(cfg, a.once)


if __name__ == "__main__":
    sys.exit(main())
