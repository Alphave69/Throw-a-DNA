# Автоматизация импорта ассетов и тестов в Roblox Studio — исследование

Статус: исследование. Ничего из этого пока не подключено к Agent Bridge, и ни один вариант не проверялся на практике.

Проверено по источникам на декабрь 2026.

## 1. Запуск Luau без открытого Studio — Open Cloud Luau Execution (бета)

- `POST …/universes/{u}/places/{p}/luau-execution-session-tasks` выполняет скрипт в опубликованной версии места на серверах Roblox.
- Ограничения:
  - до 5 минут на задачу;
  - до 10 задач одновременно на место;
  - 5 созданий задач в минуту.
- Результат и логи забираются опросом задачи.
- Нужен API-ключ со scope `universe.place.luau-execution-session:write` и **опубликованное** место. Публиковать игру без разрешения владельца нельзя, поэтому это следующий шаг только после решения владельца. Можно использовать отдельное приватное тестовое место.
- Подходит для: серверных юнит-тестов в настоящем движке, проверки, что модули и ассеты грузятся.
- Не подходит для: визуальной проверки и клиента.
- Источники:
  - [Luau Execution](https://create.roblox.com/docs/cloud/reference/features/luau-execution.md)
  - [DevForum, анонс беты](https://devforum.roblox.com/t/beta-open-cloud-engine-api-for-executing-luau/3172185)

## 2. Управление открытым Studio — MCP

- Официальный `Roblox/studio-rust-mcp-server` (плагин Studio + MCP-сервер: выполнение кода в Studio, вставка моделей) **архивирован 3 апреля 2026** с пометкой «Product discontinued».
- По сообщениям, похожий MCP теперь встроен в Studio. Это не проверялось.
- Есть сторонние MCP для Studio (например, studioforge). Сторонний компонент ставится только с разрешения владельца.
- Подходит для: запуска Play-теста на ПК владельца и сбора Output.
- Минус: нужен открытый Studio и плагин.
- Источники:
  - [studio-rust-mcp-server](https://github.com/Roblox/studio-rust-mcp-server)
  - [DevForum](https://devforum.roblox.com/t/introducing-the-open-source-studio-mcp-server/3649365)
  - [studioforge](https://github.com/jadonbp/studioforge)

## 3. Загрузка моделей из Blender — Open Cloud Assets API

- `POST https://apis.roblox.com/assets/v1/assets` (multipart) с `assetType: "Model"`:
  - принимает `.fbx`, `.gltf`, `.glb`, `.rbxm`, `.rbxmx`;
  - возвращает операцию; по её завершении появляется Asset ID модели с MeshPart;
  - лимит — 60 запросов в 60 с.
- Нужен API-ключ владельца (scope `asset:read/write`). Хранить его только локально, например в переменной окружения или Windows Credential Manager. Никогда — в репозитории или Issue.
- Asset ID появляется только после реальной загрузки, выдумывать его нельзя.
- После загрузки модель всё равно нужно вставить в место и сохранить `.rbxm` в `assets/roblox` (`docs/IMPORT_ASSETS.md`). Это делается вручную или через вариант 2.
- Источники:
  - [Usage guide](https://create.roblox.com/docs/cloud/guides/usage-assets)
  - [Assets API v1](https://create.roblox.com/docs/reference/cloud/assets/v1)

## Рекомендация

1. Сейчас: Blender → FBX автоматически (`blender/run.ps1`), импорт в Studio и проверка Play — вручную. Agent Bridge честно пишет «Studio: не запускался».
2. Следующий шаг (с разрешения владельца):
   - создать приватное тестовое место и API-ключ с минимальными scope;
   - добавить в мост необязательную проверку через Luau Execution: прогон `tests/` в движке.
3. Потом: загрузка FBX через Assets API. Нужен ключ владельца и решение, в какую группу или аккаунт грузить.
