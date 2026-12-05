//
//  GlassButtonModel.swift
//  LiquidGlassEditor
//
//  Модель данных редактора: полиморфный элемент Liquid Glass, холст, проект.
//  Модель полностью Codable — это позволяет сохранять проекты
//  в JSON и генерировать их из CLI (см. CLI.swift).
//

import SwiftUI
import AppKit

// MARK: - Цвет, пригодный для JSON

/// Цвет в sRGB. В отличие от SwiftUI.Color стабильно кодируется в JSON,
/// поэтому его можно безопасно сохранять и экспортировать в код.
struct RGBAColor: Codable, Equatable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init(_ color: Color) {
        let ns = NSColor(color).usingColorSpace(.sRGB)
        if let ns {
            self.init(
                red: Double(ns.redComponent),
                green: Double(ns.greenComponent),
                blue: Double(ns.blueComponent),
                alpha: Double(ns.alphaComponent)
            )
        } else {
            self = .blue
        }
    }

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    static let blue = RGBAColor(red: 0.00, green: 0.48, blue: 1.00)
    static let green = RGBAColor(red: 0.20, green: 0.78, blue: 0.35)
    static let orange = RGBAColor(red: 1.00, green: 0.58, blue: 0.00)
    static let purple = RGBAColor(red: 0.69, green: 0.32, blue: 0.87)
    static let pink = RGBAColor(red: 1.00, green: 0.18, blue: 0.33)
    static let gray = RGBAColor(red: 0.56, green: 0.56, blue: 0.58)
}

// MARK: - Пункт меню

/// Пункт иерархического меню. `children` непустой — значит, это подменю.
struct MenuItem: Identifiable, Equatable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String = "Пункт"
    var icon: String = ""
    var children: [MenuItem] = []

    init(title: String, icon: String = "", children: [MenuItem] = []) {
        self.title = title
        self.icon = icon
        self.children = children
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, icon, children
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Пункт"
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? ""
        children = try c.decodeIfPresent([MenuItem].self, forKey: .children) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(title, forKey: .title)
        try c.encode(icon, forKey: .icon)
        try c.encode(children, forKey: .children)
    }

    static var defaults: [MenuItem] {
        [
            MenuItem(title: "Открыть", icon: "folder"),
            MenuItem(
                title: "Экспорт",
                icon: "square.and.arrow.up",
                children: [
                    MenuItem(title: "SwiftUI…", icon: "swift"),
                    MenuItem(title: "JSON…", icon: "curlybraces")
                ]
            ),
            MenuItem(title: "Настройки…", icon: "gearshape")
        ]
    }
}

// MARK: - Анимация элемента

/// Настройки появления/исчезновения и перехода стекла.
struct ElementAnimation: Equatable, Codable {
    var transition: GlassTransition = .materialize
    var curve: AnimationCurve = .snappy
    /// Длительность эффекта в секундах.
    var duration: Double = 0.45
    /// Проигрывать демонстрацию при выборе элемента в редакторе.
    var autoDemo: Bool = true
    /// Показывать элемент с анимацией при запуске сгенерированного кода.
    var appearOnStart: Bool = true
    /// Объединять стекло соседних элементов через `glassEffectUnion`.
    var useUnion: Bool = false

    enum GlassTransition: String, CaseIterable, Identifiable, Codable {
        case identity
        case matchedGeometry
        case materialize

        var id: String { rawValue }

        var title: String {
            switch self {
            case .identity: return "Без перехода"
            case .matchedGeometry: return "Matched Geometry"
            case .materialize: return "Materialize"
            }
        }

        var code: String {
            switch self {
            case .identity: return ".identity"
            case .matchedGeometry: return ".matchedGeometry"
            case .materialize: return ".materialize"
            }
        }
    }

    enum AnimationCurve: String, CaseIterable, Identifiable, Codable {
        case smooth
        case snappy
        case spring
        case linear
        case easeInOut

        var id: String { rawValue }

        var title: String {
            switch self {
            case .smooth: return "Smooth"
            case .snappy: return "Snappy"
            case .spring: return "Spring"
            case .linear: return "Linear"
            case .easeInOut: return "Ease In Out"
            }
        }

        func animation(duration: Double) -> Animation {
            let d = min(max(duration, 0.05), 10)
            switch self {
            case .smooth: return .smooth(duration: d)
            case .snappy: return .snappy(duration: d)
            case .spring: return .spring(duration: d, bounce: 0.22)
            case .linear: return .linear(duration: d)
            case .easeInOut: return .easeInOut(duration: d)
            }
        }

