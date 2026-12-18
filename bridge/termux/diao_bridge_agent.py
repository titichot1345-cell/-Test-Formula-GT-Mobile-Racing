#!/usr/bin/env python3
"""DIAO AI Bridge v1 — local Termux relay.

The agent only accepts a small allowlist of structured actions. It never runs
shell text or code supplied by a GitHub issue. Git sync is limited to a
fast-forward pull from the configured branch after approval in the Godot dock.
"""

from __future__ import annotations

import argparse
import hmac
import json
import os
import secrets
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

PROTOCOL = "diao.bridge.v1"
OWNER_REPO_DEFAULT = "titichot1345-cell/-Test-Formula-GT-Mobile-Racing"
BRANCH_DEFAULT = "diao-ai-bridge-v1"
HOST_DEFAULT = "127.0.0.1"
PORT_DEFAULT = 8765
POLL_SECONDS = 5
MAX_REQUEST_BYTES = 8192
ALLOWED_ACTIONS = {
    "ping",
    "editor_status",
    "refresh_filesystem",
    "run_main_scene",
    "stop_running_scene",
    "sync_project",
    "sync_and_run",
}


def run_command(args: list[str], timeout: int = 20) -> subprocess.CompletedProcess[str]:
    """Run a fixed argument vector; never use shell=True."""
    return subprocess.run(
        args,
        text=True,
        capture_output=True,
        timeout=timeout,
        check=False,
    )


def normalize_github_remote(value: str) -> str:
    value = value.strip()
    if value.startswith("git@github.com:"):
        value = value.split(":", 1)[1]
    elif value.startswith("https://github.com/"):
        value = value[len("https://github.com/"):]
    elif value.startswith("http://github.com/"):
        value = value[len("http://github.com/"):]
    else:
        return ""
    if value.endswith(".git"):
        value = value[:-4]
    return value.strip("/").lower()


def extract_command(issue: dict[str, Any]) -> dict[str, Any] | None:
    title = str(issue.get("title", ""))
    if not title.startswith("[DIAO]"):
        return None

    # Only accept tasks authored by the repository owner account.
    author = issue.get("author") or {}
    if str(author.get("login", "")).lower() != "titichot1345-cell":
        print(f"[skip] Issue #{issue.get('number')} was not authored by the repository owner.")
        return None

    body = str(issue.get("body") or "").strip()
    try:
        command = json.loads(body)
    except json.JSONDecodeError:
        print(f"[skip] Issue #{issue.get('number')} is not a JSON command.")
        return None

    if not isinstance(command, dict):
        return None
    if command.get("protocol") != PROTOCOL:
        return None
    if command.get("action") not in ALLOWED_ACTIONS:
        print(f"[skip] Issue #{issue.get('number')} uses a non-allowlisted action.")
        return None
    if not isinstance(command.get("request_id"), str) or not command["request_id"]:
        return None
    if len(command["request_id"]) > 64:
        return None
    if not isinstance(command.get("params", {}), dict):
        return None

    return command


