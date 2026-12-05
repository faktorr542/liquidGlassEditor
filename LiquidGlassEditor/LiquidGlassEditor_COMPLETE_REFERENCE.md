# Liquid Glass Editor — единый справочник проекта

Версия документа: 2026-12-05
Статус: рабочий контракт между вами, кодом и генератором кода (OpenCode).
Источники: переписка по проекту, справочник `xcode26_liquid_glass_reference.md`, текущий код в `/home/user/LiquidGlassLab/`.

---

## 1. Назначение программы

macOS-приложение на SwiftUI для **оперативной верстки интерфейса в стиле Liquid Glass**.
Цикл работы: добавил элемент → настроил цвет/поведение/радиус → проверил на разных фонах и в разных темах → получил готовый SwiftUI-код для вставки в другой проект.

Приоритеты:
1. Только **нативное** стекло Apple (`.glassEffect`, `Glass`, `GlassEffectContainer`, `TabView`/`Button` со стеклянными стилями). Без имитаций, без «стекло из блюра и белой заливки».
2. Базовые SwiftUI-элементы — по остаточному принципу, но их поведение не должно ломаться.
3. Экспортируемый код обязан визуально совпадать с превью 1:1.

Целевые платформы: macOS 26.5+ / iOS 26.5+, Xcode 27. Swift 6.2.

---

## 2. Обязательный набор элементов

| Элемент | Приоритет | Файл | Основа |
|---|---|---|---|
| Кнопка (иконка / текст / иконка+текст) | стеклянный, высший | `Render/Button/GlassButtonView.swift` + `Model/Button/GlassButtonConfig.swift` | `.buttonStyle(.glass)`, `.glassProminent`, либо стекло на `label` |
| Слайдер | стеклянный, высший | `Render/Slider/GlassSliderView.swift` + `Model/Slider/GlassSliderConfig.swift` | нативный `Slider(value:in:)` — стекло и физика заливки от системы; свой ползунок опционально (§6) |
| Группа элементов (слияние) | стеклянный, высший | `Render/Group/GlassGroupView.swift` + `Model/Group/GlassGroupConfig.swift` | `GlassEffectContainer` |
| Триггер (trigger) | стеклянный | в редакторе кнопок | `Button` + `.glass` |
| Toolbar (панель инструментов, как в Xcode и Telegram) | стеклянный, высший | `Render/Toolbar/GlassToolbarView.swift` + `Model/Toolbar/GlassToolbarConfig.swift` | `GlassEffectContainer` + `HStack` иконок, §16 |
| Линза (капсула выбора поверх ряда иконок) | стеклянный, высший | `Render/Lens/GlassLensView.swift` + `Model/Lens/GlassLensConfig.swift` | отдельный слой стекла, не `TabView`, §17 |
| Выпадающий список / меню (Picker, Menu) | стеклянный | `Editor/Shared/GlassPickerEditorSection.swift` | `Picker`/`Menu` + материал |
| Переключатель (Toggle) | стеклянный | `Editor/Shared/GlassToggleEditorSection.swift` | `Toggle` + материал |
| Поле ввода текста | базовый | `Editor/Shared/TextInputEditorSection.swift` | `TextField` |
| Поле ввода пароля | базовый | там же | `SecureField` |
| Текстовый блок | базовый | там же | `Text`, `TextEditor` |
| Календарь / дата | базовый (material) | `Editor/Shared/DateEditorSection.swift` | `DatePicker`, `.regularMaterial` |
| Иконки SF Symbols | обязательный | `Editor/Shared/SFSymbols.swift`, `SymbolPicker.swift` | сетка символов, выбор по клику |
| Индикатор прогресса | базовый | `Render/Progress/GlassProgressView.swift` | `ProgressView` + материал |

Требования к каждому элементу:
- собственный файл(ы) модели и отрисовки;
- собственный редактор параметров;
- собственный emit-файл в `CodeGen/`;
- ни один файл кода не превышает **600 строк** (Markdown-файлы лимитом не ограничены — ограничение относится к `.swift`).

---

## 3. Слияние стеклянных элементов (главная фича)

Слияние даёт именно `GlassEffectContainer` в паре с `.glassEffectID(_:in:)`. Без контейнера стеклянные кнопки рядом друг с другом выглядят как отдельные капли и при наложении не сливаются.

### 3.1. Как правильно

```swift
struct GlassGroupView: View {
    @Namespace private var glassNamespace
    let configs: [GlassButtonConfig]

    var body: some View {
        // spacing задаёт, на каком расстоянии элементы начинают слипаться
        GlassEffectContainer(spacing: configs.first?.style.containerSpacing ?? 12) {
            HStack(spacing: configs.first?.style.groupSpacing ?? 8) {
                ForEach(configs) { config in
                    GlassButtonView(config: config)
                        .glassEffectID(config.id, in: glassNamespace)
                }
            }
        }
    }
}
```

Правила:
1. **Один контейнер на группу.** Все элементы, которые должны слипаться, лежат внутри одного `GlassEffectContainer`.
2. **ID стабильны.** `glassEffectID` должен опираться на постоянный `UUID` элемента (`config.id`), а не на индекс в массиве. При удалении элемента из середины индексы сдвигаются — слияние «прыгает» и анимация рвётся.
3. **`@Namespace` один на группу**, объявлен в самой группе, а не в каждом элементе. Разные namespace = разное пространство слияния.
4. **`spacing` контейнера и `HStack` — разные параметры.** Контейнер определяет дистанцию склейки «капель», стек задаёт реальные отступы между вьюхами. Обычно `containerSpacing ≥ groupSpacing`.
5. **Слияние работает и на форме.** Два прямоугольника с большим радиусом сливаются иначе, чем две капсулы. Радиус группы — общий токен (`cornerRadius`), а не локальное значение каждой кнопки.

### 3.2. Антипаттерны слияния

