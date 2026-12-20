# Find a Mutant

Roblox-игра: открытый мир, поиск спрятанных капсул по компасу, коллекция мутантов, мутации персонажа, боссы.

Цикл: исследуй локацию → компас ведёт к спрятанной капсуле → разбей её инструментом или оружием (у капсулы есть HP, время ограничено) → случайный мутант → коллекция → экипировка → визуальная мутация и статы персонажа → монеты → лучшее снаряжение → новые локации → боссы.

Статус: **Phase 0.1** — Blender-модели вместо генерации мешей в игре, предпросмотр мутантов с камерой, отладочная панель экипировки, первая визуальная мутация (рожки Sproutling). Модели нужно один раз импортировать в Studio: `docs/IMPORT_ASSETS.md`. Карты, капсул, боя и магазина ещё нет. Подробности — `TASKS.md`, план — `docs/ROADMAP.md`.

Проект вырос из прототипа *Throw DNA for Mutants*: его история и код остаются в ветке `claude/phase-1-2-world`. Перенесены Baby Slime и Sproutling со всеми Blender-исходниками, Blender-конвейер, система данных с блокировкой сессии, rate limit, редкости, размеры и варианты.

## Инструменты

| Инструмент | Версия | Зачем |
|---|---|---|
| [Rojo](https://rojo.space) | 7.4.4 | синхронизация файлов ↔ Studio, сборка `.rbxl` |
| [Lune](https://lune-org.github.io/docs) | 0.8.9 | запуск тестов конфигов вне Studio |
| [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) | 1.50.0 | строгая проверка типов |
| selene | 0.27.1 | линтер (нужен доступ к Roblox API dump) |

Версии закреплены в `rokit.toml` (`rokit install`).

## Локальный запуск (Windows / macOS)

Все команды выполняются в корне репозитория.

**1. Один раз: установить Rokit** (менеджер версий инструментов).

Windows (PowerShell):

```powershell
Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression
```

macOS / Linux:

```bash
curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
```

Перезапустить терминал.

**2. Получить ветку и установить инструменты** (Rojo, Lune и др. из `rokit.toml`; Rokit спросит подтверждение доверия — ответить «да»):

```bash
git clone https://github.com/Alphave69/Throw-a-DNA.git
```

```bash
cd Throw-a-DNA
```

```bash
git checkout claude/gallant-bell-mzfp0m
```

```bash
rokit install
```

**Если Rokit падает с ошибкой (Windows):** Rokit не обязателен — для игры нужен только Rojo. Скачать его прямо в папку проекта (PowerShell, в корне репозитория):

```powershell
Invoke-WebRequest https://github.com/rojo-rbx/rojo/releases/download/v7.4.4/rojo-7.4.4-windows-x86_64.zip -OutFile rojo.zip
```

```powershell
Expand-Archive rojo.zip -DestinationPath tools -Force
```

Дальше во всех командах вместо `rojo` писать `.\tools\rojo.exe` (папка `tools/` в `.gitignore`).

**3. Один раз: установить плагин Rojo в Studio** (Studio должна быть закрыта; либо поставить плагин «Rojo» из Creator Store):

```bash
rojo plugin install
```

**4. Проверки перед Studio:**

```bash
lune run tests/run.luau
```

Ожидается: `33 passed, 0 failed`.

**5. Собрать место и открыть его в Studio.** Открывать именно собранный файл, а не шаблон Baseplate: в шаблоне свои Baseplate и SpawnLocation, они будут мешать миру игры.

```bash
rojo build default.project.json -o FindAMutant.rbxl
```

Открыть `FindAMutant.rbxl` в Studio (File → Open from File).

**6. Живая синхронизация кода** (по желанию, чтобы правки файлов сразу попадали в Studio):

```bash
rojo serve
```

В Studio: вкладка Plugins → Rojo → Connect (адрес по умолчанию `localhost:34872`). После подключения нажать Play (F5).

**7. Тест нескольких игроков:** Test → Clients and Servers → 2 Players → Start.

**Сохранения:** неопубликованное место не имеет доступа к DataStore — сервер пишет в Output предупреждение `[PlayerData] DataStores unavailable in Studio` и работает в памяти (ничего не сохраняется). Чтобы проверить сохранения: опубликовать место в **приватный** тестовый опыт, затем Game Settings → Security → Enable Studio Access to API Services.

## Тесты и проверки

```bash
lune run tests/run.luau
```

```bash
rojo sourcemap default.project.json -o sourcemap.json
```

```bash
luau-lsp analyze --definitions=globalTypes.None.d.luau --sourcemap=sourcemap.json --platform=roblox src
```

`globalTypes.None.d.luau` берётся из репозитория luau-lsp (папка `scripts/`) той же версии, что и бинарник. Тесты (`tests/`) — это Lune-скрипты: они проверяются запуском, а не Roblox-проверкой типов.

## Техническая сцена (Studio)

Только в Studio, вкладки сверху:
- **Экипировка** — слоты, только допустимые действия, внешний вид, статы, причины отказов текстом; рожки Sproutling видны на персонаже.
- **Предпросмотр мутантов** — импортированная Blender-модель на нейтральной площадке, камера кадрирует её крупно, мышь — вращение, колесо — зум; мутант, размер, разновидность, анимации/эмоции.

Пустое Studio-сохранение получает трёх тестовых мутантов из `DevConfig`. Studio пишет в отдельный DataStore `FindAMutant_PlayerData_Studio`; без доступа к API данные только в памяти — панель пишет об этом прямо.

## Документация

- `docs/GAME_DESIGN.md` — механики и их статус (утверждено / предварительно / открытый вопрос / будущее)
- `docs/ARCHITECTURE.md` — структура кода, сервисы, сеть, безопасность, производительность
- `docs/DATA_SCHEMA.md` — схема сохранения, миграции, блокировка сессии
- `docs/BLENDER_PIPELINE.md` — правила ассетов и конвейер Blender (подробно: `blender/README.md`)
- `docs/ROADMAP.md` — фазы
- `agent_bridge/README.md` — Agent Bridge: задания из GitHub Issues → Claude Code → проверки → PR
- `docs/STUDIO_AUTOMATION.md` — исследование: автоматический импорт ассетов и тесты в Roblox Studio
- `TASKS.md` — задачи и статус
- `CLAUDE.md` / `AGENTS.md` — правила для AI-агентов