class BridgeState:
    def __init__(self, repo: str, branch: str, project_dir: str | None):
        self.repo = repo
        self.branch = branch
        self.project_dir = Path(project_dir).expanduser().resolve() if project_dir else None
        self.lock = threading.RLock()
        self.pending: dict[str, Any] | None = None
        self.token = self._load_or_create_token()

    @staticmethod
    def _load_or_create_token() -> str:
        token_path = Path.home() / ".config" / "diao-bridge" / "token"
        token_path.parent.mkdir(parents=True, exist_ok=True)
        if token_path.exists():
            token = token_path.read_text(encoding="utf-8").strip()
            if token:
                return token

        token = secrets.token_urlsafe(32)
        token_path.write_text(token + "\n", encoding="utf-8")
        try:
            token_path.chmod(0o600)
        except OSError:
            pass
        print("\nPAIRING TOKEN — paste this into the Godot DIAO AI Bridge dock:")
        print(token)
        print("Do not send this token in ChatGPT or put it in GitHub.\n")
        return token

    def poll_github(self) -> None:
        with self.lock:
            if self.pending is not None:
                return

        try:
            result = run_command(
                [
                    "gh", "issue", "list",
                    "--repo", self.repo,
                    "--state", "open",
                    "--search", "in:title DIAO",
                    "--limit", "20",
                    "--json", "number,title,body,author",
                ],
                timeout=25,
            )
        except FileNotFoundError:
            print("[error] GitHub CLI (gh) is not installed.")
            return
        except subprocess.TimeoutExpired:
            print("[error] GitHub issue polling timed out.")
            return

        if result.returncode != 0:
            message = (result.stderr or result.stdout).strip()
            if message:
                print("[error] gh issue list:", message[:500])
            return

        try:
            issues = json.loads(result.stdout or "[]")
        except json.JSONDecodeError:
            print("[error] gh returned invalid JSON.")
            return

        if not isinstance(issues, list):
            return

        for issue in sorted(issues, key=lambda item: int(item.get("number", 0))):
            command = extract_command(issue)
            if command is None:
                continue
            with self.lock:
                if self.pending is None:
                    self.pending = {
                        "issue_number": int(issue["number"]),
                        "title": str(issue.get("title", "")),
                        "command": command,
                    }
                    print(
                        f"[queued] Issue #{issue['number']} "
                        f"action={command['action']} request_id={command['request_id']}"
                    )
            return

    def matches_pending(self, payload: dict[str, Any]) -> bool:
        with self.lock:
            if self.pending is None:
                return False
            command = self.pending["command"]
            return (
                int(payload.get("issue_number", -1)) == self.pending["issue_number"]
                and str(payload.get("request_id", "")) == command["request_id"]
            )

    def get_pending(self) -> dict[str, Any] | None:
        with self.lock:
            return dict(self.pending) if self.pending is not None else None

    def approve(self, payload: dict[str, Any]) -> dict[str, Any]:
        if not self.matches_pending(payload):
            return {"status": "error", "message": "No matching pending command."}

        pending = self.get_pending()
        assert pending is not None
        action = pending["command"]["action"]

        if action not in {"sync_project", "sync_and_run"}:
            return {"status": "ok", "message": "Approval recorded."}

        return self.sync_project()

    def sync_project(self) -> dict[str, Any]:
        if self.project_dir is None:
            return {
                "status": "error",
                "message": "Project path is not configured. Restart the agent with --project-dir.",
            }

        project = self.project_dir
        if not project.is_dir() or not (project / "project.godot").is_file():
            return {"status": "error", "message": "Configured folder is not a Godot project."}

        try:
            branch_result = run_command(
                ["git", "-C", str(project), "branch", "--show-current"],
                timeout=10,
            )
            if branch_result.returncode != 0:
                return {"status": "error", "message": "Could not read the current Git branch."}

            current_branch = branch_result.stdout.strip()
            if current_branch != self.branch:
                return {
                    "status": "error",
                    "message": f"Project is on branch '{current_branch}', expected '{self.branch}'.",
                }

            remote_result = run_command(
                ["git", "-C", str(project), "remote", "get-url", "origin"],
                timeout=10,
            )
            if remote_result.returncode != 0:
                return {"status": "error", "message": "Could not read Git remote 'origin'."}

            if normalize_github_remote(remote_result.stdout) != self.repo.lower():
                return {
                    "status": "error",
                    "message": "Git remote does not match the configured private repository. Pull canceled.",
                }

            status_result = run_command(
                ["git", "-C", str(project), "status", "--porcelain"],
                timeout=10,
            )
            if status_result.returncode != 0:
                return {"status": "error", "message": "Could not check local Git changes."}
            if status_result.stdout.strip():
                return {
                    "status": "error",
                    "message": "Local project has uncommitted changes. Pull canceled to protect local work.",
                }

            pull_result = run_command(
                ["git", "-C", str(project), "pull", "--ff-only", "origin", self.branch],
                timeout=90,
            )
            output = (pull_result.stdout + "\n" + pull_result.stderr).strip()
            if pull_result.returncode != 0:
                return {
                    "status": "error",
                    "message": "Fast-forward sync failed. No reset or force operation was attempted.",
                    "git_output": output[-2500:],
                }

            return {
                "status": "ok",
                "message": "Fast-forward sync completed.",
                "git_output": output[-2500:],
            }
        except FileNotFoundError as error:
            return {"status": "error", "message": f"Required program is missing: {error.filename}"}
        except subprocess.TimeoutExpired:
            return {"status": "error", "message": "Git operation timed out."}

    def finish_issue(self, payload: dict[str, Any], rejected: bool = False) -> dict[str, Any]:
        if not self.matches_pending(payload):
            return {"status": "error", "message": "No matching pending command."}

        pending = self.get_pending()
        assert pending is not None
        issue_number = pending["issue_number"]
        command_id = pending["command"]["request_id"]

        status = "rejected" if rejected else str(payload.get("status", "unknown"))
        detail = str(payload.get("detail", payload.get("reason", "")))[:2500]
        comment = (
            f"DIAO Bridge result\n\n"
            f"- Request: {command_id}\n"
            f"- Status: {status}\n"
            f"- Detail: {detail or '(no detail)'}"
        )

        try:
            comment_result = run_command(
                ["gh", "issue", "comment", str(issue_number), "--repo", self.repo, "--body", comment],
                timeout=30,
            )
            if comment_result.returncode != 0:
                return {
                    "status": "error",
                    "message": "Could not post the result comment: " + (comment_result.stderr or "")[:500],
                }

            close_result = run_command(
                ["gh", "issue", "close", str(issue_number), "--repo", self.repo],
                timeout=30,
            )
            if close_result.returncode != 0:
                return {
                    "status": "error",
                    "message": "Result was posted, but the issue could not be closed.",
                }
        except FileNotFoundError:
            return {"status": "error", "message": "GitHub CLI (gh) is not installed."}
        except subprocess.TimeoutExpired:
            return {"status": "error", "message": "GitHub result update timed out."}

        with self.lock:
            if self.pending and self.pending["issue_number"] == issue_number:
                self.pending = None
        print(f"[completed] Issue #{issue_number}: {status}")
        return {"status": "ok"}


