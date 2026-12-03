# Java Interview Prep

MVP-приложение для подготовки к Java-собеседованиям с LLM, лайв-кодингом, приватной статистикой и персональным закреплением проблемных тем.

## Принятые MVP-допущения

- **Auth**: email + password, JWT, самостоятельная регистрация пользователя; админ создаётся seed-скриптом.
- **Live coding (MVP)**: редактор Monaco + автопроверка тестами/LLM. Интерфейс runner изолирован; реальный Docker/sandbox runner можно подключить позже.
- **Приватность**: статистика знаний, оценки, ответы, проблемные темы и reinforcement доступны **только владельцу-пользователю**. Админ не видит, у кого какой уровень и какие проблемы; персональные учебные данные недоступны. System-level операционные метрики без привязки к человеку допустимы.
- **LLM**: провайдер через OpenAI-compatible API (`LLM_API_KEY`, `LLM_BASE_URL`, `LLM_MODEL`).

## Структура

```text
java-interview-prep/
  .github/workflows/ci.yml
  docs/ARCHITECTURE.md
  backend/                 # Express + TypeScript + Prisma + SQLite/Postgres
  frontend/                # Flutter (web/mobile/desktop)
```

## Быстрый старт

### 1. Backend

```bash
cd backend
cp .env.example .env
npm install
npm run prisma:generate
npm run prisma:migrate
npm run seed
npm run dev
```

Backend: `http://localhost:4000`

### 2. Frontend (Flutter)

```bash
cd frontend
flutter pub get
# Если папки платформ отсутствуют (android/ios/web/...):
flutter create . --platforms=web,android,ios,windows,macos,linux
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:4000/api
```

Для других устройств: `flutter run -d android|ios|windows|macos|linux`.

## Тестовые аккаунты (после seed)

- Admin: `admin@example.com` / `admin12345`
- User: `user@example.com` / `user12345`

## Ключевые правила безопасности

- Все пользовательские учебные данные фильтруются по `ownerId === currentUser.id`.
- Админские маршруты не возвращают оценки, ответы, статистику, проблемные темы, reinforcement.
- Аудит админ-действий не содержит содержимого пользовательских ответов.
- Java runner выполняет код с лимитами CPU/RAM/timeout и без сети.

## CI/CD

GitHub Actions workflow: `.github/workflows/ci.yml`
- lint/typecheck/test/build для backend и frontend;
- опциональный deploy job (шаблон) после настройки secrets.

Для настройки GitHub:
```bash
git init
git add .
git commit -m "feat: initial java interview prep MVP scaffold"
git branch -M main
git remote add origin <YOUR_GITHUB_REPO_URL>
git push -u origin main
```