```swift
// ❌ каждый элемент в своём контейнере — слияния не будет никогда
ForEach(configs) { config in
    GlassEffectContainer {
        GlassButtonView(config: config)
    }
}

// ❌ ID по индексу — при удалении/перестановке элементы «телепортируются»
.glassEffectID(index, in: namespace)

// ❌ .glassEffectID без GlassEffectContainer выше по дереву — ID игнорируется
GlassButtonView(config: config)
    .glassEffectID(config.id, in: namespace)

// ❌ два контейнера, вложенных друг в друга — форма группы разваливается,
//    вложенный контейнер рисует «остров» поверх общего
GlassEffectContainer {
    GlassEffectContainer { buttonA; buttonB }
    buttonC
}
```

Продакшн-проверка: включить превью, поставить spacing так, чтобы кнопки слегка соприкасались, и протащить одну поверх другой — при правильной настройке края «затягиваются» друг в друга, при неправильной видна граница и двойная обводка.

---

## 4. Группы и шаблоны верстки

«Группа» — это сохранённая единица проекта: набор элементов + параметры раскладки, которая экспортируется как самостоятельный `View` и может быть вставлена в любое место.

### 4.1. Модель группы

```swift
enum GlassGroupAlignment: String, CaseIterable, Identifiable {
    case leading, center, trailing, top, bottom
    var id: String { rawValue }
}

struct GlassGroupConfig: Equatable, Identifiable {
    var id = UUID()
    var name = "Группа"
    var elementIDs: [UUID] = []
    var alignment: GlassGroupAlignment = .center
    var containerSpacing: Double = 12   // дистанция склейки (glass)
    var itemSpacing: Double = 8         // реальный отступ вьюх
    var axis: Axis = .horizontal
}
```

### 4.2. Базовые шаблоны

| Шаблон | Состав | Зачем |
|---|---|---|
| Одиночная кнопка | 1 кнопка | быстрый чек стиля/радиуса |
| Пара «слипающихся» | 2 кнопки в `GlassEffectContainer` | проверка merge-эффекта |
| Тулбар | 3–5 кнопок, `alignment: .center` | типовой тулбар окна |
| Вертикальная панель | 3–4 кнопки, `axis: .vertical` | сайдбар инструментов |
| Форма | TextField + SecureField + Picker + кнопка | проверка материала рядом со стеклом |
| Слайдер-панель | слайдер + кнопка сброса | проверка сочетания стекла и заливки |
| Панель настроек | DatePicker + Toggle + группа кнопок | календарь/материал рядом со стеклом |

Каждый шаблон — это пресет в `Store/ProjectStore.swift`: `Template.all` → `apply(to: &store)`. Шаблон не создаёт новый код рендера, он только составляет конфигурации из существующих элементов.

### 4.3. Требование к перестановке

Перетаскивание в превью (Control + drag) меняет только `position` элемента внутри группы; структура модели не мутирует. Экспортируемый код должен повторять раскладку через `offset`/`spacing`, а не через абсолютные координаты, иначе результат не масштабируется на другом экране.

---

## 5. Дизайн-токены

Единый источник значений. Меняется одно место — меняется превью и экспорт.

```swift
struct GlassStyleConfig: Equatable {
    var adaptation: GlassAdaptation = .glass      // .glass | .smartMaterial
    var variant: GlassVariant = .clear            // clear по умолчанию, tint опционален
    var useTint: Bool = false                     // оттенок выключен по умолчанию
    var tint: TintColor = .blue                   // alpha обязателен
    var shape: GlassShapeKind = .capsule
    var cornerRadius: Double = 14                 // общий радиус
    var glassDensity: Double = 0.45               // «прозрачность стекла», см. §7
    var shadow: GlassShadow = GlassShadow()       // тень, см. §12.13
}

struct GlassShadow: Equatable {
    var enabled: Bool = false
    var color: TintColor = TintColor(red: 0, green: 0, blue: 0, alpha: 0.25)
    var radius: Double = 8
    var x: Double = 0
    var y: Double = 4
}
```

Правила:
- **Радиус — один на группу.** `cornerRadius` применяется через `clipShape(RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous))` к фону стекла, к групповому контейнеру и к рамкам. Локальные радиусы у отдельных кнопок запрещены, иначе группа выглядит рвано.
- **Диапазон слайдера радиуса в редакторе: 12…18**, предустановки 12/14/16/18 кнопками рядом.
- **Clear по умолчанию.** Оттенок (`tint`) — опциональный, по умолчанию выключен. Включили — цвет применяется и к превью, и к экспорту.
- **Форма и радиус не конфликтуют:** для `.capsule` радиус игнорируется, для `.rounded` берётся из токена, для `.circle` — половина меньшей стороны.
- **Тень — тоже токен.** `GlassShadow` живёт в конфиге, а не в модификаторе вью: иначе она есть в превью и пропадает в экспорте (§12.13).

---

## 6. Слайдер

### 6.1. Правило №1 — сначала нативный `Slider`

```swift
Slider(value: $value, in: config.range)
    .tint(config.style.useTint ? config.style.tint.color : .accentColor)
```

На macOS 26 системный `Slider` уже отрисован в Liquid Glass: стеклянный трек, стеклянный ползунок, заливка акцентом. Физика заливки тоже системная и правильная — в нуле пусто, дальше заливка доходит до центра ползунка, при максимуме залито всё. Никакой формулы писать не требуется: она внутри.

Главный вывод из переписки: все баги слайдера — «половинка в нуле», «недозалив на максимуме», «ползунок в ползунке», неработающая ширина ползунка, странная прозрачность при нажатии — появлялись у **самописного** слайдера, собранного из `Capsule()` и `DragGesture`. У нативного `Slider` их нет по определению. Правило: если банальный `Slider` работает как надо — самописный не нужен.

