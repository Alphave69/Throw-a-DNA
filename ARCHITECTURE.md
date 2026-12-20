# Architecture

## Структура

```
default.project.json         Rojo: дерево DataModel и Remotes
src/shared/   -> ReplicatedStorage.Shared
  Types.luau                 все типы данных
  Formulas.luau              чистая математика (уровни, зоны, удача, взвешенный выбор)
  Roll.luau                  ролл мутанта, доход, доход инвентаря
  Format.luau                1234 -> "1.23K"
  MutantVisuals.luau         сборка модели мутанта: авторская (Baby Slime) или заглушка архетипа (только Roblox)
  CreatureMesh.luau          чистая сетка тела-капли (вершины, нормали, треугольники) и поверхность лица
  (вне Rojo) blender/           конвейер моделей: mutantkit.py + mutants/<имя>/build.py -> assets/mutants/<Имя>/ (.blend, .fbx, текстура, рендеры)
                                 Sproutling: один скинованный меш + 14 костей + 9 анимаций; Baby Slime: 15 мешей-ролей SlimeRig без текстур (цвет/прозрачность/Neon — в Roblox).
                                 В игру ещё не подключены: шаблоны .rbxm после утверждения и импорта в Studio.
  LeafMesh.luau              чистая геометрия листьев (изогнутые оболочки, прожилки, трубки)
  SproutShape.luau           чистая раскладка Sproutling: тело, лицо, листья, лапы, сетки по цветам
  SproutAnim.luau            чистая математика анимаций Sproutling: походка, взгляд, веки, смешивание эмоций
  CreatureAnim.luau          чистая математика существ: высота, поверхность лица, squash & stretch, прыжок, моргание, эмоции
  Config/                    BiomeConfig, ZoneConfig, RarityConfig, SizeConfig, MutationConfig,
                             MutantConfig, CapsuleConfig, TrainingConfig, EconomyConfig,
                             ThrowConfig, WorldConfig, CreatureConfig (модели существ, эмоции, анимации)
src/server/   -> ServerScriptService.Server
  Main.server.luau           строит мир, Init() всех сервисов, затем Start()
  World/WorldBuilder.luau    оркестратор: Hub → Plots → Biomes, хранит WorldBuilder.Plots
  World/Parts.luau           низкоуровневые помощники: студ-блоки, коробки по углам, шахматный пол,
                             земляные стены с травяной шапкой, свисающая трава, таблички, prompts
  World/Props.luau           переиспользуемые шаблоны: Tree, Pine, Bush, Rock, Flower, Mushroom, Crystal,
                             Coral, Cactus, Pillar, Lollipop, TestTube, Flask, Generator, Fence, Awning, Npc
  World/HubBuilder.luau      стартовая площадь: пол, стены/уступы, зона броска с аркой, лидерборды, продавец, спавн
  World/PlotBuilder.luau     6 лабораторий: забор, ворота с табличкой, турник, киоск DNA SHOP, панель вместимости, декор
  World/BiomeBuilder.luau    коридор: 66 зон (пол, стены цвета биома, уступы, декор), арки биомов
  Util/RateLimiter.luau
  Services/                  PlayerData, Plot, Progression, Training, Luck, Mutant,
                             Inventory, Economy, Shop, Throw
src/client/   -> StarterPlayer.StarterPlayerScripts.Client
  Main.client.luau           Init() всех контроллеров, затем Start()
  Controllers/               UI, Effects, Camera, Reveal, Training, Throw, CreaturePreview (только Studio, временно)
  Creatures/SlimeRig.luau    клиентская анимация слайма: idle, прыжок, эмоции (один цикл на все риги)
  Creatures/SproutRig.luau   клиентская анимация Sproutling: idle, ходьба, радость, сон, вылупление, 7 эмоций
tests/run.luau               тесты конфигов и формул (Lune)
tests/shim.luau              эмуляция `script`/`require(script.Parent.X)` для Lune
```

## Решения (обратимые, задокументированы)