class BridgeHandler(BaseHTTPRequestHandler):
    state: BridgeState

    def log_message(self, fmt: str, *args: Any) -> None:
        print("[http] " + (fmt % args))

    def _authorized(self) -> bool:
        header = self.headers.get("Authorization", "")
        expected = "Bearer " + self.state.token
        return hmac.compare_digest(header, expected)

    def _send_json(self, status: int, data: dict[str, Any]) -> None:
        raw = json.dumps(data, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(raw)

    def _read_json(self) -> dict[str, Any] | None:
        try:
            size = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            return None
        if size < 0 or size > MAX_REQUEST_BYTES:
            return None
        try:
            value = json.loads(self.rfile.read(size).decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError):
            return None
        return value if isinstance(value, dict) else None

    def do_GET(self) -> None:
        if not self._authorized():
            self._send_json(401, {"status": "error", "message": "Unauthorized"})
            return

        path = urlparse(self.path).path
        if path == "/health":
            self._send_json(200, {"ok": True, "service": "DIAO AI Bridge", "repo": self.state.repo})
        elif path == "/next":
            pending = self.state.get_pending()
            if pending is None:
                self._send_json(200, {"status": "empty"})
            else:
                self._send_json(200, {"status": "pending", **pending})
        else:
            self._send_json(404, {"status": "error", "message": "Not found"})

    def do_POST(self) -> None:
        if not self._authorized():
            self._send_json(401, {"status": "error", "message": "Unauthorized"})
            return

        payload = self._read_json()
        if payload is None:
            self._send_json(400, {"status": "error", "message": "Invalid or oversized JSON body"})
            return

        path = urlparse(self.path).path
        if path == "/approve":
            result = self.state.approve(payload)
        elif path == "/result":
            result = self.state.finish_issue(payload, rejected=False)
        elif path == "/reject":
            result = self.state.finish_issue(payload, rejected=True)
        else:
            self._send_json(404, {"status": "error", "message": "Not found"})
            return

        self._send_json(200 if result.get("status") == "ok" else 409, result)


def main() -> int:
    parser = argparse.ArgumentParser(description="DIAO AI Bridge local Termux agent")
    parser.add_argument("--repo", default=OWNER_REPO_DEFAULT, help="GitHub owner/repository")
    parser.add_argument("--branch", default=BRANCH_DEFAULT, help="Allowed fast-forward sync branch")
    parser.add_argument("--project-dir", default=os.environ.get("DIAO_PROJECT_DIR"), help="Local Godot project folder")
    parser.add_argument("--host", default=HOST_DEFAULT, help="Bind address (must remain loopback)")
    parser.add_argument("--port", type=int, default=PORT_DEFAULT)
    args = parser.parse_args()

    if args.host not in {"127.0.0.1", "localhost"}:
        parser.error("For safety, DIAO Bridge only binds to localhost (127.0.0.1).")
    if "/" not in args.repo or args.repo.startswith("/") or args.repo.endswith("/"):
        parser.error("--repo must be in owner/repository format.")

    state = BridgeState(args.repo, args.branch, args.project_dir)
    try:
        auth = run_command(["gh", "auth", "status", "--hostname", "github.com"], timeout=15)
    except FileNotFoundError:
        print("Install GitHub CLI first: pkg install gh")
        return 2

    if auth.returncode != 0:
        print("GitHub CLI is not authenticated. Run: gh auth login --hostname github.com --web")
        return 2

    BridgeHandler.state = state
    server = ThreadingHTTPServer((args.host, args.port), BridgeHandler)
    server.daemon_threads = True

    def poll_loop() -> None:
        while True:
            state.poll_github()
            time.sleep(POLL_SECONDS)

    poll_thread = threading.Thread(target=poll_loop, name="diao-github-poller", daemon=True)
    poll_thread.start()

    print(f"DIAO AI Bridge listening only on http://{args.host}:{args.port}")
    print(f"GitHub queue: {args.repo} (branch for sync: {args.branch})")
    if state.project_dir:
        print(f"Godot project folder: {state.project_dir}")
    else:
        print("Project folder not configured; sync_project and sync_and_run will be unavailable.")
    print("Keep this Termux session running while using the Godot bridge.")
    try:
        server.serve_forever(poll_interval=0.5)
    except KeyboardInterrupt:
        print("\nStopping DIAO AI Bridge.")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
