#!/usr/bin/env python3
"""
Auto Interview Agent — acts like a user, continuously takes interviews in the
Java Interview Prep app and submits answers via the backend API.

Usage examples:
  python auto_interview_agent.py
  python auto_interview_agent.py --base-url http://localhost:4000/api --email user@example.com --password user12345
  python auto_interview_agent.py --sessions 0 --level JUNIOR --delay 5
  python auto_interview_agent.py --llm-base-url https://api.openai.com/v1 --llm-api-key ... --llm-model gpt-4o-mini

Env vars (CLI args override):
  API_BASE_URL, AGENT_EMAIL, AGENT_PASSWORD, AGENT_LEVEL, AGENT_SESSIONS,
  AGENT_DELAY, LLM_BASE_URL, LLM_API_KEY, LLM_MODEL
"""

from __future__ import annotations

import argparse
import csv
import json
import os
import random
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any


def env(name: str, default: str = "") -> str:
    return os.environ.get(name, default)


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Continuously run interview sessions as a user agent.")
    p.add_argument("--base-url", default=env("API_BASE_URL", "http://localhost:4000/api"))
    p.add_argument("--email", default=env("AGENT_EMAIL", "user@example.com"))
    p.add_argument("--password", default=env("AGENT_PASSWORD", "user12345"))
    p.add_argument("--level", default=env("AGENT_LEVEL", "JUNIOR"), choices=["JUNIOR", "MIDDLE", "SENIOR"])
    p.add_argument("--sessions", type=int, default=int(env("AGENT_SESSIONS", "0")), help="0 = infinite")
    p.add_argument("--delay", type=float, default=float(env("AGENT_DELAY", "3")), help="Seconds between sessions")
    p.add_argument("--answer-delay", type=float, default=float(env("AGENT_ANSWER_DELAY", "1.5")), help="Seconds between answers")
    p.add_argument("--llm-base-url", default=env("LLM_BASE_URL", env("OPENAI_BASE_URL", "")))
    p.add_argument("--llm-api-key", default=env("LLM_API_KEY", env("OPENAI_API_KEY", "")))
    p.add_argument("--llm-model", default=env("LLM_MODEL", "gpt-4o-mini"))
    p.add_argument("--register", action="store_true", help="Try to register if login fails")
    p.add_argument("--dry-run", action="store_true", help="Generate answers but do not submit")
    p.add_argument("--report-file", default="", help="Write session summary report to .json or .csv file")
    return p.parse_args()


class ApiError(RuntimeError):
    pass


def http_json(method: str, url: str, body: dict | None = None, token: str | None = None, timeout: int = 60) -> Any:
    data = None
    headers = {"Accept": "application/json"}
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read()
            if not raw:
                return {}
            return json.loads(raw.decode("utf-8"))
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", errors="replace")
        try:
            payload = json.loads(raw)
        except Exception:
            payload = {"error": raw}
        raise ApiError(f"HTTP {e.code} {method} {url}: {payload}") from e
    except urllib.error.URLError as e:
        raise ApiError(f"Network error {method} {url}: {e}") from e


class LlmClient:
    def __init__(self, base_url: str, api_key: str, model: str):
        self.base_url = base_url.rstrip("/")
        self.api_key = api_key
        self.model = model

    @property
    def enabled(self) -> bool:
        return bool(self.base_url and self.api_key)

    def chat(self, system: str, user: str) -> str | None:
        if not self.enabled:
            return None
        url = self.base_url + "/chat/completions"
        body = {
            "model": self.model,
            "temperature": 0.7,
            "messages": [
                {"role": "system", "content": system},
                {"role": "user", "content": user},
            ],
        }
        try:
            resp = http_json("POST", url, body, token=self.api_key)
            return resp["choices"][0]["message"]["content"]
        except Exception as e:
            print(f"[llm] warning: {e}")
            return None


def generate_answer(llm: LlmClient, question: str, level: str) -> str:
    system = (
        "You are a Java interview candidate. Answer naturally like a real person at the requested level. "
        "Be plausible and mostly correct, but not perfect; include a small gap or uncertainty sometimes. "
        "Keep it concise (3-8 sentences). Answer in Russian if the question is in Russian, otherwise match the question language."
    )
    user = f"Level: {level}\nInterview question: {question}\nWrite the candidate's answer only."
    text = llm.chat(system, user)
    if text:
        return text.strip()
    # Fallback: simple template answer.
    templates = [
        f"По вопросу '{question[:80]}': я бы объяснил это через основные концепции Java и привёл практический пример. "
        f"На уровне {level} важно также упомянуть типичные ошибки и когда применять этот подход на практике.",
        f"Если коротко, это связано с тем, как Java управляет поведением в рантайме. "
        f"Я бы добавил пример кода и уточнил ограничения, но сейчас могу упустить некоторые edge cases.",
        f"Я сталкивался с похожим в учебных задачах: сначала определяем цель, потом выбираем подходящий механизм языка/фреймворка. "
        f"Для {level} я бы также сравнил альтернативы и их trade-offs.",
    ]
    return random.choice(templates)