        func code(duration: Double) -> String {
            let d = min(max(duration, 0.05), 10)
            let value = CodeFormat.number(d)
            switch self {
            case .smooth: return ".smooth(duration: \(value))"
            case .snappy: return ".snappy(duration: \(value))"
            case .spring: return ".spring(duration: \(value), bounce: 0.22)"
            case .linear: return ".linear(duration: \(value))"
            case .easeInOut: return ".easeInOut(duration: \(value))"
            }
        }
    }

    /// Готовые скорости, как в PowerPoint.
    static let presets: [(title: String, duration: Double)] = [
        ("Очень медленно", 2.0),
        ("Медленно", 1.0),
        ("Средне", 0.5),
        ("Быстро", 0.25)
    ]

    private enum CodingKeys: String, CodingKey {
        case transition, curve, duration, autoDemo, appearOnStart, useUnion
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ElementAnimation()
        transition = GlassTransition(
            rawValue: try c.decodeIfPresent(String.self, forKey: .transition) ?? ""
        ) ?? defaults.transition
        curve = AnimationCurve(
            rawValue: try c.decodeIfPresent(String.self, forKey: .curve) ?? ""
        ) ?? defaults.curve
        duration = try c.decodeIfPresent(Double.self, forKey: .duration) ?? defaults.duration
        autoDemo = try c.decodeIfPresent(Bool.self, forKey: .autoDemo) ?? defaults.autoDemo
        appearOnStart = try c.decodeIfPresent(Bool.self, forKey: .appearOnStart) ?? defaults.appearOnStart
        useUnion = try c.decodeIfPresent(Bool.self, forKey: .useUnion) ?? defaults.useUnion
    }

    var swiftUIAnimation: Animation {
        curve.animation(duration: duration)
    }
}

// MARK: - Полиморфный элемент

/// Один элемент холста. `type` определяет, какой нативный контрол рисуется
/// и какие поля инспектора показываются. Общие свойства (позиция, оттенок,
/// группа, анимация) работают для всех типов.
struct GlassElement: Identifiable, Equatable, Codable {
    var id: UUID = UUID()
    var type: ElementType = .button

    // MARK: Подпись

    var title: String = "Кнопка"
    var icon: String = "star.fill"
    var showIcon: Bool = true
    var labelTone: LabelTone = .auto

    // MARK: Общий вид

    var tint: RGBAColor = .blue
    var useTint: Bool = true
    var shadowRadius: Double = 8
    var fontSize: Double = 15

    // MARK: Кнопка

    var kind: ButtonKind = .custom
    var shapeKind: ButtonShape = .capsule
    var cornerRadius: Double = 16
    var paddingH: Double = 22
    var paddingV: Double = 11
    var variant: GlassVariant = .regular
    /// Встроенная реакция Liquid Glass. По умолчанию выключена:
    /// тогда «Своя» кнопка использует свою анимацию нажатия (scale/opacity).
    var interactive: Bool = false

    // MARK: Toggle

    var isOn: Bool = true

    // MARK: Slider

    var sliderAxis: SliderAxis = .horizontal
    var value: Double = 0.5
    var trackLength: Double = 180

    // MARK: Stepper

    var stepValue: Double = 0
    var stepIncrement: Double = 1
    var stepMin: Double = 0
    var stepMax: Double = 10

    // MARK: Menu

    var menuItems: [MenuItem] = MenuItem.defaults
    var menuSelection: String = ""

    // MARK: Группа с общей стеклянной линзой

    var lensItems: [LensItem] = LensItem.defaults
    var lensSelection: String = LensItem.defaults[1].id
    var lensVisibility: LensVisibility = .press
    var lensShape: LensShape = .circle
    var lensItemWidth: Double = 42
    var lensHeight: Double = 34
    var lensZoom: Double = 0.86
    var lensUseGlass: Bool = true
    var lensDemoTrigger: Int = 0

    // MARK: Раскладка

    var group: Int = 0            // 0 — без группы, 1...4 — группы
    var groupAlignment: GroupAlignment = .center

    /// Нормированная позиция центра элемента на холсте (0...1).
    var position: CGPoint = CGPoint(x: 0.5, y: 0.5)

    var animation: ElementAnimation = ElementAnimation()

    // MARK: Перечисления

    enum ElementType: String, CaseIterable, Identifiable, Codable {
        case button
        case toggle
        case slider
        case menu
        case stepper
        case lensGroup

