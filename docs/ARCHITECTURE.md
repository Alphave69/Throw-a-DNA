# Архитектура

Luau (`--!strict`), Rojo 7.4.4, Lune 0.8.9 (тесты), luau-lsp 1.50.0 (типы), Blender 4.5/5.x (ассеты).

## Структура

```
src/
  shared/                 ReplicatedStorage.Shared — чистый код без Roblox API (кроме Creatures/MutantVisuals)
    Types.luau            все типы: определения (контент) и экземпляры (сохранение)
    Config/               контент и баланс: Rarity, Size, Variant, Mutant, Ability, Stat, Equipment,
                          Zone, Network (список remotes + rate limits), Dev (тестовая сцена),
                          Creature (параметры кодовых моделей), BuildInfo
    Stats.luau            единственный расчёт статов
    Loadout.luau          правила коллекции, экипировки, внешнего вида
    PlayerSchema.luau     схема сохранения, миграции, очистка ссылок
    Validate.luau         проверка входа с клиента
    Format.luau           форматирование чисел
    Creatures/            промежуточные кодовые модели Baby Slime и Sproutling (геометрия, анимация)
  server/                 ServerScriptService.Server
    Main.server.luau      ORDER → Init() всех → Start() всех
    Services/             PlayerData, Inventory, Stats, State, Equipment, TestScene
    Util/                 Network (создание remotes, обёртка с rate limit), RateLimiter
  client/                 StarterPlayerScripts.Client
    Main.client.luau      ORDER → Init() → Start()
    Controllers/          State, TestPanel (Studio), CreaturePreview (Studio)
    Creatures/            SlimeRig, SproutRig — анимация кодовых моделей
assets/mutants/           Blender-модели, текстуры, FBX, анимации, рендеры
blender/                  lib/ (mutantkit, превью), mutants/<вид>/build.py, run.ps1
tests/                    run.luau (Lune), shim.luau, slime_obj.luau
docs/                     документация
```

### Отличия от предложенной структуры (и почему)

- Папки `src/shared|server|client` в нижнем регистре: так было, Rojo мапит их на `Shared/Server/Client` в игре; переименование ничего не даёт.
- Нет `Shared/Constants`, `Shared/Utilities`, `Shared/Network`, `Client/UI|Effects|Animation`, `Server/Systems|Data` как папок: пустые модули не создаются. Константы — в `Config`, утилиты лежат в `shared/` (их 4), сеть — `Config/NetworkConfig` + `server/Util/Network` + `client/Controllers/StateController`. Папки появятся вместе с первым модулем.
- `assets/mutants` и `blender/mutants` в нижнем регистре — исторические пути Blender-конвейера (скрипты и README на них ссылаются). Новые категории добавляются рядом: `assets/environment`, `assets/equipment`, `blender/environment` и т. д.
- Appearance обслуживает `EquipmentService` (один remote над теми же слотами); правила — отдельные функции в `Loadout`. Отдельный `AppearanceService` появится, если у внешнего вида будет своё состояние.

## Сервисы

Сервис — модуль с `Init()` (подписки, remotes; без yield) и `Start()` (циклы, игроки). Порядок — `ORDER` в `Main.server.luau`; сервис может требовать только сервисы выше по списку → циклов нет.

| Сервис | Статус | Отвечает за |
|---|---|---|
| TestSceneService | есть | техническая платформа и спавн (Part, только техническое) |
| PlayerDataService | есть | загрузка/сохранение, блокировка сессии, `changed()`/`onChanged()` |
| InventoryService | есть | `grant()` — единственный вход мутанта в сохранение; Studio-набор |
| StatsService | есть | применение статов (WalkSpeed), `get()` |
| StateService | есть | снимок данных+статов клиенту (`GetState`, `StateChanged`) |
| EquipmentService | есть | remotes `Equip`, `SetAppearance` |
| MutantService | план | выбор вида/размера/варианта (ролл) на сервере |
| CapsuleService | план | спавн, HP, резерв, таймер, награда |
| CompassService | план | цель компаса с учётом радиуса/точности/частоты |
| ToolService | план | инструменты/оружие, урон по капсуле от сервера |
| CurrencyService | план | монеты (единственный, кто меняет `Coins`) |
| ShopService | план | покупки за монеты |
| ZoneService | план | текущая локация, доступ, стриминг модулей |
| ProgressionService | план | открытие локаций/функций |
| AbilityService / CombatService | план | способности, урон, эффекты, перезарядки |
| BossService | план | арены, фазы |
| TutorialService | план | шаги обучения (катсцены — на клиенте) |
| EventService | план | глобальные события |

Связи: все пишут данные только через свой сервис и вызывают `PlayerDataService.changed(player)`; слушатели (`StatsService`, `StateService`) обновляют остальное. Пересчёт статов — всегда из `Loadout.modifiers` + будущих источников, а не правкой поля.

## Сеть

- Все remotes перечислены в `Config/NetworkConfig` (имя, тип, `MinInterval`). Сервер создаёт их при старте в `ReplicatedStorage.Remotes`; в `default.project.json` их нет.
- `Network.onInvoke(name, isReady, handler)`: rate limit на игрока, проверка загрузки данных; аргументы приходят как `unknown`, хендлер проверяет тип и диапазон (`Validate`).
- Сейчас: `GetState`, `Equip(slotId, uid?)`, `SetAppearance(slotId, uid?)` (C→S, RemoteFunction → `ok, reason`); `StateChanged`, `Notify` (S→C).

## Безопасность

Сервер решает всё: мутант, редкость, размер, вариант, награды, монеты, урон, перезарядки, владение, доступ к локациям, результат капсулы и боя. Клиент шлёт только намерения (слот, uid). Обязательно для каждого remote: проверка типов и диапазонов, rate limit, состояние (данные загружены), права (владение экземпляром), для мировых действий — дистанция до объекта.

Капсулы (план): резерв `capsuleId → player, deadline` на сервере; урон копится только от резервиста по серверному таймеру; награда выдаётся один раз атомарно (снять капсулу → `InventoryService.grant`) до любого yield; при провале/выходе резерв снимается.

## Производительность

- `Workspace.StreamingEnabled = true`; локации — модули, грузятся по мере приближения.
- Переиспользование мешей и материалов, мало материалов на ассет (бюджеты — `docs/BLENDER_PIPELINE.md`).
- Косметика (VFX, анимации мутантов) — только на клиенте; лимит активных анимаций (`CreatureConfig.Anim.CullDistance` для кодовых моделей).
- Без лишних циклов; сложные оптимизации — по профилю, не заранее.

## Тесты

`lune run tests/run.luau` — конфиги, статы, миграции, экипировка/внешний вид, валидация, геометрия Baby Slime/Sproutling, правила репозитория (нет `require("...")` в src). Shared грузится через `tests/shim.luau`.