Поэтому кастомный слайдер — не базовая реализация, а опциональный элемент «свой стиль ползунка», который включается только когда нативного вида объективно не хватает (например, нужен ползунок шире системного или стекло вместо акцента в треке). В экспорт по умолчанию идёт `Slider(value:in:)`.

Чего нативный `Slider` не даёт: свою форму ползунка, свою высоту трека, «плотность стекла» ползунка отдельно от трека. Всё это — причина существования §6.2–6.7, и всё это цена багов.

### 6.2. Формула для своего ползунка (только если он реально нужен)

```swift
struct GlassSliderView: View {
    let config: GlassSliderConfig
    @Binding var value: Double

    private var span: Double { config.range.upperBound - config.range.lowerBound }

    private var fraction: CGFloat {
        guard span > 0 else { return 0 }
        return CGFloat((value - config.range.lowerBound) / span)
    }

    private var trackWidth: CGFloat { CGFloat(config.trackLength) }
    private var thumbWidth: CGFloat { CGFloat(config.thumbWidth) }
    private var travel: CGFloat { trackWidth - thumbWidth }

    // ── ключевая часть ──────────────────────────────────────────────
    private var fillWidth: CGFloat {
        if fraction <= 0 { return 0 }              // ноль — пусто, без «половинки»
        if fraction >= 1 { return trackWidth }     // максимум — до правого края
        return min(trackWidth, travel * fraction + thumbWidth / 2)
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(.quaternary)
                .frame(width: trackWidth, height: CGFloat(config.trackHeight))

            if config.fillTrack && config.style.useTint {
                Capsule()
                    .fill(config.style.tint.color)
                    .frame(width: fillWidth, height: CGFloat(config.trackHeight))
            }

            thumb
                .frame(width: thumbWidth, height: CGFloat(config.thumbHeight))
                .offset(x: travel * fraction)
        }
        .frame(width: trackWidth, height: max(CGFloat(config.thumbHeight), CGFloat(config.trackHeight)),
               alignment: .leading)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let x = min(max(drag.location.x - thumbWidth / 2, 0), travel)
                    let ratio = travel > 0 ? Double(x / travel) : 0
                    value = config.range.lowerBound + ratio * span
                    isDragging = true
                }
                .onEnded { _ in isDragging = false }
        )
    }
}
```

Почему так:
- `travel * fraction + thumbWidth / 2` даёт заливку ровно до **центра** ползунка на всём протяжении, кроме краёв.
- Отдельные ветви для `fraction <= 0` и `fraction >= 1` убирают два классических бага: «пузырь в нуле» и «недозалив на максимуме».
- Заливка пропорциональна **положению**, а не значению в пикселях, поэтому шаг и диапазон на неё не влияют.

### 6.3. Антипаттерны (все были в проекте)

```swift
// ❌ при нуле остаётся половина ползунка
.frame(width: travel * fraction + thumbWidth / 2)

// ❌ при максимуме недозалив: справа остаётся половина ползунка
.frame(width: travel * fraction + thumbWidth / 2)   // без ветви fraction >= 1

// ❌ «ползунок в ползунке»: заливка идёт по всей ширине, включая область ползунка
.frame(width: trackWidth * fraction)

// ❌ при нуле заливка уходит за левый край (отрицательная ширина → визуальный артефакт)
.frame(width: travel * fraction)                    // без thumbWidth / 2
```

### 6.4. Заливка только при включённом оттенке

Без `tint` трек нейтральный, заливки нет вообще. Это убирает «ползунок в ползунке» и совпадает с системным поведением неактивного слайдера.

```swift
if config.fillTrack && config.style.useTint { … }
```

### 6.5. Ползунок

- Всегда стеклянный: `.glassEffect(.regular.interactive(), in: Capsule())` или общий `GlassStyleModifier`.
- **Не кладётся в тот же `GlassEffectContainer`, что и трек** — иначе он сольётся с треком и перестанет читаться как отдельный элемент. Либо отдельный контейнер, либо без контейнера.
- При перетаскивании — состояние нажатия (см. §7), без анимации ширины (иначе «дрожит»).
- Ширина и высота ползунка редактируются отдельно; форма — капсула, а не круг (круглые ползунки на узком треке смотрятся как точки).

### 6.6. Значение не теряется при пересборке

```swift
// ❌ значение копируется в @State один раз и больше не синхронизируется
init(config: GlassSliderConfig) {
    _value = State(initialValue: config.value)
}
```

Если редактор меняет `config.value` (сброс, пресет, undo), превью останется на старом значении. Правильно — `@Binding var value` наружу, а `config.value` использовать только как начальное значение при создании элемента.

---

## 7. Прозрачность стекла

Терминология, которая прижилась:
- **alpha канал** — объект исчезает целиком, стекло перестаёт преломлять фон. Это `.opacity()` на всей стеклянной вьюхе.
- **прозрачность (плотность)** — стекло остаётся стеклом, но становится «легче»; визуально это состояние 0.45 при нажатии на ползунок, которое вам понравилось.

Публичного API управления плотностью материала у Apple нет. Рабочее решение — отдельный параметр, который ограничивает `.opacity()` снизу, чтобы стекло никогда не превращалось в дырку:

```swift
struct GlassStyleModifier: ViewModifier {
    let style: GlassStyleConfig

    private var density: Double { 0.35 + 0.65 * style.glassDensity }  // 0.35…1.0

    func body(content: Content) -> some View {
        switch style.adaptation {
        case .glass:
            content.background {
                Color.clear
                    .glassEffect(style.glass, in: style.shape.anyShape)
                    .opacity(density)
            }
        case .smartMaterial:
            content.background(.regularMaterial, in: style.shape.anyShape)
        }
    }
}
```