        var id: String { rawValue }

        var title: String {
            switch self {
            case .button: return "Кнопка"
            case .toggle: return "Переключатель"
            case .slider: return "Фейдер"
            case .menu: return "Меню"
            case .stepper: return "Stepper"
            case .lensGroup: return "Стеклянная линза"
            }
        }

        var shortTitle: String {
            switch self {
            case .button: return "Кнопка"
            case .toggle: return "Switch"
            case .slider: return "Фейдер"
            case .menu: return "Меню"
            case .stepper: return "Stepper"
            case .lensGroup: return "Линза"
            }
        }

        var defaultIcon: String {
            switch self {
            case .button: return "star.fill"
            case .toggle: return "switch.2"
            case .slider: return "slider.horizontal.3"
            case .menu: return "filemenu.and.selection"
            case .stepper: return "plus.forwardslash.minus"
            case .lensGroup: return "circle.hexagongrid.fill"
            }
        }

        var listIcon: String {
            switch self {
            case .button: return "capsule"
            case .toggle: return "switch.2"
            case .slider: return "slider.horizontal.3"
            case .menu: return "filemenu.and.selection"
            case .stepper: return "plus.forwardslash.minus"
            case .lensGroup: return "circle.hexagongrid.fill"
            }
        }

        /// Нативные контролы нельзя перетаскивать за тело:
        /// иначе жест движения перекрывает работу Toggle/Slider/Menu.
        var hasNativeInteraction: Bool {
            self != .button
        }
    }

    enum ButtonKind: String, CaseIterable, Identifiable, Codable {
        case custom
        case glass
        case prominent

        var id: String { rawValue }

        var title: String {
            switch self {
            case .custom: return "Своя"
            case .glass: return ".glass"
            case .prominent: return ".glassProminent"
            }
        }
    }

    enum ButtonShape: String, CaseIterable, Identifiable, Codable {
        case capsule
        case rounded
        case circle

        var id: String { rawValue }

        var title: String {
            switch self {
            case .capsule: return "Пилюля"
            case .rounded: return "Скругление"
            case .circle: return "Круг"
            }
        }
    }

    enum GlassVariant: String, CaseIterable, Identifiable, Codable {
        case regular
        case clear

        var id: String { rawValue }

        var title: String {
            switch self {
            case .regular: return "Regular"
            case .clear: return "Clear"
            }
        }
    }

    enum LabelTone: String, CaseIterable, Identifiable, Codable {
        case auto
        case light
        case dark

        var id: String { rawValue }

        var title: String {
            switch self {
            case .auto: return "Авто"
            case .light: return "Светлый"
            case .dark: return "Тёмный"
            }
        }
    }

    enum GroupAlignment: String, CaseIterable, Identifiable, Codable {
        case left
        case center
        case right
        case top
        case bottom

        var id: String { rawValue }

        var title: String {
            switch self {
            case .left: return "Слева"
            case .center: return "По центру"
            case .right: return "Справа"
            case .top: return "Сверху"
            case .bottom: return "Снизу"
            }
        }
    }

    enum SliderAxis: String, CaseIterable, Identifiable, Codable {
        case horizontal
        case vertical

        var id: String { rawValue }

        var title: String {
            switch self {
            case .horizontal: return "Горизонтальный"
            case .vertical: return "Вертикальный"
            }
        }

        var sign: String {
            self == .horizontal ? "↔" : "↕"
        }
    }

    // MARK: Инициализация

