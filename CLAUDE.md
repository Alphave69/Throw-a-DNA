# CLAUDE.md — правила для Claude Code в этом репозитории

Проект: Roblox-игра **Find a Mutant** (открытый мир, капсулы, коллекция мутантов, мутации персонажа, боссы). Luau, Rojo, строгая типизация. Перед работой прочитай `docs/ARCHITECTURE.md`, `docs/GAME_DESIGN.md` и `TASKS.md`.

## Команды

- Тесты: `lune run tests/run.luau`
- Сборка: `rojo build default.project.json -o FindAMutant.rbxl`
- Типы: `rojo sourcemap default.project.json -o sourcemap.json`, затем `luau-lsp analyze --definitions=globalTypes.None.d.luau --sourcemap=sourcemap.json --platform=roblox src`

Перед коммитом все три должны проходить.

## Правила кода

- Каждый файл начинается с `--!strict`.
- Сервер — единственный источник правды. Любой аргумент remote — `unknown`, проверять тип и диапазон; rate limit на каждый C→S remote.
- Баланс и контент — только в `src/shared/Config/`. Никаких магических чисел в сервисах.
- Модули в `src/shared` не используют Roblox API, кроме `AssetLibrary` (чтобы Lune-тесты работали). Правила игры — чистые модули в `src/shared` с тестами; сервисы только валидируют вход и применяют их.
- Только инстанс-require: `require(script.Parent.X)`. Require по строке (`require("./X")`) в `src` запрещён — это проверяет тест. В тестах Shared загружается через `tests/shim.luau`.
- Id мутантов, размеров, вариантов, слотов, локаций, предметов не переименовывать: они в сохранениях. Новые поля данных — дефолт в `PlayerSchema.default`, смена смысла — миграция по `Version` (см. `docs/DATA_SCHEMA.md`).
- Remotes — только в `Config/NetworkConfig` (с `MinInterval` для C→S), сервер создаёт их сам.
- Вся графика — из Blender (`docs/BLENDER_PIPELINE.md`), в игру — через импорт в Studio и `.rbxm` в `assets/roblox` (`docs/IMPORT_ASSETS.md`). Не генерировать меши во время игры (EditableMesh). Нет ассета — понятное сообщение, не примитивы. Part — только коллизии, триггеры, техобъекты, тестовые сцены. Не выдумывать Asset/Game Pass/Product ID.
- Баланс не утверждён: значения помечать как Preliminary, не выдавать за финальные. Новых мутантов не добавлять без утверждения.
- Новые сервисы/контроллеры: модуль с `Init()`/`Start()`, добавить в `ORDER` в `Main.server.luau` / `Main.client.luau`.
- Визуальный стиль: крупно, ярко, мультяшно, толстые обводки, крупный текст. Сверять масштаб с R15 (~5.5 studs).

## Процесс

- Не заявлять, что проверено в Studio, если не проверялось. Помечать такое [~] в TASKS.md.
- Обновлять TASKS.md и затронутые документы в том же коммите.
- Не пушить в main, не публиковать игру, не менять доступ к репозиторию без разрешения.