Правила:
- слайдер в редакторе: `0…1`, подпись **«Плотность стекла»**, а не «прозрачность» — чтобы не путать с alpha;
- минимум 0.35: ниже этого стекло визуально «проваливается» и перестаёт читаться как материал;
- состояние нажатия для ползунка слайдера — фиксированные `0.45`, без привязки к токену;
- `.opacity()` на вьюхе с текстом запрещено — текст должен оставаться чёрным/белым независимо от плотности стекла.

```swift
// ❌ текст выцветает вместе со стеклом
content
    .modifier(GlassStyleModifier(style: style))
    .opacity(style.glassDensity)
```

---

## 8. Тема

Требование: переключение работает при **любой** системной теме, включая тёмную.

```swift
struct WindowTransparency: NSViewRepresentable {
    let darkMode: Bool

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            NSApp.appearance = nil
            let systemIsDark = NSApp.effectiveAppearance
                .bestMatch(from: [.darkAqua, .aqua]) == .darkAqua

            if darkMode {
                // тумблер = тема, противоположная системной
                NSApp.appearance = NSAppearance(named: systemIsDark ? .aqua : .darkAqua)
            }

            guard let window = nsView.window else { return }
            window.isOpaque = false
            window.backgroundColor = .clear
            window.titlebarAppearsTransparent = true
        }
    }
}
```

Правила:
- `.preferredColorScheme(nil)` на macOS **не возвращает** системную тему после переключения — этим и был вызван баг «работает только при светлой системе». Используется `NSApp.appearance`.
- Настройка компактная: маленькая иконка в сайдбаре (полумесяц), без широкого сегмент-контрола.
- Три состояния (системная / светлая / тёмная) — опционально; базовая версия использует тумблер «противоположная системной».
- Цвет текста и иконок берётся из семантических стилей (`.primary`, `.secondary`), а не из хардкода, иначе в тёмной теме получаем нечитаемое.

---

## 9. Фоны превью

| Фон | Статус | Файл |
|---|---|---|
| Размытые динамические круги (по умолчанию) | обязательный | `Backgrounds/BlurredCirclesBackground.swift` |
| Обои рабочего стола | обязательный | `Backgrounds/WallpaperBackground.swift` |
| Матрица | обязательный | `Backgrounds/MatrixBackground.swift` |
| Однотонный / контрастный контроль | служебный | `Backgrounds/BackgroundStyle.swift` |

Правила:
- Круги **медленно двигаются** (`TimelineView(.animation(minimumInterval: 1/30))`), скорость 0.035–0.06, размытие 80–100. Статичный фон не показывает половину дефектов стекла.
- Фон всегда `ignoresSafeArea()` и не участвует в хит-тестинге (`.allowsHitTesting(false)`).
- Смена фона мгновенная, без анимации перехода — иначе сложно сравнивать оттенки.
- Фон не попадает в экспорт: в сгенерированный код уходит только стекло, фон — заглушка `Color.clear` с комментарием.

---

## 10. Режимы превью: два эталонных

Из экспериментального проекта остаются два варианта — системный prominent и кастомная линза. Обычный `TabView` и `sidebarAdaptable` убраны: после prominent они не дают новой информации, а на macOS ещё и не показывают prominent там, где его ждёшь.

| Режим | Что показывает | Как собрано | Судьба |
|---|---|---|---|
| `prominent` (вариант 1) | системный `TabView`: три обычные вкладки и одна `Tab(role: .prominent)` | `Tab(..., role: .prominent)` | остаётся, эталон системы |
| `custom` (вариант 4) | независимая линза поверх плотного фона, не `TabView` | своя капсула-линза, §17 | остаётся, эталон оптики |
| `ordinary` | контрольный опыт: те же вкладки без prominent | `Tab` без роли | убран, дублировал prominent |
| `sidebar` | принудительный `.sidebarAdaptable` | `.tabViewStyle(.sidebarAdaptable)` | убран, prominent уезжает в sidebar |

Требования:
- Сравнение честное: в `prominent` и `custom` один и тот же контент под стеклом. Фон для проверки — плотный мелкий текст в несколько строк (`OPTICS 0123456789 · «СТЕКЛО» · row N` + `SWIFTUI 27 · SHARP DETAILS`), иначе прозрачности и преломлению нечего искажать.
- Переключатель над превью; при смене режима превью пересобирается целиком (`.id(mode)`), иначе в кадре остаётся glass-состояние предыдущего режима и картинка врёт.
- `prominent` — эталон: не редактируется, не экспортируется. Редактируется и экспортируется только `custom`.
- В `custom` отдельно сравниваются два опыта — «стекло без blur» и «стекло с `.blur(radius: 20)`». Это проверка оптики; вариант с blur в экспорт не идёт (§12.4).
- Каждая вкладка в `prominent` несёт одинаковую сцену с разным акцентом: так видно, что стекло таббара преломляет один и тот же фон независимо от контента вкладки.

### 10.1. Эталонный код варианта 1 — системный prominent

Четыре вкладки, из них одна `role: .prominent`. Ничего своего: ни линзы, ни контейнера, ни теней — это поведение системы, с ним сравниваются все остальные элементы редактора.

```swift
TabView {
    Tab("События", systemImage: "calendar") {
        TabScene(title: "События", icon: "calendar", accent: .orange)
    }
    Tab("Праздники", systemImage: "gift") {
        TabScene(title: "Праздники", icon: "gift", accent: .pink)
    }
    Tab("Развлечения", systemImage: "sparkles") {
        TabScene(title: "Развлечения", icon: "sparkles", accent: .purple)
    }
    Tab("Корзина", systemImage: "cart", role: .prominent) {
        TabScene(title: "Корзина", icon: "cart", accent: .blue)
    }
}
```

Сцена вкладки — одинаковый плотный фон во всех вкладках, иначе проверять преломление нечего:

```swift
private struct TabScene: View {
    let title: String
    let icon: String
    let accent: Color

    var body: some View {
        ZStack {
            TestBackdrop()                       // мелкий текст, см. ниже
            VStack(spacing: 20) {
                Image(systemName: icon).font(.system(size: 60)).foregroundStyle(accent)
                Text(title).font(.largeTitle.bold())
                Text("01 02 03 04 05 06 07 08 09 10")
                    .font(.system(size: 18, design: .monospaced))
            }
            .padding(28)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
        }
    }
}

private struct TestBackdrop: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(colors: [.indigo.opacity(0.36), .cyan.opacity(0.24), .orange.opacity(0.25)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(spacing: 30) {
                    ForEach(0..<16, id: \.self) { row in
                        HStack {
                            Text("OPTICS 0123456789 · «СТЕКЛО» · row \(row)")
                            Spacer()
                            Text("SWIFTUI 27 · SHARP DETAILS")
                        }
                        .font(.system(size: 18, weight: .medium, design: .monospaced))
                        .foregroundStyle(.primary.opacity(0.43))
                    }
                }
                .padding(22)
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipped()
            }
        }
        .ignoresSafeArea()
    }
}
```

Правила для этого режима:
- `TestBackdrop` входит в проект редактора как служебный фон превью, а не как элемент экспорта.
- Смена режима — через `.id(mode)` на контейнере превью, иначе стекло остаётся в состоянии предыдущего режима.
- Если `Tab(role: .prominent)` в текущем SDK не компилируется, режим помечается недоступным, а не подменяется кастомной линзой: эталон должен быть системным или никаким.

---

## 11. Структура проекта и правило 600 строк

Правило относится к **файлам исходного кода Swift**. Markdown-документация лимитом не ограничена.

```
LiquidGlassLab/
├── App/
│   ├── LiquidGlassLabApp.swift          @main, сцена, окно
│   └── WindowTransparency.swift         прозрачность окна, тема
├── Model/
│   ├── GlassComponent.swift             enum типов элементов
│   ├── GlassStyleConfig.swift           общий стиль: вариант, tint, радиус, плотность
│   ├── AppearanceChoice.swift           тема
│   ├── Button/GlassButtonConfig.swift
│   ├── Slider/GlassSliderConfig.swift
│   ├── Group/GlassGroupConfig.swift
│   ├── Input/GlassInputConfig.swift     TextField / SecureField / TextEditor
│   └── Date/GlassDateConfig.swift       DatePicker + материал
├── Render/
│   ├── GlassShapeFactory.swift          ShapeKind → AnyShape
│   ├── GlassBuilder.swift               конфиг → Glass
│   ├── GlassStyleRendering.swift        модификатор стекла / материала
│   ├── Button/GlassButtonView.swift
│   ├── Slider/GlassSliderView.swift
│   ├── Group/GlassGroupView.swift
│   ├── Input/GlassInputView.swift
│   └── Date/GlassDateView.swift
├── Backgrounds/
│   ├── BackgroundStyle.swift
│   ├── BlurredCirclesBackground.swift
│   ├── WallpaperBackground.swift
│   └── MatrixBackground.swift
├── Editor/
│   ├── EditorRootView.swift
│   ├── ElementEditorView.swift
│   ├── Button/ButtonEditorView.swift
│   ├── Slider/SliderEditorView.swift
│   ├── Group/GroupEditorView.swift
│   ├── Sidebar/SidebarView.swift
│   └── Shared/
│       ├── GlassStyleEditorSection.swift
│       ├── LabeledSlider.swift
│       ├── SFSymbols.swift
│       └── SymbolPicker.swift
├── Preview/
│   ├── PreviewCanvasView.swift
│   ├── PreviewModeBar.swift
│   ├── ControlDragModifier.swift
│   └── CursorModifier.swift
├── CodeGen/
│   ├── CodeGenerator.swift              сборка файла
│   ├── CodeFormatting.swift             indent, escape, fmt
│   ├── ButtonCodeEmitter.swift
│   ├── SliderCodeEmitter.swift
│   ├── GroupCodeEmitter.swift
│   └── InputCodeEmitter.swift
├── Store/
│   ├── ProjectStore.swift               @Observable: элементы, группы, фон, тема
│   └── Templates.swift                  пресеты из §4.2
└── Resources/Assets.xcassets
```

Принципы:
- **Модель отделена от вида.** Конфиг описывает параметры, `Render/` и `CodeGen/` строят из него превью и код. Одни и те же параметры → одинаковый результат.
- **Инспекторы раздельные.** `ButtonEditorView`, `SliderEditorView`, `GroupEditorView` получают `@Binding` своей модели. Внутри больших `Form` вложенные `Binding` не создаются.
- **Состояние через `@Observable`**, без `ObservableObject`/`@Published`.
- **Один тип элемента = папка + файл модели + файл рендера + файл эмиттера.** Новый элемент не трогает существующие.
- Если файл приближается к 600 строкам — вынести секции в extension-файл (`GlassSliderView+Layout.swift`), а не сжимать код.

---

## 12. Баги за месяц: ❌ что было / ✅ как правильно

### 12.1. Binding внутри `Form`

```swift
// ❌ Binding создаётся внутри Form, тип теряется, Picker ломает вывод типов
Form {
    let item = binding.items[selected]     // Derived Binding, компилятор «плывёт»
    TextField("Текст", text: item.title)
    Picker("Анимация", selection: item.animation) { … }
}

// ✅ отдельная вью с явным @Binding, индекс нормализован снаружи
struct ItemInspectorView: View {
    @Binding var item: BarItem
    var body: some View {
        TextField("Текст", text: $item.title)
        Picker("Анимация", selection: $item.selectionEffect) { … }
    }
}
```

### 12.2. `Picker` и `Hashable`

```swift
// ❌ значения не Hashable → ошибка вывода типа, маскирующаяся под «Binding<BarItem>»
enum BarContent: String, CaseIterable { case icon, text, both }

// ✅
enum BarContent: String, CaseIterable, Identifiable, Hashable {
    var id: String { rawValue }
}
```