    /// Удобный инициализатор для кода и шаблонов: тип задаёт
    /// подпись и иконку по умолчанию, остальное можно переопределить.
    init(
        title: String? = nil,
        icon: String? = nil,
        type: ElementType = .button,
        showIcon: Bool = true,
        labelTone: LabelTone = .auto,
        tint: RGBAColor = .blue,
        useTint: Bool = true,
        shadowRadius: Double = 8,
        fontSize: Double = 15,
        kind: ButtonKind = .custom,
        shapeKind: ButtonShape = .capsule,
        cornerRadius: Double = 16,
        paddingH: Double = 22,
        paddingV: Double = 11,
        variant: GlassVariant = .regular,
        interactive: Bool = false,
        isOn: Bool = true,
        sliderAxis: SliderAxis = .horizontal,
        value: Double = 0.5,
        trackLength: Double = 180,
        stepValue: Double = 0,
        stepIncrement: Double = 1,
        stepMin: Double = 0,
        stepMax: Double = 10,
        menuItems: [MenuItem] = MenuItem.defaults,
        menuSelection: String = "",
        lensItems: [LensItem] = LensItem.defaults,
        lensSelection: String = LensItem.defaults[1].id,
        lensVisibility: LensVisibility = .press,
        lensShape: LensShape = .circle,
        lensItemWidth: Double = 42,
        lensHeight: Double = 34,
        lensZoom: Double = 0.86,
        lensUseGlass: Bool = true,
        lensDemoTrigger: Int = 0,
        group: Int = 0,
        groupAlignment: GroupAlignment = .center,
        position: CGPoint = CGPoint(x: 0.5, y: 0.5),
        animation: ElementAnimation = ElementAnimation()
    ) {
        self.type = type
        self.title = title ?? type.title
        self.icon = icon ?? type.defaultIcon
        self.showIcon = showIcon
        self.labelTone = labelTone
        self.tint = tint
        self.useTint = useTint
        self.shadowRadius = shadowRadius
        self.fontSize = fontSize
        self.kind = kind
        self.shapeKind = shapeKind
        self.cornerRadius = cornerRadius
        self.paddingH = paddingH
        self.paddingV = paddingV
        self.variant = variant
        self.interactive = interactive
        self.isOn = isOn
        self.sliderAxis = sliderAxis
        self.value = value
        self.trackLength = trackLength
        self.stepValue = stepValue
        self.stepIncrement = stepIncrement
        self.stepMin = stepMin
        self.stepMax = stepMax
        self.menuItems = menuItems
        self.menuSelection = menuSelection
        self.lensItems = lensItems
        self.lensSelection = lensSelection
        self.lensVisibility = lensVisibility
        self.lensShape = lensShape
        self.lensItemWidth = lensItemWidth
        self.lensHeight = lensHeight
        self.lensZoom = lensZoom
        self.lensUseGlass = lensUseGlass
        self.lensDemoTrigger = lensDemoTrigger
        self.group = group
        self.groupAlignment = groupAlignment
        self.position = position
        self.animation = animation
    }

    // MARK: Вычисляемые свойства

    /// Настройка стеклянного эффекта для кнопок.
    var glass: Glass {
        var g: Glass = variant == .clear ? .clear : .regular
        if useTint { g = g.tint(tint.color) }
        if interactive { g = g.interactive() }
        return g
    }

    var shape: AnyShape {
        switch shapeKind {
        case .capsule: return AnyShape(Capsule())
        case .rounded: return AnyShape(RoundedRectangle(cornerRadius: cornerRadius))
        case .circle: return AnyShape(Circle())
        }
    }

    /// Форма выделения на холсте: кнопки повторяют свою форму,
    /// нативные контролы — скруглённый прямоугольник.
    var selectionShape: AnyShape {
        if type == .button { return shape }
        if type == .lensGroup {
            return AnyShape(Capsule())
        }
        return AnyShape(RoundedRectangle(cornerRadius: 12))
    }

    var textColor: Color {
        switch labelTone {
        case .auto: return .primary
        case .light: return .white
        case .dark: return .black
        }
    }

    var accentColor: Color {
        useTint ? tint.color : .accentColor
    }

    /// Текст для списка элементов.
    var displayTitle: String {
        if type == .lensGroup {
            return "Линза · \(lensItems.count)"
        }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return type.title }
        if type == .slider { return "\(trimmed) \(sliderAxis.sign)" }
        return trimmed
    }

    var stepRange: ClosedRange<Double> {
        let lower = min(stepMin, stepMax)
        let upper = max(stepMin, stepMax)
        guard upper > lower else { return 0...100 }
        return lower...upper
    }
}

// MARK: - Оценка размеров (для автоподгона и свободного режима)

extension GlassElement {
    /// Приблизительная ширина текста. Нужна только для раскладки,
    /// поэтому используется простая эвристика, а не измерение шрифта.
    var estimatedTextWidth: Double {
        guard !title.isEmpty else { return 0 }
        return Double(title.count) * fontSize * 0.56
    }

    var estimatedHeight: Double {
        fontSize * 1.35 + paddingV * 2
    }

    /// Ширина подписи без учёта горизонтальных отступов.
    var labelWidth: Double {
        var width = estimatedTextWidth
        if showIcon && !icon.isEmpty {
            width += fontSize * 1.15
            if !title.isEmpty { width += 8 }
        }
        return width
    }