def generate_code(llm: LlmClient, task: dict, level: str) -> str:
    title = str(task.get("title", "Coding task"))
    desc = str(task.get("description", ""))
    starter = str(task.get("starterCode", ""))
    system = (
        "You are a Java interview candidate. Write Java code that solves the task. "
        "Keep it simple and realistic for the level. Return only Java code, no markdown fences."
    )
    user = f"Level: {level}\nTask: {title}\nDescription: {desc}\nStarter code:\n{starter}\n"
    text = llm.chat(system, user)
    if text:
        cleaned = text.strip()
        if cleaned.startswith("```"):
            cleaned = cleaned.strip("`")
            # remove optional language tag
            lines = cleaned.splitlines()
            if lines and lines[0].strip().lower() in {"java", ""}:
                lines = lines[1:]
            cleaned = "\n".join(lines).strip()
        return cleaned or starter
    if starter.strip():
        return starter
    return (
        "public class Solution {\n"
        "    public static void main(String[] args) {\n"
        "        // TODO: implement\n"
        "    }\n"
        "}\n"
    )


def login_or_register(args: argparse.Namespace) -> str:
    base = args.base_url.rstrip("/")
    try:
        resp = http_json("POST", base + "/auth/login", {"email": args.email, "password": args.password})
        token = resp.get("token")
        if not token:
            raise ApiError(f"No token in login response: {resp}")
        print(f"[auth] logged in as {args.email}")
        return token
    except ApiError as e:
        if not args.register:
            raise
        print(f"[auth] login failed, trying register: {e}")
        resp = http_json("POST", base + "/auth/register", {"email": args.email, "password": args.password})
        token = resp.get("token")
        if not token:
            raise ApiError(f"No token in register response: {resp}")
        print(f"[auth] registered and logged in as {args.email}")
        return token


def run_session(args: argparse.Namespace, token: str, llm: LlmClient, session_num: int) -> dict:
    base = args.base_url.rstrip("/")
    start = http_json("POST", base + "/interviews/start", {"level": args.level}, token=token)
    session = start.get("session", {})
    session_id = session.get("id")
    questions = start.get("questions", []) or []
    coding_tasks = start.get("codingTasks", []) or []
    print(f"\n[session {session_num}] started id={session_id} level={args.level} questions={len(questions)} coding={len(coding_tasks)}")

    question_scores: list[int] = []
    code_scores: list[int] = []
    overall_score = None
    problem_areas = 0
    status = "PASS"
    error_message = ""

    try:
        for i, q in enumerate(questions, start=1):
            qid = q.get("id")
            prompt = str(q.get("prompt", ""))
            topic = q.get("topic", {}).get("name") if isinstance(q.get("topic"), dict) else ""
            print(f"[session {session_num}] Q{i}/{len(questions)} topic={topic}: {prompt[:120]}")
            answer_text = generate_answer(llm, prompt, args.level)
            print(f"[session {session_num}] A{i}: {answer_text[:140]}{'...' if len(answer_text) > 140 else ''}")
            if not args.dry_run:
                resp = http_json("POST", f"{base}/interviews/{session_id}/answer", {
                    "questionId": qid,
                    "answerText": answer_text,
                }, token=token)
                feedback = resp.get("feedback", {})
                score = feedback.get("score")
                if isinstance(score, int):
                    question_scores.append(score)
                print(f"[session {session_num}] feedback score={feedback.get('score')} gaps={feedback.get('gaps')}")
            time.sleep(max(0, args.answer_delay))

        for i, task in enumerate(coding_tasks, start=1):
            title = str(task.get("title", "task"))
            print(f"[session {session_num}] CODE{i}/{len(coding_tasks)}: {title}")
            code = generate_code(llm, task, args.level)
            if not args.dry_run:
                resp = http_json("POST", f"{base}/interviews/{session_id}/code", {
                    "taskId": task.get("id"),
                    "code": code,
                    "language": "java",
                }, token=token)
                feedback = resp.get("feedback", {})
                score = feedback.get("score")
                if isinstance(score, int):
                    code_scores.append(score)
                print(f"[session {session_num}] code feedback score={feedback.get('score')}")
            time.sleep(max(0, args.answer_delay))

        report = {}
        if not args.dry_run:
            complete = http_json("POST", f"{base}/interviews/{session_id}/complete", {}, token=token)
            overall_score = complete.get("overallScore")
            print(f"[session {session_num}] completed overallScore={overall_score}")
            try:
                report = http_json("GET", f"{base}/interviews/{session_id}/report", token=token)
                problem_areas = len(report.get("problemAreas", []))
                print(f"[session {session_num}] report problems={problem_areas}")
            except Exception as e:
                print(f"[session {session_num}] report fetch warning: {e}")
        return {
            "session_num": session_num,
            "session_id": session_id,
            "status": status,
            "level": args.level,
            "questions": len(questions),
            "coding_tasks": len(coding_tasks),
            "question_scores": question_scores,
            "code_scores": code_scores,
            "overall_score": overall_score,
            "problem_areas": problem_areas,
            "error": error_message,
            "report": report if not args.dry_run else {},
        }
    except Exception as e:
        return {
            "session_num": session_num,
            "session_id": session_id,
            "status": "FAIL",
            "level": args.level,
            "questions": len(questions),
            "coding_tasks": len(coding_tasks),
            "question_scores": question_scores,
            "code_scores": code_scores,
            "overall_score": overall_score,
            "problem_areas": problem_areas,
            "error": str(e),
            "report": {},
        }


