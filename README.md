# Throw DNA for Mutants

Оригинальный Roblox-симулятор: тренируйся → получай силу → повышай уровень → бросай ДНК-капсулу в один из 22 биомов → смотри мутацию → собирай мутантов в лаборатории → получай пассивный доход → покупай капсулы.

Статус: **Phase 1.3.4** (в Blender: лапы и 9 анимаций Sproutling, ремастер Baby Slime — ждут утверждения, в игре пока старые модели; ранее Phase 1.3.3 — Blender-конвейер мутантов: `blender/`, модель Sproutling в `assets/mutants/Sproutling/` ждёт утверждения; Sproutling — второй авторский мутант, Uncommon биома 1: оранжевое существо с листьями, 7 эмоций, Idle/Walk/Happy/Sleep/Hatch, стенд предпросмотра с переключением моделей и сравнением; ранее — Phase 1.3.2 #3: мягкое матовое освещение без кислотности, сдержанное свечение слайма, Titanic ×12 почти во весь загон; Baby Slime: тело-капля одной сеткой с рожками, глаза вровень с телом, ДНК в центре с внутренним свечением; единое освещение игры — Future, мягкие заметные тени, без кислотности и дымки; ранее — Phase 1.3.1, Baby Slime с эмоциями, Idle и Jump и стендом предпросмотра; ещё раньше — Phase 1.2.3, материалы и освещение: насыщенная пиксельная трава, контрастная земля с камешками, солнце с мягкими тенями; до этого — финальная доработка карты: плато 280×104, загоны в центре, мягкий стиль, полоса броска во всю ширину обрыва, режим броска с блокировкой управления и камерой, лидерборды на стене, без вывесок в долине, устранение Z-fighting; ждёт ручной проверки в Studio). Подробности — `TASKS.md`.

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

Ожидается: `23 passed, 0 failed`.

**5. Собрать место и открыть его в Studio.** Открывать именно собранный файл, а не шаблон Baseplate: в шаблоне свои Baseplate и SpawnLocation, они будут мешать миру игры.

```bash
rojo build default.project.json -o ThrowDNA.rbxl
```

Открыть `ThrowDNA.rbxl` в Studio (File → Open from File).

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

## Документация

- `GAME_DESIGN.md` — геймдизайн и игровой цикл
- `ARCHITECTURE.md` — структура кода, сервисы, remotes, безопасность
- `BALANCE.md` — формулы и рассчитанные значения
- `TASKS.md` — план по фазам и статус
- `CLAUDE.md` / `AGENTS.md` — правила для AI-агентов