    var estimatedWidth: Double {
        switch type {
        case .button:
            if shapeKind == .circle { return max(estimatedHeight, labelWidth + 16) }
            return labelWidth + paddingH * 2
        case .toggle:
            return labelWidth + 66
        case .slider:
            return sliderAxis == .horizontal
                ? trackLength + 12
                : max(fontSize * 2.4, 44)
        case .menu:
            return labelWidth + 52
        case .stepper:
            return labelWidth + 120
        case .lensGroup:
            return lensItemWidth * Double(max(lensItems.count, 1)) + 8
        }
    }

    var typeHeight: Double {
        switch type {
        case .button:
            return estimatedHeight
        case .toggle:
            return max(fontSize * 1.5, 26) + 8
        case .slider:
            return sliderAxis == .horizontal
                ? fontSize * 1.35 + 40
                : trackLength + fontSize * 1.35 + 20
        case .menu:
            return fontSize * 1.35 + 22
        case .stepper:
            return fontSize * 1.35 + 20
        case .lensGroup:
            return lensHeight + 10
        }
    }

    var estimatedSize: CGSize {
        if type == .button && shapeKind == .circle {
            let d = circleDiameter
            return CGSize(width: d, height: d)
        }
        return CGSize(width: estimatedWidth, height: typeHeight)
    }

    /// Диаметр для круглой кнопки — используется и в превью, и в экспорте,
    /// чтобы формы совпадали.
    var circleDiameter: Double {
        max(estimatedWidth, estimatedHeight).rounded()
    }
}

// MARK: - Codable (устойчивое чтение из JSON)

extension GlassElement {
    private enum CodingKeys: String, CodingKey {
        case id, type
        case title, icon, showIcon, labelTone
        case tint, useTint, shadowRadius, fontSize
        case kind, shapeKind, cornerRadius, paddingH, paddingV, variant, interactive
        case isOn
        case sliderAxis, value, trackLength
        case stepValue, stepIncrement, stepMin, stepMax
        case menuItems, menuSelection
        case lensItems, lensSelection, lensVisibility, lensShape
        case lensItemWidth, lensHeight, lensZoom, lensUseGlass, lensDemoTrigger
        case group, groupAlignment
        case position, x, y
        case animation
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = GlassElement()

        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()

        type = ElementType(
            rawValue: try c.decodeIfPresent(String.self, forKey: .type) ?? ""
        ) ?? defaults.type

        title = try c.decodeIfPresent(String.self, forKey: .title) ?? defaults.title
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? defaults.icon
        showIcon = try c.decodeIfPresent(Bool.self, forKey: .showIcon) ?? defaults.showIcon

        labelTone = LabelTone(
            rawValue: try c.decodeIfPresent(String.self, forKey: .labelTone) ?? ""
        ) ?? defaults.labelTone

        tint = try c.decodeIfPresent(RGBAColor.self, forKey: .tint) ?? defaults.tint
        useTint = try c.decodeIfPresent(Bool.self, forKey: .useTint) ?? defaults.useTint
        shadowRadius = try c.decodeIfPresent(Double.self, forKey: .shadowRadius) ?? defaults.shadowRadius
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? defaults.fontSize

        kind = ButtonKind(
            rawValue: try c.decodeIfPresent(String.self, forKey: .kind) ?? ""
        ) ?? defaults.kind

        shapeKind = ButtonShape(
            rawValue: try c.decodeIfPresent(String.self, forKey: .shapeKind) ?? ""
        ) ?? defaults.shapeKind

        cornerRadius = try c.decodeIfPresent(Double.self, forKey: .cornerRadius) ?? defaults.cornerRadius
        paddingH = try c.decodeIfPresent(Double.self, forKey: .paddingH) ?? defaults.paddingH
        paddingV = try c.decodeIfPresent(Double.self, forKey: .paddingV) ?? defaults.paddingV

        variant = GlassVariant(
            rawValue: try c.decodeIfPresent(String.self, forKey: .variant) ?? ""
        ) ?? defaults.variant

        interactive = try c.decodeIfPresent(Bool.self, forKey: .interactive) ?? defaults.interactive
        isOn = try c.decodeIfPresent(Bool.self, forKey: .isOn) ?? defaults.isOn

        sliderAxis = SliderAxis(
            rawValue: try c.decodeIfPresent(String.self, forKey: .sliderAxis) ?? ""
        ) ?? defaults.sliderAxis

        value = try c.decodeIfPresent(Double.self, forKey: .value) ?? defaults.value
        trackLength = try c.decodeIfPresent(Double.self, forKey: .trackLength) ?? defaults.trackLength

