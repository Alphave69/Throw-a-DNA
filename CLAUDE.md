# CLAUDE.md — правила для Claude Code в этом репозитории

Проект: Roblox-игра Throw DNA for Mutants. Luau, Rojo, строгая типизация. Прочитай `ARCHITECTURE.md` и `TASKS.md` перед работой.

## Команды

- Тесты: `lune run tests/run.luau`
- Сборка: `rojo build default.project.json -o ThrowDNA.rbxl`
- Типы: `rojo sourcemap default.project.json -o sourcemap.json`, затем `luau-lsp analyze --definitions=globalTypes.None.d.luau --sourcemap=sourcemap.json --platform=roblox src`

Перед коммитом все три должны проходить.

## Правила кода

- Каждый файл начинается с `--!strict`.
- Сервер — единственный источник правды. Любой аргумент remote — `unknown`, проверять тип и диапазон; rate limit на каждый C→S remote.
- Баланс и контент — только в `src/shared/Config/`. Никаких магических чисел в сервисах.
- Модули в `src/shared` не используют Roblox API, кроме `MutantVisuals` (чтобы Lune-тесты работали).
- Только инстанс-require: `require(script.Parent.X)`. Require по строке (`require("./X")`) в `src` запрещён — это проверяет тест. В тестах Shared загружается через `tests/shim.luau`.
- Id мутантов, капсул, тренажёров не переименовывать: они в сохранениях. Новые поля данных — дефолт в `PlayerDataService.defaultData`, миграция по `Version`.
- Новые сервисы/контроллеры: модуль с `Init()`/`Start()`, добавить в `ORDER` в `Main.server.luau` / `Main.client.luau`.
- Визуальный стиль: крупно, ярко, мультяшно, толстые обводки, крупный текст. Сверять масштаб с R15 (~5.5 studs).

## Процесс

- Не заявлять, что проверено в Studio, если не проверялось. Помечать такое [~] в TASKS.md.
- Обновлять TASKS.md и затронутые документы в том же коммите.
- Не пушить в main, не публиковать игру, не менять доступ к репозиторию без разрешения.
