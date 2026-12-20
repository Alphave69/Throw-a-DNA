# Agent Bridge — ChatGPT ↔ Claude Code для Find a Mutant

Локальный сервис на Python (только стандартная библиотека). Он берёт задания из GitHub Issues, отдаёт их Claude Code, проверяет результат и открывает Pull Request.

- Репозиторий: `VibeCodeMode/Roblox-core`.
- Базовая ветка: `claude/find-a-mutant`.

Обе зашиты в `bridge.py`, конфигом их не поменять. Мост пушит только ветки `agent/issue-N` и никогда не трогает `main`.

## Как это работает

1. ChatGPT (техлид) или вы создаёте Issue с меткой `agent-task`. Задания принимаются только от авторов из `allowed_authors`.
2. Мост ставит метку `agent-working` и обновляет свой клон (`workdir`). Затем создаёт ветку `agent/issue-N` от `claude/find-a-mutant` и запускает `claude -p` без интерактива.
3. У Claude ограниченный набор инструментов:
   - чтение и правка файлов;
   - `lune`, `rojo`, `luau-lsp`;
   - `blender/run.ps1`;
   - `git status/diff/log`.

   Запрещены `git push/commit`, `gh`, `curl` и WebFetch.
4. Мост сам запускает проверки: тесты, типы и сборку Rojo.
5. Затем мост делает коммит и пушит ветку. Если в изменениях похоже на токен или ключ, коммит отменяется.
6. Мост открывает PR в `claude/find-a-mutant` и пишет отчёт в Issue и PR: стоимость, проверки, ответ Claude, отклонённые разрешения. После этого ставит метку `agent-done` или `agent-failed`.
7. Ревью запускает повторный прогон на той же ветке. Повторный прогон запускают:
   - комментарий в PR, начинающийся с `/agent fix …`;
   - ревью «Request changes».

   В обоих случаях автор должен быть из `allowed_authors`.

### Защита

| Что | Как |
|---|---|
| Двойной запуск задания | Метка `agent-working`/`agent-done`/`agent-failed` и `state.json`. |
| Второй экземпляр моста | `bridge.lock` с PID. |
| Лимит итераций | `max_attempts_per_issue` (по умолчанию 3). Потом мост пишет «нужно решение человека». |
| Лимит расходов | `max_budget_usd_per_run` (передаётся в `claude --max-budget-usd`) и `max_daily_usd` (по `total_cost_usd` из ответа Claude). |
| Секреты | Токены хранят сами `gh` и `claude`. Отчёты проходят через фильтр токенов (`ghp_…`, `github_pat_…`, `sk-ant-…`). |
| Чужие инструкции | Задания и `/agent fix` принимаются только от `allowed_authors`. Если список пуст — только от аккаунта, под которым вошёл `gh`. |
| Механизмы безопасности Claude | `--dangerously-skip-permissions` не используется. Режим `acceptEdits` и явный список `--allowedTools`. Всё остальное в режиме `-p` отклоняется. |

Лимит бюджета Claude проверяет между ходами, поэтому один запуск может немного превысить `max_budget_usd_per_run`.

## Установка (Windows, один раз)

Нужны Python 3.10+, Git, GitHub CLI и Claude Code. Проверить их можно командой `doctor` (см. ниже).

1. Войти в GitHub. Лучше выпустить fine-grained token только на `VibeCodeMode/Roblox-core` с правами Contents, Issues, Pull requests (Read and write) и вставить его по запросу `gh auth login`:

```bash
gh auth login
```

```bash
gh auth setup-git
```

2. Войти в Claude Code (откроется браузер):

```bash
claude
```

3. Создать конфиг. В нём укажите:
   - `workdir` — отдельная папка для клона моста. Не ваша рабочая папка: мост делает в ней `git reset --hard`.
   - Пути к `rojo.exe`, `lune` и `luau-lsp`.

```bash
Copy-Item agent_bridge\config.example.json agent_bridge\config.json
```

```bash
notepad agent_bridge\config.json
```

4. Проверить окружение (Python, git, gh, claude, доступ к репозиторию, ветка, метки, rojo/lune/luau-lsp, Blender, Roblox Studio):

```bash
python agent_bridge\bridge.py doctor
```

5. Создать метки, если `doctor` пишет, что их нет:

```bash
python agent_bridge\bridge.py setup-labels
```

## Запуск и остановка

Запуск в текущем окне PowerShell (опрос каждые 60 с):

```bash
.\agent_bridge\start-bridge.ps1
```

Один цикл и выход (для проверки):

```bash
.\agent_bridge\start-bridge.ps1 -Once
```

Остановить можно любым из способов:
- запустить `stop-bridge.ps1` из другого окна. Он создаёт файл `agent_bridge\STOP`, и мост выходит после текущего шага;
- нажать Ctrl+C;
- открыть Issue с меткой `agent-stop`.

```bash
.\agent_bridge\stop-bridge.ps1
```

Лог пишется в `agent_bridge\logs\bridge.log`, состояние — в `agent_bridge\state.json`.

Повторить упавшее задание: снять метку `agent-failed` с Issue (попытки считаются, максимум `max_attempts_per_issue`).

## Формат задания (для ChatGPT)

Заголовок — коротко, что сделать. Тело — что изменить, критерии готовности, чего не трогать. Метка — `agent-task`. Пример:

> **Добавить в Debug UI строку с номером версии**
> Показать `BuildInfo.Phase` в заголовке отладочного меню. Не менять баланс. Готово, когда тесты и сборка проходят.

Исправление после ревью — комментарий в PR:

```
/agent fix переименуй кнопку в "Reset stats" и добавь тест
```

## Что не автоматизировано

- **Roblox Studio** мост не запускает: в отчётах всегда стоит «Studio: не запускался». Варианты автоматизации описаны в [`docs/STUDIO_AUTOMATION.md`](../docs/STUDIO_AUTOMATION.md).
- **Blender** Claude может запускать через `blender/run.ps1` (фоновый режим, `--factory-startup`, ваши сцены не открываются). Импорт FBX в Studio и `.rbxm` пока делается вручную (`docs/IMPORT_ASSETS.md`).

Тесты моста:

```bash
python -m unittest agent_bridge/test_bridge.py
```