### 12.3. Коллизия имён свойств

Свойство модели `animation` конфликтует с модификатором `.animation(_:value:)` и путает вывод типов в `Picker(selection:)`. Переименовано в `selectionEffect` — ошибка ушла. Правило: не называть поля моделей именами SwiftUI-модификаторов (`animation`, `padding`, `offset`, `scale`, `frame`, `shadow`).

### 12.4. Глобальный blur

```swift
// ❌ размывается вся иерархия: текст, иконки, границы, весь контейнер
ZStack { … }.blur(radius: style.blurRadius)

// ✅ размытие только у материала, текст всегда чёткий
content.background {
    Color.clear.glassEffect(style.glass, in: shape)
}
```

### 12.5. Щели 1–2px между панелями

```swift
// ❌ HSplitView рисует собственный разделитель и оставляет зазор,
//    сквозь который видно рабочий стол в прозрачном окне
HSplitView { sidebar; inspector; preview }

// ✅ плотная компоновка, разделитель — оверлей 1px
HStack(spacing: 0) {
    SidebarView().frame(width: 240)
        .overlay(alignment: .trailing) { Rectangle().fill(.separator).frame(width: 1) }
    ElementEditorView().frame(width: 330)
        .overlay(alignment: .trailing) { Rectangle().fill(.separator).frame(width: 1) }
    PreviewCanvasView().frame(maxWidth: .infinity)
}
```

### 12.6. Тема

См. §8. Корневая причина: `preferredColorScheme(nil)` не возвращает системную тему на macOS.

```swift
// ❌
.preferredColorScheme(store.darkMode ? .dark : nil)

// ✅
.background(WindowTransparency(darkMode: store.darkMode))   // NSApp.appearance
```

### 12.7. Слайдер

См. §6. Все баги заливки относились к самописному слайдеру из `Capsule()` + `DragGesture`: «половинка в нуле» и «недозалив на максимуме» — из формулы без краевых ветвей, «ползунок в ползунке» — из заливки по всей ширине трека. Нативный `Slider(value:in:)` на macOS 26 ведёт себя правильно без единой строки своей физики. Проверять надо не формулу, а необходимость своего слайдера.

### 12.8. `.interactive()` визуально ничего не делает

На macOS `Glass.interactive()` не даёт заметного hover/press-эффекта у кастомного стекла. Тумблер «Интерактивность» убран из редактора; `.interactive()` включён всегда как безопасный дефолт. Нажатие, если нужно, реализуется явным состоянием (`isPressed` → `scaleEffect` 0.97 и `opacity` 0.45).

### 12.9. Дубли `@main` и `ContentView`

```swift
// ❌ в проекте два @main и старая ContentView рядом с новым корнем
//    → "Invalid redeclaration of 'ContentView'"

// ✅ один @main (App/), один корневой View, шаблонные файлы удалены из target
```

### 12.10. Файлы не в target

Симптом: `Cannot find type 'GlassButtonConfig' in scope`, хотя файл существует. Причина — файл не добавлен в Target Membership. Проверка: File Inspector (⌥⌘1) → Target Membership. Папки в Xcode на сборку не влияют.

### 12.11. `Void`-выражения в тернарном операторе

```swift
// ❌ один из вариантов возвращает Void → "result of call is unused"
(background == 0 ? AnyShapeStyle(gradient) : AnyShapeStyle(Color.black))

// ✅ группа вместо тернарника стилей
Group {
    if background == 0 { gradient } else { Color.black }
}
```

### 12.12. Экспорт расходится с превью

Причина — параметры считались дважды: один раз в рендере, второй раз в эмиттере. Правило: эмиттер получает **тот же** `GlassStyleConfig`, что и рендер, и читает только его поля. Никаких `if`-ов с числами в генераторе.

### 12.13. Тени кнопок теряются при экспорте

Симптом: в превью у кнопки тень, в сгенерированном коде — плоская кнопка. Причина: тень была навешана модификатором на вью в рендере и отсутствовала в конфиге, поэтому эмиттер о ней просто не знал.

Правило: тень — такой же токен, как радиус и оттенок (§5), и в экспорт уходит тем же способом, что и в превью.

```swift
// ❌ тень обрезается клипом, а стекло её не подхватывает
content
    .glassEffect(style.glass, in: Capsule())
    .clipShape(Capsule())
    .shadow(color: .black.opacity(0.25), radius: 8, y: 4)

// ✅ невидимая подложка держит тень, стекло рисуется поверх
ZStack {
    Capsule()
        .fill(.clear)
        .shadow(color: style.shadow.color.color,
                radius: style.shadow.radius,
                x: style.shadow.x,
                y: style.shadow.y)
    content
        .glassEffect(style.glass, in: style.shape.anyShape)
}
```

Требования:
- эмиттер выводит тот же `ZStack`, что и рендер; при `shadow.enabled == false` не выводит ничего;
- `.shadow()` после `clipShape` обрезается — типичная причина «в редакторе тень есть, в коде нет»;
- тень не должна попадать под `.opacity()` плотности стекла, иначе при 0.45 бледнеет и она;
- у сгруппированных кнопок тень ставится на контейнер группы (§3), а не на каждую кнопку: иначе в месте слияния появляется тёмный шов;
- `x`/`y`/`radius` пишутся в экспорт как есть, без пересчёта в пиксели экрана.

---

## 13. Экспорт кода (OpenCode)

Требования:
- Выдаётся либо один файл (`GeneratedGlassView.swift`) с `GlassEffectContainer` и всеми элементами, либо набор файлов по компонентам — переключатель в настройках экспорта.
- В коде сохраняются токены: `cornerRadius`, `tint`, `variant`, `useTint`, `glassDensity`, форма.
- **Нет конфликтов имён:** хост-приложение использует `MyApp.swift` + `GlassHostView`, сгенерированный файл не объявляет `@main` и `ContentView`.
- Фон в экспорт не входит; вместо него `Color.clear` с комментарием.
- Числа максимально «круглые»: `22` вместо `21.9999999`, форматирование через `CodeFormatting.swift`.
- Файл экспорта компилируется без предупреждений, все типы самодостаточны (никаких ссылок на `ProjectStore`).

