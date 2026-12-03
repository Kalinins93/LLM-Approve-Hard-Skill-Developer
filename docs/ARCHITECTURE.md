# Architecture

## Product scope

Java interview preparation platform with:
- User registration and private learning profile.
- Admin UI for content/account management.
- Interview sessions with LLM interviewer and evaluation.
- Live Java coding tasks.
- Private knowledge statistics.
- Post-interview reinforcement: tests and explanations for problematic areas.

## Critical privacy rule

**User learning data is private to the owning user.**

Admin MUST NOT access:
- who has which level, knowledge gaps, or problem areas;
- knowledge statistics per user;
- interview sessions, answers, scores;
- code submissions/results tied to user;
- problem areas;
- reinforcement items.

Admin MAY access only system-level operational metrics without person/knowledge linkage (if explicitly added later).

Admin MAY access:
- account metadata required for administration (email, role, status, createdAt);
- content templates (topics, questions, coding tasks, rubrics);
- system configuration.

## Roles

| Role | Capabilities |
|---|---|
| `USER` | Register/login, take interviews, solve coding tasks, view own stats/report/reinforcement |
| `ADMIN` | Manage content and user account status; no access to user learning data |

## Domain flow

```text
Interview Session
  -> Question/Answer + Live Coding Submission
  -> Evaluation (LLM rubric + deterministic coding checks)
  -> Problem Areas (topic, severity, evidence)
  -> Reinforcement Plan (tests + explanations + practice)
  -> Private User Knowledge Stats update
```

## Data ownership

All rows in learning tables include `userId` and are queried with owner filter:
- `InterviewSession.userId`
- `SessionAnswer.userId`
- `CodeSubmission.userId`
- `SessionEvaluation.userId`
- `ProblemArea.userId`
- `ReinforcementItem.userId`
- `UserKnowledgeStat.userId`

Admin endpoints never join/select these tables for user inspection.

## API surface (MVP)

### Auth
- `POST /api/auth/register` - user self-registration
- `POST /api/auth/login`
- `GET /api/auth/me`

### Admin (ADMIN only)
- `GET/POST/PUT/DELETE /api/admin/topics`
- `GET/POST/PUT/DELETE /api/admin/questions`
- `GET/POST/PUT/DELETE /api/admin/coding-tasks`
- `GET /api/admin/users` - account metadata only
- `PATCH /api/admin/users/:id/status` - activate/disable

### User (USER only, owner-scoped)
- `POST /api/interviews/start`
- `POST /api/interviews/:id/answer`
- `POST /api/interviews/:id/code`
- `POST /api/interviews/:id/complete`
- `GET /api/interviews/:id/report`
- `GET /api/stats` - private knowledge stats
- `GET /api/reinforcement` - private reinforcement plan
- `POST /api/reinforcement/:id/complete`

## Live coding

- Frontend: Monaco editor.
- Backend: stores submission, checks via test cases and/or LLM review.
- MVP: editor + автопроверка тестами/LLM (без реального выполнения произвольного Java-кода в sandbox).
- Future: pluggable sandbox runner (Docker, timeout, memory/cpu limit, no network, temp workspace).

## LLM evaluation

Input: question, rubric, user answer/code, test results.
Output JSON:
```json
{
  "score": 0,
  "criteria": {"correctness": 0, "completeness": 0, "depth": 0, "clarity": 0},
  "strengths": [],
  "gaps": [],
  "problemAreas": [{"topic": "", "severity": "low|medium|high", "reason": ""}],
  "idealAnswer": "",
  "followUp": ""
}
```

LLM output is treated as untrusted; validate schema before persisting.

## LLM improvement agent (planned)

- **Real-time watcher**: observes interview answers, coding mistakes, and detected problem areas.
- **Proposal generator**: drafts an MVP improvement plan (targeted tests, explanations, practice tasks, focus topics).
- **User as reviewer**: user reviews/edits/approves/rejects proposals; agent iterates with user advice.
- **Privacy**: proposals are private to the owning user; admin has no access.

## Security controls

- Passwords: bcrypt/argon2 hash.
- Auth: JWT access token, short TTL.
- RBAC middleware on every route.
- Owner checks on every user-data query.
- DTO allowlists: admin user DTO excludes learning data.
- Audit log: admin actions only, no private answer content.
- Rate limiting on auth and LLM endpoints.