        stepValue = try c.decodeIfPresent(Double.self, forKey: .stepValue) ?? defaults.stepValue
        stepIncrement = try c.decodeIfPresent(Double.self, forKey: .stepIncrement) ?? defaults.stepIncrement
        stepMin = try c.decodeIfPresent(Double.self, forKey: .stepMin) ?? defaults.stepMin
        stepMax = try c.decodeIfPresent(Double.self, forKey: .stepMax) ?? defaults.stepMax

        menuItems = try c.decodeIfPresent([MenuItem].self, forKey: .menuItems) ?? defaults.menuItems
        menuSelection = try c.decodeIfPresent(String.self, forKey: .menuSelection) ?? defaults.menuSelection

        lensItems = try c.decodeIfPresent([LensItem].self, forKey: .lensItems) ?? defaults.lensItems
        lensSelection = try c.decodeIfPresent(String.self, forKey: .lensSelection) ?? defaults.lensSelection

        lensVisibility = LensVisibility(
            rawValue: try c.decodeIfPresent(String.self, forKey: .lensVisibility) ?? ""
        ) ?? defaults.lensVisibility

        lensShape = LensShape(
            rawValue: try c.decodeIfPresent(String.self, forKey: .lensShape) ?? ""
        ) ?? defaults.lensShape

        lensItemWidth = try c.decodeIfPresent(Double.self, forKey: .lensItemWidth) ?? defaults.lensItemWidth
        lensHeight = try c.decodeIfPresent(Double.self, forKey: .lensHeight) ?? defaults.lensHeight
        lensZoom = try c.decodeIfPresent(Double.self, forKey: .lensZoom) ?? defaults.lensZoom
        lensUseGlass = try c.decodeIfPresent(Bool.self, forKey: .lensUseGlass) ?? defaults.lensUseGlass
        lensDemoTrigger = try c.decodeIfPresent(Int.self, forKey: .lensDemoTrigger) ?? defaults.lensDemoTrigger

        group = try c.decodeIfPresent(Int.self, forKey: .group) ?? defaults.group

        groupAlignment = GroupAlignment(
            rawValue: try c.decodeIfPresent(String.self, forKey: .groupAlignment) ?? ""
        ) ?? defaults.groupAlignment

        if let value = try c.decodeIfPresent(CGPoint.self, forKey: .position) {
            position = value
        } else if let x = try c.decodeIfPresent(Double.self, forKey: .x),
                  let y = try c.decodeIfPresent(Double.self, forKey: .y) {
            position = CGPoint(x: x, y: y)
        } else {
            position = defaults.position
        }

        animation = try c.decodeIfPresent(ElementAnimation.self, forKey: .animation)
            ?? defaults.animation
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)

        try c.encode(id, forKey: .id)
        try c.encode(type.rawValue, forKey: .type)
        try c.encode(title, forKey: .title)
        try c.encode(icon, forKey: .icon)
        try c.encode(showIcon, forKey: .showIcon)
        try c.encode(labelTone.rawValue, forKey: .labelTone)
        try c.encode(tint, forKey: .tint)
        try c.encode(useTint, forKey: .useTint)
        try c.encode(shadowRadius, forKey: .shadowRadius)
        try c.encode(fontSize, forKey: .fontSize)
        try c.encode(kind.rawValue, forKey: .kind)
        try c.encode(shapeKind.rawValue, forKey: .shapeKind)
        try c.encode(cornerRadius, forKey: .cornerRadius)
        try c.encode(paddingH, forKey: .paddingH)
        try c.encode(paddingV, forKey: .paddingV)
        try c.encode(variant.rawValue, forKey: .variant)
        try c.encode(interactive, forKey: .interactive)
        try c.encode(isOn, forKey: .isOn)
        try c.encode(sliderAxis.rawValue, forKey: .sliderAxis)
        try c.encode(value, forKey: .value)
        try c.encode(trackLength, forKey: .trackLength)
        try c.encode(stepValue, forKey: .stepValue)
        try c.encode(stepIncrement, forKey: .stepIncrement)
        try c.encode(stepMin, forKey: .stepMin)
        try c.encode(stepMax, forKey: .stepMax)
        try c.encode(menuItems, forKey: .menuItems)
        try c.encode(menuSelection, forKey: .menuSelection)
        try c.encode(lensItems, forKey: .lensItems)
        try c.encode(lensSelection, forKey: .lensSelection)
        try c.encode(lensVisibility.rawValue, forKey: .lensVisibility)
        try c.encode(lensShape.rawValue, forKey: .lensShape)
        try c.encode(lensItemWidth, forKey: .lensItemWidth)
        try c.encode(lensHeight, forKey: .lensHeight)
        try c.encode(lensZoom, forKey: .lensZoom)
        try c.encode(lensUseGlass, forKey: .lensUseGlass)
        try c.encode(lensDemoTrigger, forKey: .lensDemoTrigger)
        try c.encode(group, forKey: .group)
        try c.encode(groupAlignment.rawValue, forKey: .groupAlignment)
        try c.encode(animation, forKey: .animation)
        // Позиция пишется плоскими x/y — так JSON проще писать руками.
        try c.encode(position.x, forKey: .x)
        try c.encode(position.y, forKey: .y)
    }
}