Минимальный контракт эмиттера:

```swift
protocol GlassCodeEmitter {
    func emit(_ element: GlassElement) -> String
    func imports() -> [String]
}
```

---

## 14. Чек-лист перед сборкой и коммитом

1. Все `.swift`-файлы < 600 строк.
2. Все файлы в Target Membership, один `@main`.
3. `Picker`-значения `Hashable`, свойства моделей не совпадают с именами модификаторов.
4. `GlassEffectContainer` один на группу, `glassEffectID` по `UUID`.
5. Слайдер: по умолчанию нативный `Slider(value:in:)`. Свой ползунок — только если включён осознанно, и тогда проверить оба края руками: ноль пуст, максимум залит полностью.
6. Тема переключается при тёмной системной теме.
7. Щелей между панелями нет (проверить в тёмном фоне).
8. Экспортированный код собирается в чистом проекте.
9. Фоны: круги анимированы, обои и матрица переключаются.
10. Превью на `prominent` и `custom` не ломает радиус, оттенок и тень; при смене режима кадр пересобирается.
11. Тень из конфига доходит до экспорта: сгенерированная кнопка не плоская.
12. Toolbar: один контейнер на панель, группы разделены разрывом, а не вторым контейнером; при узком окне хвост уходит в «…».
13. Линза: отдельный слой от трека, индекс клампится, одиночный клик меняет выбор без сдвига.

---

## 15. Открытые вопросы

1. `.prominent` в текущем SDK: если `Tab(role: .prominent)` недоступен, режим показывается как эталон только в `sidebarAdaptable`-варианте или скрывается?
2. Плотность стекла: оставить диапазон 0.35…1.0 (рекомендация) или дать 0…1.0 с честным предупреждением о «провале» материала?
3. Тема: тумблер «противоположная системной» (текущее) или три состояния (системная / светлая / тёмная)?
4. Слайдер: базовый элемент — нативный `Slider` с `.tint()`; свой ползунок вынести в опциональный переключатель редактора или убрать совсем?
5. Экспорт: однофайловый по умолчанию или по компонентам?
6. Toolbar: одна капсула по центру (как в Xcode) или панель на всю ширину окна (как в Telegram)?

---

## 16. Toolbar — панель инструментов

Ряд стеклянных кнопок-иконок в одной капсуле, разбитый на смысловые группы. Два живых примера: верхняя панель редактора (Xcode — вкладки, запуск, схема, инспекторы) и нижняя панель ввода (Telegram — вложения, поле сообщения, отправка).

### 16.1. Модель

```swift
enum GlassToolbarPlacement: String, CaseIterable, Identifiable {
    case top, bottom
    var id: String { rawValue }
}

struct GlassToolbarItem: Identifiable, Equatable {
    var id = UUID()
    var symbol: String
    var title: String? = nil
    var isEnabled: Bool = true
    var isToggled: Bool = false        // для «жирный», «курсив», «превью»
}

struct GlassToolbarConfig: Equatable {
    var placement: GlassToolbarPlacement = .top
    var items: [GlassToolbarItem] = []
    var height: Double = 52
    var itemSpacing: Double = 6
    var containerSpacing: Double = 14
    var breakEvery: Int = 3            // через сколько иконок ставить разделитель
    var showsSeparator: Bool = true
    var style: GlassStyleConfig = GlassStyleConfig()
}
```

### 16.2. Рендер

Один контейнер на всю панель. Разделение на группы — разрыв по ширине внутри `HStack`, а не второй контейнер.

```swift
struct GlassToolbarView: View {
    let config: GlassToolbarConfig
    @Namespace private var toolbarNamespace

    var body: some View {
        GlassEffectContainer(spacing: config.containerSpacing) {
            HStack(spacing: config.itemSpacing) {
                ForEach(Array(config.items.enumerated()), id: \.element.id) { index, item in
                    if config.showsSeparator, index > 0, index % config.breakEvery == 0 {
                        Rectangle()
                            .fill(.separator)
                            .frame(width: 1, height: config.height * 0.45)
                    }
                    GlassToolbarButton(item: item, style: config.style)
                        .glassEffectID(item.id, in: toolbarNamespace)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: config.height)
        }
        .frame(maxWidth: .infinity)
    }
}
```

Кнопка панели — обычная стеклянная кнопка из §2, но квадратная и без горизонтальных отступов:

```swift
struct GlassToolbarButton: View {
    let item: GlassToolbarItem
    let style: GlassStyleConfig

    var body: some View {
        Button {} label: {
            Image(systemName: item.symbol)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 34, height: 34)
        }
        .buttonStyle(.plain)
        .disabled(!item.isEnabled)
        .foregroundStyle(item.isToggled ? style.tint.color : .primary)
    }
}
```

### 16.3. Правила

