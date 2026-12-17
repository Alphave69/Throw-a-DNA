# Architecture

## Структура

```
default.project.json         Rojo: дерево DataModel и Remotes
src/shared/   -> ReplicatedStorage.Shared
  Types.luau                 все типы данных
  Formulas.luau              чистая математика (уровни, зоны, удача, взвешенный выбор)
  Roll.luau                  ролл мутанта, доход, доход инвентаря
  Format.luau                1234 -> "1.23K"
  MutantVisuals.luau         сборка модели-заглушки мутанта (только Roblox)
  Config/                    BiomeConfig, ZoneConfig, RarityConfig, SizeConfig, MutationConfig,
                             MutantConfig, CapsuleConfig, TrainingConfig, EconomyConfig,
                             ThrowConfig, WorldConfig
src/server/   -> ServerScriptService.Server
  Main.server.luau           строит мир, Init() всех сервисов, затем Start()
  World/WorldBuilder.luau    процедурный черновой мир из WorldConfig/BiomeConfig/ZoneConfig
  Util/RateLimiter.luau
  Services/                  PlayerData, Plot, Progression, Training, Luck, Mutant,
                             Inventory, Economy, Shop, Throw
src/client/   -> StarterPlayer.StarterPlayerScripts.Client
  Main.client.luau           Init() всех контроллеров, затем Start()
  Controllers/               UI, Effects, Camera, Reveal, Training, Throw
tests/run.luau               тесты конфигов и формул (Lune)
tests/shim.luau              эмуляция `script`/`require(script.Parent.X)` для Lune
```

## Решения (обратимые, задокументированы)

| Решение | Почему | Как откатить |
|---|---|---|
| Везде только инстанс-require (`require(script.Parent.X)`), без require-by-string | работает во всех версиях Roblox Studio; поддержка строковых путей в Studio не проверена | — |
| Lune-тесты грузят Shared через `tests/shim.luau` (дерево папок как фейковые Instance, `script` подставляется в окружение) | тесты не требуют Studio и не меняют исходники | — |
| Мир строится кодом при старте (WorldBuilder), а не `.rbxm` | всё в git, размеры из конфигов | заменить на модели из Studio, оставив имена `Plot1..6`, `ThrowPad`, `TrainPrompt` |
| `Workspace.StreamingEnabled = false` | клиент рисует приземление в дальних зонах; деталей ~1.5k | включить вместе с `RequestStreamAroundAsync` перед полётом |
| Цвета в конфигах — hex-строки | конфиги без Roblox-типов → тестируются в Lune | — |
| Remotes объявлены в `default.project.json` | не создаются в рантайме, нет гонок | — |
| Phase 1: доход дают лучшие 12 мутантов автоматически | физическое размещение — Phase 2 (слоты `Slot1..12` уже есть) | заменить `Roll.incomePerSecond` на сумму размещённых |

## Сервисы (сервер)

| Сервис | Ответственность |
|---|---|
| PlayerDataService | загрузка/сохранение DataStore, session lock, autosave 120 с, BindToClose, reconcile, репликация (атрибуты + leaderstats + `StateChanged`) |
| PlotService | выдача одной из 6 лабораторий, спавн в ней, табличка владельца |
| ProgressionService | сила → уровни, максимальная зона по уровню |
| TrainingService | prompts тренажёров, кулдаун, начисление силы; закрытый тренажёр → покупка |
| LuckService | итоговая удача броска |
| MutantService | серверный RNG и ролл |
| InventoryService | добавление мутанта, лимит 200 |
| EconomyService | пассивный доход раз в секунду, `trySpend` |
| ShopService | покупка капсул (авто-экипировка) и тренажёров |
| ThrowService | сессии броска, серверный тайминг, проверка площадки, выдача результата |

## Контроллеры (клиент)

UIController (HUD, магазин, тосты, карточка мутанта, `StateUpdated`), EffectsController (всплывающий текст, частицы, полёт капсулы), CameraController (следование/фокус/сброс), RevealController (рост → силуэт → раскрытие), TrainingController (обратная связь, текст prompts), ThrowController (слайдер и весь клиентский поток броска).

## Remotes

| Remote | Тип | Направление | Аргументы | Проверки сервера |
|---|---|---|---|---|
| ThrowStart | RemoteFunction | C→S | — | rate limit 0.5 с, данные загружены, нет активного броска, кулдаун 2 с, игрок на площадке, инвентарь не полон |
| ThrowRelease | RemoteFunction | C→S | throwId: string | тип, совпадение с активной сессией, сессия удаляется до любой работы (нет повторного броска), окно 10 с |
| BuyItem | RemoteFunction | C→S | kind, id: string | типы, rate limit 0.25 с, существование в конфиге, владение, деньги |
| StateChanged | RemoteEvent | S→C | снапшот | — |
| TrainFeedback | RemoteEvent | S→C | gained, levels | — |
| Notify | RemoteEvent | S→C | text | — |

Тренировки идут через `ProximityPrompt.Triggered` на сервере (Roblox сам проверяет дистанцию), без своего remote.

## Безопасность

- Сервер — единственный источник правды о силе, уровне, деньгах, инвентаре и наградах.
- Клиент **не сообщает** точность броска: сервер считает положение ползунка по `os.clock()` от старта сессии минус `GetNetworkPing()`.
- Результат ролла решается на сервере; клиент только визуализирует.
- Каждый бросок имеет GUID-сессию, которая потребляется один раз.
- Сохранение не перезаписывает данные, если блокировку забрал другой сервер. Неудачная загрузка → kick (не играем на пустых данных, чтобы не затереть сохранение). В Studio без доступа к API — режим в памяти без сохранения.

## Данные игрока (`Types.PlayerData`, Version 1)

Strength, Level, Money, EquippedCapsule, OwnedCapsules, OwnedEquipment, Inventory[{Uid, MutantId, Size, Mutation}], NextMutantUid, TotalThrows. Характеристики мутантов не хранятся — берутся из конфигов по id (неизвестный id даёт доход 0, а не ошибку). Миграции схемы — в `reconcile` по полю Version.