// MARK: - Холст и режим раскладки

enum LayoutMode: String, CaseIterable, Identifiable, Codable {
    case stack
    case free

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stack: return "Стопка"
        case .free: return "Свободно"
        }
    }
}

struct CanvasSettings: Codable, Equatable {
    var width: Double = 1000
    var height: Double = 640
    var layout: LayoutMode = .free
    /// Дистанция слияния стеклянных элементов (GlassEffectContainer.spacing).
    var spacing: Double = 12
    /// Расстояние между элементами в группе (HStack/VStack spacing).
    var itemSpacing: Double = 12
    /// Поля холста.
    var padding: Double = 40
    var background: BackgroundStyle = .gradient
    /// Экспортировать как адаптивный GeometryReader (позиции в процентах).
    var adaptiveExport: Bool = true
    var includePreview: Bool = true

    init() {}

    private enum CodingKeys: String, CodingKey {
        case width, height, layout, spacing, itemSpacing, padding
        case background, adaptiveExport, includePreview
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = CanvasSettings()
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? defaults.width
        height = try c.decodeIfPresent(Double.self, forKey: .height) ?? defaults.height
        layout = LayoutMode(
            rawValue: try c.decodeIfPresent(String.self, forKey: .layout) ?? ""
        ) ?? defaults.layout
        spacing = try c.decodeIfPresent(Double.self, forKey: .spacing) ?? defaults.spacing
        itemSpacing = try c.decodeIfPresent(Double.self, forKey: .itemSpacing) ?? defaults.itemSpacing
        padding = try c.decodeIfPresent(Double.self, forKey: .padding) ?? defaults.padding
        background = BackgroundStyle(
            rawValue: try c.decodeIfPresent(String.self, forKey: .background) ?? ""
        ) ?? defaults.background
        adaptiveExport = try c.decodeIfPresent(Bool.self, forKey: .adaptiveExport) ?? defaults.adaptiveExport
        includePreview = try c.decodeIfPresent(Bool.self, forKey: .includePreview) ?? defaults.includePreview
    }
}

// MARK: - Проект

struct GlassProject: Codable, Equatable {
    var name: String = "Новый проект"
    var canvas: CanvasSettings = CanvasSettings()
    var elements: [GlassElement] = []

    init() {}

    init(name: String, canvas: CanvasSettings = CanvasSettings(), elements: [GlassElement]) {
        self.name = name
        self.canvas = canvas
        self.elements = elements
    }

    private enum CodingKeys: String, CodingKey {
        case name, canvas, elements
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Проект"
        canvas = try c.decodeIfPresent(CanvasSettings.self, forKey: .canvas) ?? CanvasSettings()
        elements = try c.decodeIfPresent([GlassElement].self, forKey: .elements) ?? []

        // Если позиции не заданы, раскладываем элементы в ряд,
        // чтобы они не наложились друг на друга в свободном режиме.
        if elements.count > 1,
           elements.allSatisfy({ $0.position == CGPoint(x: 0.5, y: 0.5) }) {
            let step = 1.0 / Double(elements.count + 1)
            for i in elements.indices {
                elements[i].position = CGPoint(x: step * Double(i + 1), y: 0.5)
            }
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(canvas, forKey: .canvas)
        try c.encode(elements, forKey: .elements)
    }

