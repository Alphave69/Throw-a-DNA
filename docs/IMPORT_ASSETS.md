# Импорт Blender-ассетов в Roblox Studio

Модели загружаются в Roblox только через Studio под твоим аккаунтом (3D Importer). Asset ID в коде нет и не будет: после импорта модель сохраняется в файл `.rbxm`, внутри него уже лежат настоящие ID, которые выдал Roblox. Rojo кладёт папку `assets/roblox` в `ReplicatedStorage.Assets`, игра находит модели по имени. **Код после импорта менять не нужно — только пересобрать место.**

| Что | FBX (из Blender) | Имя модели в Studio | Сохранить в файл |
|---|---|---|---|
| Sproutling | `assets/mutants/Sproutling/Sproutling.fbx` | `Sproutling` | `assets/roblox/Mutants/Sproutling.rbxm` |
| Анимации Sproutling (9) | `assets/mutants/Sproutling/animations/Sproutling_<Имя>.fbx` | внутри `Sproutling/Animations` | (в том же `Sproutling.rbxm`) |
| Рожки Sproutling | `assets/equipment/OrangeHorns/OrangeHorns.fbx` | `OrangeHorns` | `assets/roblox/Mutations/OrangeHorns.rbxm` |
| Baby Slime | `assets/mutants/BabySlime/BabySlime.fbx` | `BabySlime` | `assets/roblox/Mutants/BabySlime.rbxm` |

Минимум для проверки: Sproutling + анимации + рожки. Baby Slime — по желанию.

Пути ниже даны от папки проекта, например `C:\Projects\Throw a DNA\Throw-a-DNA-claude-find-a-mutant`.

## 1. Открыть место

1. Собери и открой место: `..\tools\rojo.exe build default.project.json -o FindAMutant.rbxl`, затем `start FindAMutant.rbxl`.
2. В Studio открой окна **View → Explorer**, **View → Properties**, **View → Output**.

## 2. Импорт Sproutling (модель с костями)

1. Вкладка **Avatar → Import 3D** (или **File → Import 3D**). Выбери `assets\mutants\Sproutling\Sproutling.fbx`.
2. В окне 3D Importer:
   - слева должна быть одна модель `Sproutling` с мешем и костями (Bones);
   - текстура видна в превью (оранжевое тело, кремовая мордочка);
   - если есть раздел **Rig General**: Rig Type — **Custom** (не R15);
   - **File Dimensions → Scale Unit: Stud** (модель высотой ~2.9 studs; если в превью она огромная или крошечная — дело в этой настройке);
   - ошибок в списке нет (жёлтые предупреждения допустимы).
3. Нажми **Import**. Модель появится в `Workspace`, Studio загрузит меш и текстуру в твой аккаунт.
4. В Explorer проверь:
   - модель называется ровно **Sproutling** (переименуй при необходимости);
   - внутри есть **AnimationController** с **Animator** внутри. Если их нет: правый клик по модели → Insert Object → `AnimationController`, затем правый клик по нему → Insert Object → `Animator`.

## 3. Анимации Sproutling (9 штук)

1. Вкладка **Avatar → Animation Editor**, кликни по модели Sproutling в окне игры.
2. Для каждого файла `Idle`, `Walk`, `Happy`, `Curious`, `Surprised`, `Angry`, `Sad`, `Sleep`, `Hatch`:
   1. В Animation Editor нажми **⋯ → Import → From FBX Animation**.
   2. Выбери `assets\mutants\Sproutling\animations\Sproutling_<Имя>.fbx`.
   3. Нажми **⋯ → Save As** и введи имя **ровно как в списке** (`Idle`, `Walk`, …).
   4. Для новой анимации снова нажми **⋯ → Create New** (или сразу Import следующей).
3. Закрой Animation Editor. Сохранённые анимации — это объекты `KeyframeSequence`. Обычно они лежат в `ServerStorage → RBX_ANIMSAVES → Sproutling`; иногда — в папке `AnimSaves` внутри модели.
4. Внутри модели Sproutling создай папку: правый клик → Insert Object → `Folder`, назови **Animations**.
5. Перенеси в неё все 9 `KeyframeSequence`: выдели, Ctrl+X, выдели папку `Animations`, Ctrl+V.

