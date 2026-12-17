# Throw DNA for Mutants

Оригинальный Roblox-симулятор: тренируйся → получай силу → повышай уровень → бросай ДНК-капсулу в один из 22 биомов → смотри мутацию → собирай мутантов в лаборатории → получай пассивный доход → покупай капсулы и тренажёры.

Статус: **Phase 1** (каркас, конфиги, черновой мир, базовый игровой цикл). Подробности — `TASKS.md`.

## Инструменты

| Инструмент | Версия | Зачем |
|---|---|---|
| [Rojo](https://rojo.space) | 7.4.4 | синхронизация файлов ↔ Studio, сборка `.rbxl` |
| [Lune](https://lune-org.github.io/docs) | 0.8.9 | запуск тестов конфигов вне Studio |
| [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) | 1.50.0 | строгая проверка типов (старые версии не понимают require-by-string) |
| selene | 0.27.1 | линтер (нужен доступ к Roblox API dump) |

Версии закреплены в `rokit.toml` (`rokit install`).

## Запуск

```bash
rojo serve
```

Затем в Studio: плагин Rojo → Connect → Play. Либо собрать файл места:

```bash
rojo build default.project.json -o ThrowDNA.rbxl
```

## Тесты и проверки

```bash
lune run tests/run.luau
```

```bash
rojo sourcemap default.project.json -o sourcemap.json
```

```bash
luau-lsp analyze --definitions=globalTypes.None.d.luau --sourcemap=sourcemap.json --platform=roblox src tests
```

`globalTypes.None.d.luau` берётся из репозитория luau-lsp (папка `scripts/`) той же версии, что и бинарник.

## Документация

- `GAME_DESIGN.md` — геймдизайн и игровой цикл
- `ARCHITECTURE.md` — структура кода, сервисы, remotes, безопасность
- `BALANCE.md` — формулы и рассчитанные значения
- `TASKS.md` — план по фазам и статус
- `CLAUDE.md` / `AGENTS.md` — правила для AI-агентов