1. **Один контейнер на панель.** Панель из двух-трёх контейнеров на стыке даёт двойную обводку и видимый шов — та же ошибка, что в §3.2.
2. **Разделитель — не повод для нового контейнера.** Разрыв делается `Rectangle().fill(.separator)` или пустым отступом. Если раздуть `containerSpacing` сверх разрыва, разделённые группы снова слипнутся в одну капсулу.
3. **Высота задаётся один раз.** Кнопки фиксированного размера внутри `height`; если кнопка тянет высоту сама, панель «гуляет» при смене иконки.
4. **Верхняя панель и зона заголовка.** При `.windowStyle(.hiddenTitleBar)` верхняя кромка окна — зона перетаскивания. Проверить, что клик доходит до `Button`, а не двигает окно; при необходимости отступить от кромки или дать панели собственную подложку.
5. **Нижняя панель в стиле Telegram.** Стекло — на панели, `TextField` внутри без своего стекла. Двойное стекло (панель + поле) даёт мутное пятно — тот же принцип, что у линзы в §17.3.
6. **Переполнение.** При узком окне панель не сжимает иконки (ломаются hit-зоны), а убирает хвост в меню «…».
7. **Тень — на контейнер панели**, не на каждую кнопку: иначе на стыках слияния появляются тёмные швы (§12.13).
8. **Экспорт:** панель выгружается одним `View` с конфигом в константах (символы, высота, spacing, style). `@Namespace` переносится как есть, `glassEffectID` — по `UUID` элементов.

### 16.4. Чем toolbar отличается от группы

| | Группа (§4) | Toolbar |
|---|---|---|
| Расположение | свободное, внутри контента | привязано к кромке окна |
| Высота | по содержимому | фиксированная |
| Переполнение | не обрабатывает | уводит в «…» |
| Назначение | блок кнопок на экране | панель команд окна |
| Модель | `GlassGroupConfig` | `GlassToolbarConfig` |

---

## 17. Линза — капсула выбора поверх ряда иконок

Независимый слой поверх иконок, а не `TabView`. Это вариант 4 из эксперимента: капсула-трек, отдельная капсула-линза, иконки сверху, перетаскивание по ряду.

### 17.1. Модель

```swift
struct GlassLensConfig: Equatable {
    var symbols: [String] = ["phone.fill", "person.crop.circle.fill",
                             "bubble.left.and.bubble.right.fill", "gearshape.fill"]
    var slotSize: Double = 84          // ширина одного слота
    var height: Double = 72
    var selectedIndex: Int = 2
    var tint: TintColor = .blue
    var trackFill: Double = 0.10       // заливка трека
    var lensFill: Double = 0.09        // заливка линзы в покое
    var lensFillPressed: Double = 0.18 // заливка линзы при нажатии
    var lensInset: Double = 4          // отступ линзы от края слота
    var lensScaleRest: Double = 0.88
    var lensScalePressed: Double = 1.08
    var style: GlassStyleConfig = GlassStyleConfig()
}
```

### 17.2. Рендер

```swift
struct GlassLensView: View {
    @Binding var config: GlassLensConfig
    @State private var draggedIndex: Int?
    @State private var pressing = false

    private var activeIndex: Int { draggedIndex ?? config.selectedIndex }
    private var slot: CGFloat { CGFloat(config.slotSize) }

    var body: some View {
        ZStack(alignment: .leading) {
            // трек — стекло в своём слое
            Capsule()
                .fill(config.tint.color.opacity(config.trackFill))
                .glassEffect(.regular, in: Capsule())

            // линза — отдельная капсула, НЕ внутри контейнера трека
            Capsule()
                .fill(config.tint.color.opacity(pressing ? config.lensFillPressed : config.lensFill))
                .glassEffect(.regular.interactive(), in: Capsule())
                .frame(width: slot - config.lensInset * 2,
                       height: CGFloat(config.height) - config.lensInset * 2)
                .scaleEffect(pressing ? config.lensScalePressed : config.lensScaleRest)
                .offset(x: CGFloat(activeIndex) * slot + config.lensInset)
                .animation(.spring(response: 0.28, dampingFraction: 0.75), value: activeIndex)
                .animation(.spring(response: 0.26, dampingFraction: 0.72), value: pressing)

            HStack(spacing: 0) {
                ForEach(config.symbols.indices, id: \.self) { index in
                    Image(systemName: config.symbols[index])
                        .font(.system(size: 27, weight: .medium))
                        .foregroundStyle(index == activeIndex ? config.tint.color : Color.primary)
                        .frame(width: slot, height: CGFloat(config.height))
                        .contentShape(Rectangle())
                }
            }
        }
        .frame(width: slot * CGFloat(config.symbols.count), height: CGFloat(config.height))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    pressing = true
                    draggedIndex = clamp(Int(value.location.x / slot))
                }
                .onEnded { value in
                    config.selectedIndex = clamp(Int(value.location.x / slot))
                    draggedIndex = nil
                    pressing = false
                }
        )
    }

    private func clamp(_ index: Int) -> Int {
        min(max(index, 0), config.symbols.count - 1)
    }
}
```

### 17.3. Правила

1. **Линза отдельно от трека.** Обе капсулы не кладутся в общий `GlassEffectContainer`: вместе они сливаются в одно пятно, и линза перестаёт читаться. Тот же принцип, что у ползунка слайдера (§6.5).
2. **Ширина трека производная:** `slot * count`. Жёсткая ширина при смене числа иконок оставляет пустое стекло справа или обрезает последний слот.
3. **Индекс клампится в `0...count-1`.** Без клампа drag за пределами ряда уводит линзу за край и залипает там.
4. **Обратная связь — `scaleEffect` и `fill`**, а не `.interactive()`: на macOS `interactive()` заметного press-эффекта не даёт (§12.8). 0.88 → 1.08 и 0.09 → 0.18 работают.
5. **Анимация только на `offset` и `scale`.** `.animation` на контейнере дёргает иконки вместе с линзой.
6. **`DragGesture(minimumDistance: 0)`** — иначе одиночный клик по иконке не меняет выбор, нужен сдвиг.
7. **Ховер не двигает линзу.** Нужна подсветка слота — менять прозрачность иконки, но не позицию линзы.
8. **Blur-вариант из эксперимента** (`Capsule().blur(radius: 20)`) остаётся только тестом оптики в превью и в экспорт не идёт (§12.4).
9. **Экспорт:** линза выгружается как `View` с `@State` внутри и `@Binding selectedIndex` наружу. `@Namespace` не нужен — слияния здесь нет.
