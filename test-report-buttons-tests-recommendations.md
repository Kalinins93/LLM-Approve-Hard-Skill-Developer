# Отчёт: кнопки, тесты, рекомендации

Дата проверки: 2026-12-03  
Среда: backend `http://localhost:4000/api`, пользователь `user@example.com` (USER), уровень `JUNIOR`.

## 1) Кнопки / UI-флоу (проверка через API, который вызывают кнопки)

| Флоу / кнопка | Endpoint | Результат | Детали |
|---|---|---:|---|
| Вход | `POST /api/auth/login` | PASS | 200, токен получен, роль `USER` |
| Статистика/дашборд | `GET /api/stats` | PASS | 200, `averageScore=66`, `trackedTopics=2`, `reinforcementPending=23`, `problemCount=12` |
| Начать собеседование | `POST /api/interviews/start` | PASS | 201, создана сессия, `questions=2`, `codingTasks=1` |
| Отправить ответ | `POST /api/interviews/{id}/answer` | PASS | 201, `score=3`, есть `strengths` и `gaps` |
| Проверить код (LLM/тесты) — короткий код | `POST /api/interviews/{id}/code` | PASS* | 201, `score=1` для `class X{}` |
| Проверить код (LLM/тесты) — длинный код | `POST /api/interviews/{id}/code` | PASS* | 201, `score=3`, feedback: strengths/gaps присутствуют |
| Завершить собес и получить отчёт | `POST /api/interviews/{id}/complete` | PASS | 200, `overallScore=47` |
| Получить отчёт | `GET /api/interviews/{id}/report` | PASS | 200, `overallScore=47`, `problemAreas=1`, `evaluation` присутствует |
| Отметить рекомендацию выполненной | `POST /api/reinforcement/{id}/complete` | PASS | 200, статус стал `COMPLETED`, в списке подтверждён |

\* PASS по доступности/ответу API; см. раздел «Тесты» про реальную проверку кода.

### UI-кнопки (браузер)

- Попытка автоматизированной проверки Flutter web UI через Playwright: **не выполнена** (`net::ERR_EMPTY_RESPONSE` при навигации на локальный static server; Flutter web canvas также ограничивает DOM-снапшоты). 
- Фактические backend-флоу, которые вызывают кнопки, проверены успешно через API.

## 2) Тесты (coding checks)

| Проверка | Вход | Результат | Наблюдение |
|---|---|---:|---|
| Отправка короткого кода | `class X{}` | PASS (API), score=1 | Код принят, оценка низкая |
| Отправка длинного кода | Решение `firstNonRepeating` | PASS (API), score=3 | Код принят, оценка выше, feedback статический |

**Вывод по тестам:** endpoint проверки кода работает, но в текущей реализации (по исходнику контроллера и наблюдаемому поведению) это MVP-заглушка: оценка зависит от длины кода (`>50` символов), feedback статический, результат помечается как `{"mode":"llm-test-check"}`. Реального sandbox-выполнения Java-тестов не подтверждено.

## 3) Рекомендации (reinforcement)

| Проверка | Endpoint | Результат | Детали |
|---|---|---:|---|
| Список рекомендаций | `GET /api/reinforcement` | PASS | 200, `count=24`, типы `EXPLANATION, TEST`, статусы `PENDING, COMPLETED` |
| Детали рекомендации | `GET /api/reinforcement/{id}` | **FAIL** | 403 на запущенном backend (пустое тело) |
| Завершение рекомендации | `POST /api/reinforcement/{id}/complete` | PASS | 200, `{"status":"COMPLETED","id":"..."}` |
| Проверка статуса после complete | `GET /api/reinforcement` | PASS | Элемент перешёл в `COMPLETED`; `reinforcementPending` в stats уменьшился |

**Находка:** в исходниках `ReinforcementController` есть detail-эндпоинт для владельца, но на запущенном backend он возвращает 403. Возможна рассинхронизация исходников и запущенного JAR/версии.

## 4) Итог

- **Кнопки/основные флоу**: PASS (через API).
- **Тесты кодинга**: endpoint PASS, но проверка кода фактически stub/MVP, не полноценный test runner.
- **Рекомендации**: список/complete PASS, detail **FAIL (403)**.

## 5) Рекомендации по доработке

1. **Reinforcement detail 403** — сверить запущенный backend с исходниками; проверить RBAC/owner-check и маршруты в развернутом JAR.
2. **Реальные тесты кода** — заменить stub на sandbox runner (Docker, лимиты CPU/RAM/timeout/no-network) или хотя бы реальный запуск JUnit/тест-кейсов.
3. **UI e2e для Flutter web** — использовать интеграционные тесты Flutter (`integration_test`) или Playwright с семантическими метками/HTML renderer; canvas-режим плохо подходит для DOM-автоматизации.
4. **Кодировка логов** — принудительно UTF-8 в Python-скрипте и консоли Windows.