    static var demo: GlassProject {
        var play = GlassElement(
            title: "Играть",
            icon: "play.fill",
            type: .button,
            group: 1,
            position: CGPoint(x: 0.42, y: 0.68)
        )
        play.animation.useUnion = true

        var share = GlassElement(
            title: "Поделиться",
            icon: "square.and.arrow.up",
            type: .button,
            tint: .green,
            group: 1,
            position: CGPoint(x: 0.58, y: 0.68)
        )
        share.animation.useUnion = true

        var settings = GlassElement(
            title: "",
            icon: "gearshape.fill",
            type: .button,
            shapeKind: .circle,
            position: CGPoint(x: 0.92, y: 0.12)
        )
        settings.animation.transition = .materialize

        var toggle = GlassElement(type: .toggle, position: CGPoint(x: 0.16, y: 0.22))
        toggle.title = "Автосохранение"
        toggle.icon = "externaldrive.fill"
        toggle.isOn = true
        toggle.tint = .green

        var volume = GlassElement(type: .slider, position: CGPoint(x: 0.17, y: 0.42))
        volume.title = "Громкость"
        volume.icon = "speaker.wave.2.fill"
        volume.value = 0.62
        volume.trackLength = 200
        volume.tint = .blue

        var brightness = GlassElement(type: .slider, position: CGPoint(x: 0.87, y: 0.46))
        brightness.title = "Яркость"
        brightness.icon = "sun.max.fill"
        brightness.sliderAxis = .vertical
        brightness.value = 0.4
        brightness.trackLength = 150
        brightness.tint = .orange

        var sort = GlassElement(type: .menu, position: CGPoint(x: 0.18, y: 0.84))
        sort.title = "Сортировка"
        sort.icon = "arrow.up.arrow.down"
        sort.menuItems = [
            MenuItem(title: "По имени", icon: "textformat.abc"),
            MenuItem(title: "По дате", icon: "calendar", children: [
                MenuItem(title: "Сначала новые", icon: "arrow.down"),
                MenuItem(title: "Сначала старые", icon: "arrow.up")
            ]),
            MenuItem(title: "По размеру", icon: "externaldrive")
        ]

        var stepper = GlassElement(type: .stepper, position: CGPoint(x: 0.52, y: 0.86))
        stepper.title = "Количество"
        stepper.icon = "number"
        stepper.stepValue = 3
        stepper.stepMin = 1
        stepper.stepMax = 12
        stepper.tint = .purple

        var lens = GlassElement(type: .lensGroup, position: CGPoint(x: 0.5, y: 0.1))
        lens.lensItems = LensItem.defaults
        lens.lensSelection = LensItem.defaults[1].id
        lens.lensVisibility = .press
        lens.lensShape = .circle

        return GlassProject(
            name: "Демо",
            canvas: CanvasSettings(),
            elements: [
                settings, toggle, volume, brightness, play, share, sort, stepper, lens
            ]
        )
    }

    /// Полный пример JSON для `--schema`: по одному элементу каждого типа.
    static var schemaSample: GlassProject {
        var toggle = GlassElement(type: .toggle, position: CGPoint(x: 0.25, y: 0.25))
        toggle.title = "Автосохранение"

        var slider = GlassElement(type: .slider, position: CGPoint(x: 0.5, y: 0.5))
        slider.title = "Громкость"
        slider.sliderAxis = .horizontal

        var vertical = GlassElement(type: .slider, position: CGPoint(x: 0.8, y: 0.5))
        vertical.title = "Яркость"
        vertical.sliderAxis = .vertical

        var menu = GlassElement(type: .menu, position: CGPoint(x: 0.25, y: 0.75))
        menu.title = "Меню"

        var stepper = GlassElement(type: .stepper, position: CGPoint(x: 0.6, y: 0.75))
        stepper.title = "Количество"

        var button = GlassElement(
            title: "Играть",
            icon: "play.fill",
            type: .button,
            group: 1,
            position: CGPoint(x: 0.5, y: 0.92)
        )
        button.animation.useUnion = true

        var lens = GlassElement(type: .lensGroup, position: CGPoint(x: 0.75, y: 0.12))
        lens.lensItems = LensItem.defaults
        lens.lensSelection = LensItem.defaults[2].id
        lens.lensVisibility = .always
        lens.lensShape = .capsule

        return GlassProject(
            name: "Все элементы",
            canvas: CanvasSettings(),
            elements: [toggle, slider, vertical, menu, stepper, button, lens]
        )
    }
}

/// Форматирование чисел для генератора и модели.
enum CodeFormat {
    static func number(_ value: Double) -> String {
        guard value.isFinite else { return "0" }
        let rounded = (value * 100).rounded() / 100
        if abs(rounded) < 0.0001 { return "0" }
        if abs(rounded - rounded.rounded()) < 0.0001 {
            return String(Int(rounded.rounded()))
        }
        var text = String(format: "%.2f", rounded)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }
}