def write_report_file(path_str: str, results: list[dict], args: argparse.Namespace) -> None:
    if not path_str:
        return
    path = Path(path_str)
    path.parent.mkdir(parents=True, exist_ok=True)
    ext = path.suffix.lower()
    summary = {
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "base_url": args.base_url,
        "email": args.email,
        "level": args.level,
        "sessions_requested": args.sessions,
        "llm_enabled": bool(args.llm_base_url and args.llm_api_key),
        "results": results,
    }

    if ext == ".json":
        path.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
        return

    if ext == ".csv":
        fieldnames = [
            "session_num", "session_id", "status", "level", "questions", "coding_tasks",
            "question_scores", "code_scores", "overall_score", "problem_areas", "error",
        ]
        with path.open("w", encoding="utf-8", newline="") as f:
            writer = csv.DictWriter(f, fieldnames=fieldnames)
            writer.writeheader()
            for r in results:
                row = {k: r.get(k, "") for k in fieldnames}
                row["question_scores"] = ";".join(str(s) for s in r.get("question_scores", []))
                row["code_scores"] = ";".join(str(s) for s in r.get("code_scores", []))
                writer.writerow(row)
        return

    # Default to JSON if unknown extension
    path.with_suffix(path.suffix + ".json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")


def main() -> int:
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass

    args = parse_args()
    llm = LlmClient(args.llm_base_url, args.llm_api_key, args.llm_model)
    print("[agent] auto interview agent starting")
    print(f"[agent] base_url={args.base_url} email={args.email} level={args.level} sessions={'infinite' if args.sessions == 0 else args.sessions}")
    print(f"[agent] llm={'enabled' if llm.enabled else 'disabled (template answers)'}")
    if args.report_file:
        print(f"[agent] report_file={args.report_file}")

    try:
        token = login_or_register(args)
    except Exception as e:
        print(f"[auth] failed: {e}")
        return 1

    results: list[dict] = []
    session_num = 0
    while True:
        session_num += 1
        result = None
        try:
            result = run_session(args, token, llm, session_num)
        except ApiError as e:
            msg = str(e)
            print(f"[session {session_num}] error: {msg}")
            result = {
                "session_num": session_num,
                "session_id": None,
                "status": "FAIL",
                "level": args.level,
                "questions": 0,
                "coding_tasks": 0,
                "question_scores": [],
                "code_scores": [],
                "overall_score": None,
                "problem_areas": 0,
                "error": msg,
                "report": {},
            }
            # Re-login on auth errors, then continue.
            if "HTTP 401" in msg or "Unauthorized" in msg:
                try:
                    token = login_or_register(args)
                except Exception as auth_e:
                    print(f"[auth] re-login failed: {auth_e}")
                    time.sleep(5)
            else:
                time.sleep(3)
        except KeyboardInterrupt:
            print("\n[agent] stopped by user")
            write_report_file(args.report_file, results, args)
            return 0
        except Exception as e:
            print(f"[session {session_num}] unexpected error: {e}")
            result = {
                "session_num": session_num,
                "session_id": None,
                "status": "FAIL",
                "level": args.level,
                "questions": 0,
                "coding_tasks": 0,
                "question_scores": [],
                "code_scores": [],
                "overall_score": None,
                "problem_areas": 0,
                "error": str(e),
                "report": {},
            }
            time.sleep(3)

        if result is not None:
            results.append(result)
            write_report_file(args.report_file, results, args)

        if args.sessions > 0 and session_num >= args.sessions:
            print("[agent] completed requested sessions")
            write_report_file(args.report_file, results, args)
            return 0
        print(f"[agent] sleeping {args.delay}s before next session...")
        time.sleep(max(0, args.delay))


if __name__ == "__main__":
    raise SystemExit(main())