Игра ищет анимации в любом месте модели по имени (префикс `Sproutling_` тоже понимает).

Такие несопубликованные анимации играют **только в Studio**. Для живых серверов анимации потом публикуются (Animation Editor → Publish to Roblox), а в `Animations` кладутся объекты `Animation` с выданным ID. Это отдельный шаг на будущее.

## 4. Сохранить Sproutling в файл

1. Правый клик по модели **Sproutling** в Explorer → **Save to File…**
2. Путь: `assets\roblox\Mutants\Sproutling.rbxm` (папка уже есть в проекте). Тип файла — `.rbxm`.

## 5. Рожки (OrangeHorns)

1. **Avatar → Import 3D**, файл `assets\equipment\OrangeHorns\OrangeHorns.fbx`.
2. В превью — две оранжевые рожки с листиками. Rig — нет (это статичные меши). Scale Unit — **Stud**. Нажми **Import**.
3. Проверь в Explorer: модель называется **OrangeHorns**, внутри две детали **Horn_L** и **Horn_R** (MeshPart). Если имена другие — переименуй: Horn_L — та, что слева у персонажа.
4. Правый клик по модели → **Save to File…** → `assets\roblox\Mutations\OrangeHorns.rbxm`.

## 6. Baby Slime (по желанию)

1. **Avatar → Import 3D**, файл `assets\mutants\BabySlime\BabySlime.fbx`.
2. Scale Unit — **Stud** (высота ~2.3 studs). Если импортёр предлагает объединить меши (merge) — **не объединяй**: нужны 15 отдельных деталей.
3. **Import**. Проверь, что модель называется **BabySlime**, а внутри детали `Body`, `Eye_L`, `Eye_R`, `Iris_L`, `Iris_R`, `Shine_L`, `Shine_R`, `Brow_L`, `Brow_R`, `HappyArc_L`, `HappyArc_R`, `Dna`, `DnaRungs`, `CoreGlow`, `Bubbles`. Цвета задаёт игра по этим именам.
4. **Save to File…** → `assets\roblox\Mutants\BabySlime.rbxm`.

## 7. Пересобрать и проверить

1. Закрой Studio (место можно не сохранять: модели уже в `.rbxm`).
2. Пересобери: `..\tools\rojo.exe build default.project.json -o FindAMutant.rbxl`, затем `start FindAMutant.rbxl`.
3. Нажми **Play** и проверь:
   - вкладка **Предпросмотр мутантов**: Sproutling крупно и мордочкой к камере (если спиной — пришли скриншот, поправлю экспорт), вращение мышью, колесо — зум, кнопки размеров, разновидностей и анимаций;
   - вкладка **Экипировка**: «Надеть Sproutling …» в слот «Голова» — на голове персонажа появляются рожки; «Снять» — рожки исчезают. Titanic-экземпляр даёт рожки крупнее, Rainbow — переливающиеся.

## Чтобы импорт не потерялся

Каждое новое скачивание zip заменяет папку проекта, а `.rbxm` живут только в ней. Есть два варианта:

- **Рекомендую:** загрузи четыре `.rbxm` в репозиторий через сайт GitHub. Открой ветку `claude/find-a-mutant` → папка `assets/roblox/Mutants` (и `Mutations`) → **Add file → Upload files**. Тогда они будут в каждом следующем zip.
- **Или** держи копию в `C:\Projects\Throw a DNA\imports\` и после распаковки копируй её: `Copy-Item "..\imports\*" ".\assets\roblox\" -Recurse -Force`.

## Если что-то не так

- **В предпросмотре красный текст «не импортирован»**: файл не лежит по пути из таблицы, или модель названа иначе.
- **«Анимации не найдены в модели»**: нет `KeyframeSequence`/`Animation` внутри модели (см. шаг 3.5).
- **«Ошибка анимации …»**: Studio не дал зарегистрировать локальную анимацию. Пришли текст ошибки; запасной путь — опубликовать анимации.
- **Рожки повёрнуты или смещены**: пришли скриншот. Положение берётся из `assets/equipment/OrangeHorns/mounts.json` (Blender), подгонка — в `AssetConfig`.
- **Сообщение «деталь … не описана в AssetConfig»**: детали рожек названы не `Horn_L`/`Horn_R`.