| Решение | Почему | Как откатить |
|---|---|---|
| Везде только инстанс-require (`require(script.Parent.X)`), без require-by-string | работает во всех версиях Roblox Studio; поддержка строковых путей в Studio не проверена | — |
| Lune-тесты грузят Shared через `tests/shim.luau` (дерево папок как фейковые Instance, `script` подставляется в окружение) | тесты не требуют Studio и не меняют исходники | — |
| Мир строится кодом при старте (World/*), а не `.rbxm`; сторонних моделей и скриптов нет | всё в git, размеры и палитры из `WorldConfig` | заменить на модели из Studio, оставив имена `Plots/Plot1..6`, `OwnerSign` (Avatar/OwnerName/Income), `SpawnPoint`, `PullUpPrompt`, `ShopPrompt`, `SellPrompt` и атрибут `PlotId` |
| Мягкий мультяшный стиль: `SmoothPlastic` везде; студы (`SurfaceType.Studs`) только точечно через `Parts.studs` — прилавки, ящики, площадка турника | владелец: «слишком похоже на жёсткий LEGO» (Phase 1.2.2) | `WorldConfig.UseStuds = true` вернёт студы на все блоки |
| Тело Baby Slime — одна сетка-капля из `CreatureMesh` (≈2550 треугольников, рожки — часть поверхности); источник: `Body.MeshAssetId` → EditableMesh в игре → запасной эллипсоид. Одна заготовка на модель, клоны на каждого слайма. Остальное (глаза, брови, ДНК, пузырьки) — эллипсоиды, 40 деталей, 1 `PointLight` без теней | капля и сросшиеся рожки не собираются из эллипсоидов без швов; сетка генерируется кодом, поэтому форма — параметры в конфиге, а не файл из Blender. EditableMesh в опубликованной игре требует верификации ID и разрешения Mesh/Image API | загрузить `assets/BabySlime.obj` через 3D Importer и вписать id в `Body.MeshAssetId` — тогда EditableMesh не нужен |
| Анимация существ только на клиенте (`SlimeRig`: `BulkMoveTo` + `SpecialMesh.Scale`), без сервера и физики; риги дальше `CullDistance × масштаб` не обновляются (крупный виден дальше) | десятки мутантов на сервере: сервер не тратит ни кадра на анимацию | при нехватке FPS — LOD (без ДНК и пузырьков вдали) |
| Внутри полупрозрачного тела только непрозрачные детали (ДНК, пузырьки, глаза) | две полупрозрачные детали друг в друге дают ошибки сортировки прозрачности | — |
| Трава: мелкие пиксели 3×3 (плоские, без студов), насыщенный зелёный; земля: контрастные полосы (через одну темнее на 20 %) и плоские круглые камешки на внутренних гранях стен плато; в долине только полосы | владелец, Phase 1.2.3: материалы без смены геометрии; камешки в долине дали бы +~10k деталей | `Walls.Pebbles`, `Hub.PixelTile`, `Walls.DirtBandShade` в `WorldConfig` |
| Освещение — один стандарт на всю игру в `default.project.json`: `Technology = Future`, ClockTime 15.2, широта 35, ShadowSoftness 0.5, Brightness 2.3, OutdoorAmbient 0.47, EnvironmentDiffuseScale 1, Specular 0.08, Contrast −0.03, Saturation 0.02, Bloom 0.12 / порог 2.2, лёгкие Atmosphere/SunRays. Мир матовый (`Plastic` по умолчанию в `Parts.part`), зелёные приглушены в палитре `WorldConfig`. Тонкие детали пола и камешки не отбрасывают тени. Свет мутанта: Brightness 0.35, радиус `min(5·k, 8)` — не зависит от размера сверх 8 studs | с Unified Lighting `Technology` устарел и переводится в `LightingStyle` + `PrioritizeLightingQuality` (Future → Realistic + приоритет качества). Эти два свойства недоступны скриптам, а Rojo 7.4.4 не знает `LightingStyle`. Качество теней на устройстве зависит от уровня графики игрока и Editor Quality Level в Studio, не от сцены | поправить значения в `default.project.json`; для более мягкого вида — вручную LightingStyle = Soft в Studio (Rojo перезапишет только Technology) |
| Шахматный пол = базовая деталь + плитки второго цвета на половине клеток | вдвое меньше деталей, чем плитка на каждую клетку | крупнее `CheckerTile` |
| Стены режутся по зонам (150 studs) | лимит размера детали 2048 | — |
| Земля — горизонтальные слои двух близких оттенков (`Walls.DirtBand`), трава на краях — скруглённая кромка-цилиндр (`Parts.lip`) | стилизованная текстура без сторонних картинок и без лишнего шума | `DirtBandShade = 0`, убрать вызовы `Parts.lip` |
| Стены долины — один кусок на биом (450 studs), а не на зону | меньше стыков и деталей; цвет стен и так по биому | — |
| Долина биомов ниже плато (`Corridor.FloorY = -16`), длины зон не менялись; лестницы нет | бросок с выступа; игрок в долину не спускается | `FloorY = 0` |
| Невидимая стена (12 studs, выше прыжка) по всей кромке обрыва | в долину нельзя спуститься пешком | `ThrowZone.EdgeBarrier` |
| Вывесок биомов и зон в долине нет | владелец: инфо будет на прозрачных стенах позже | — |
| Правила против Z-fighting: ни у каких двух видимых граней нет общей плоскости в одном направлении. Приподнятые слои стоят НА полу (`Parts.checker(..., bottom)`), плитки травы утоплены на 0.02 с каждой стороны, стены уходят ниже плиты пола (−6 против −4), кромки на 0.05 короче стыка, рамки табличек тоньше табличек | причина мерцания — совпадающие грани | проверка: дымовой прогон + поиск совпадающих граней (см. TASKS, Phase 1.2.2) |
| `Workspace.StreamingEnabled = false` | клиент рисует приземление в дальних зонах; деталей ~4.3k (замер генерации в Lune, Phase 1.2.3: плато 1340, лаборатории 907, долина 2087) | включить вместе с `RequestStreamAroundAsync` перед полётом |
| Цвета в конфигах — hex-строки | конфиги без Roblox-типов → тестируются в Lune | — |
| Remotes объявлены в `default.project.json` | не создаются в рантайме, нет гонок | — |
| Phase 1: доход дают лучшие 12 мутантов автоматически | ручное размещение без слотов — Phase 2 (GAME_DESIGN, последний раздел) | заменить `Roll.incomePerSecond` на сумму размещённых |
| Тренировка — только турник своей лаборатории; тренажёры и `OwnedEquipment` убраны | решение Phase 1.2 | ключ `OwnedEquipment` в старых сохранениях остаётся и игнорируется |

## Сервисы (сервер)

| Сервис | Ответственность |
|---|---|
| PlayerDataService | загрузка/сохранение DataStore, session lock, autosave 120 с, BindToClose, reconcile, репликация (атрибуты + leaderstats + `StateChanged`) |
| PlotService | выдача одной из 6 лабораторий, спавн в ней, табличка (аватар, имя, доход/с через `setIncome`) |
| ProgressionService | сила → уровни, максимальная зона по уровню |
| TrainingService | `PullUpPrompt` своей лаборатории (чужой игнорируется по `PlotId`), кулдаун, +сила за повторение |
| LuckService | итоговая удача броска |
| MutantService | серверный RNG и ролл |
| InventoryService | добавление мутанта, лимит 200 |
| EconomyService | пассивный доход раз в секунду, обновление таблички лаборатории, `trySpend` |
| ShopService | покупка/экипировка капсул (из киоска лаборатории и HUD — один и тот же remote) |
| ThrowService | сессии броска, серверный тайминг, проверка нахождения на оранжевой полосе, повторный вход после броска, выдача результата |

## Контроллеры (клиент)

UIController (HUD, магазин, тосты, карточка мутанта, `StateUpdated`), EffectsController (всплывающий текст, частицы, полёт капсулы), CameraController (следование/фокус/сброс), RevealController (рост → силуэт → раскрытие; у Baby Slime — радостные глаза и два прыжка, у Sproutling — анимация Hatch), CreaturePreviewController (только Studio, временный стенд предпросмотра: переключение моделей, сравнение, эмоции, действия), TrainingController (обратная связь, локально выключает prompts чужих лабораторий), ThrowController (режим броска при входе на полосу: остановка, поворот к долине, блокировка движения/прыжка/поворота, камера на долину, слайдер, полёт, раскрытие; восстановление после броска, ошибки, смерти или через `ThrowConfig.MaxLockSeconds`), CameraController (`aim` — плавный переход камеры к долине). UIController открывает магазин по `ShopPrompt` и показывает тост по `SellPrompt`.

## Remotes

| Remote | Тип | Направление | Аргументы | Проверки сервера |
|---|---|---|---|---|
| ThrowStart | RemoteFunction | C→S | — | rate limit 0.5 с, данные загружены, нет активного броска, кулдаун 2 с, игрок в зоне броска (`Formulas.inThrowZone` + `ServerPadding`), после прошлого броска игрок выходил из зоны, инвентарь не полон |
| ThrowRelease | RemoteFunction | C→S | throwId: string | тип, совпадение с активной сессией, сессия удаляется до любой работы (нет повторного броска), окно 10 с |
| BuyItem | RemoteFunction | C→S | kind, id: string | типы, rate limit 0.25 с, существование в конфиге, владение, деньги |
| StateChanged | RemoteEvent | S→C | снапшот | — |
| TrainFeedback | RemoteEvent | S→C | gained, levels | — |
| Notify | RemoteEvent | S→C | text | — |

Тренировки идут через `ProximityPrompt.Triggered` на сервере (Roblox сам проверяет дистанцию), без своего remote; сервер сверяет `PlotId` турника с `PlotId` игрока. Флаг «выйди из зоны» ставится при `ThrowRelease` и снимается серверным циклом (0.2 с), когда игрок вне зоны.

## Безопасность

- Сервер — единственный источник правды о силе, уровне, деньгах, инвентаре и наградах.
- Клиент **не сообщает** точность броска: сервер считает положение ползунка по `os.clock()` от старта сессии минус `GetNetworkPing()`.
- Результат ролла решается на сервере; клиент только визуализирует.
- Каждый бросок имеет GUID-сессию, которая потребляется один раз.
- Сохранение не перезаписывает данные, если блокировку забрал другой сервер. Неудачная загрузка → kick (не играем на пустых данных, чтобы не затереть сохранение). В Studio без доступа к API — режим в памяти без сохранения.

## Данные игрока (`Types.PlayerData`, Version 1)

Strength, Level, Money, EquippedCapsule, OwnedCapsules, Inventory[{Uid, MutantId, Size, Mutation}], NextMutantUid, TotalThrows. Характеристики мутантов не хранятся — берутся из конфигов по id (неизвестный id даёт доход 0, а не ошибку). Миграции схемы — в `reconcile` по полю Version. Phase 1.2 формат не меняла (только перестала читать `OwnedEquipment`).
