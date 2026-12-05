import SwiftUI

// MARK: - Шаблоны

/// Готовые наборы элементов. Позиции заданы в процентах от холста,
/// поэтому шаблон автоматически подстраивается под любой размер превью
/// и под экспортированный GeometryReader.
enum TemplateKind: String, CaseIterable, Identifiable, Codable {
    case player
    case toolbar
    case dialog
    case dock
    case profile
    case media

    var id: String { rawValue }

    var title: String {
        switch self {
        case .player: return "Плеер"
        case .toolbar: return "Тулбар"
        case .dialog: return "Диалог"
        case .dock: return "Док"
        case .profile: return "Профиль"
        case .media: return "Медиа"
        }
    }

    var canvasSize: CGSize {
        switch self {
        case .player: return CGSize(width: 1000, height: 640)
        case .toolbar: return CGSize(width: 1000, height: 600)
        case .dialog: return CGSize(width: 600, height: 400)
        case .dock: return CGSize(width: 1000, height: 600)
        case .profile: return CGSize(width: 800, height: 600)
        case .media: return CGSize(width: 1200, height: 675)
        }
    }

    /// Применяет шаблон к копии проекта: элементы и размер холста
    /// заменяются, настройки экспорта сохраняются.
    func apply(to project: GlassProject) -> GlassProject {
        var canvas = project.canvas
        canvas.width = canvasSize.width
        canvas.height = canvasSize.height
        canvas.layout = .free

        var result = GlassProject(name: title, canvas: canvas, elements: makeElements())
        LayoutEngine.fitToCanvas(&result)
        return result
    }

    func makeElements() -> [GlassElement] {
        let items: [GlassElement]

        switch self {
        case .player:
            items = [
                circle("xmark", tint: .gray, x: 0.06, y: 0.12),
                circle("gearshape.fill", tint: .gray, x: 0.94, y: 0.12),
                circle("backward.fill", tint: .gray, x: 0.395, y: 0.70, group: 1),
                button("Играть", icon: "play.fill", tint: .blue, x: 0.5, y: 0.70,
                       fontSize: 17, paddingH: 24, paddingV: 14, group: 1),
                circle("forward.fill", tint: .gray, x: 0.605, y: 0.70, group: 1),
                circle("square.and.arrow.up", tint: .green, x: 0.94, y: 0.88)
            ]

        case .toolbar:
            items = [
                circle("house.fill", tint: .gray, x: 0.352, y: 0.88, group: 1),
                circle("magnifyingglass", tint: .gray, x: 0.426, y: 0.88, group: 1),
                circle("plus", tint: .blue, x: 0.5, y: 0.88, group: 1),
                circle("heart.fill", tint: .pink, x: 0.574, y: 0.88, group: 1),
                circle("person.fill", tint: .gray, x: 0.648, y: 0.88, group: 1)
            ]

        case .dialog:
            items = [
                button("Отмена", icon: "xmark", tint: .gray, variant: .clear,
                       x: 0.38, y: 0.66, kind: .custom, group: 2),
                button("Сохранить", icon: "checkmark", tint: .blue,
                       x: 0.62, y: 0.66, kind: .custom, group: 2),
                circle("xmark", tint: .gray, x: 0.92, y: 0.1)
            ]

        case .dock:
            items = [
                circle("house.fill", tint: .gray, x: 0.3425, y: 0.88, group: 1),
                circle("magnifyingglass", tint: .gray, x: 0.4055, y: 0.88, group: 1),
                circle("plus", tint: .blue, x: 0.4685, y: 0.88, group: 1),
                circle("heart.fill", tint: .pink, x: 0.5315, y: 0.88, group: 1),
                circle("person.fill", tint: .gray, x: 0.5945, y: 0.88, group: 1),
                circle("gearshape.fill", tint: .gray, x: 0.6575, y: 0.88, group: 1)
            ]

        case .profile:
            items = [
                button("Подписаться", icon: "person.badge.plus", tint: .blue,
                       x: 0.397, y: 0.64, kind: .custom, group: 3),
                button("Сообщение", icon: "message.fill", tint: .green,
                       x: 0.603, y: 0.64, kind: .custom, group: 3),
                circle("square.and.arrow.up", tint: .gray, x: 0.9, y: 0.1)
            ]

        case .media:
            items = [
                circle("xmark", tint: .gray, x: 0.06, y: 0.12),
                circle("airplayvideo", tint: .gray, x: 0.94, y: 0.12),
                circle("backward.fill", tint: .gray, x: 0.405, y: 0.8, group: 4),
                button("Смотреть", icon: "play.fill", tint: .blue,
                       x: 0.5, y: 0.8, fontSize: 17, paddingH: 24, paddingV: 14, group: 4),
                circle("forward.fill", tint: .gray, x: 0.595, y: 0.8, group: 4),
                circle("speaker.wave.2.fill", tint: .gray, x: 0.94, y: 0.82)
            ]
        }

        // В группах стекло удобнее объединять явно, а не надеяться
        // только на distance-based слияние контейнера.
        return items.map { item in
            var copy = item
            if copy.group > 0 { copy.animation.useUnion = true }
            return copy
        }
    }

    // MARK: Конструкторы

    private func circle(
        _ icon: String,
        tint: RGBAColor,
        x: Double,
        y: Double,
        group: Int = 0
    ) -> GlassElement {
        GlassElement(
            title: "",
            icon: icon,
            type: .button,
            tint: tint,
            useTint: true,
            fontSize: 17,
            kind: .custom,
            shapeKind: .circle,
            paddingH: 14,
            paddingV: 14,
            variant: .regular,
            group: group,
            groupAlignment: .center,
            position: CGPoint(x: x, y: y)
        )
    }

    private func button(
        _ title: String,
        icon: String,
        tint: RGBAColor,
        variant: GlassElement.GlassVariant = .regular,
        x: Double,
        y: Double,
        fontSize: Double = 15,
        paddingH: Double = 22,
        paddingV: Double = 11,
        kind: GlassElement.ButtonKind = .custom,
        group: Int = 0
    ) -> GlassElement {
        GlassElement(
            title: title,
            icon: icon,
            type: .button,
            tint: tint,
            useTint: true,
            fontSize: fontSize,
            kind: kind,
            shapeKind: .capsule,
            paddingH: paddingH,
            paddingV: paddingV,
            variant: variant,
            group: group,
            groupAlignment: .center,
            position: CGPoint(x: x, y: y)
        )
    }
}

// MARK: - Автоподгон

enum LayoutEngine {
    /// Автоподгон: сохраняет взаимное расположение элементов.
    /// Композиция только сдвигается/уменьшается, если выходит за поля, —
    /// растягивать её на весь холст нельзя, иначе компактные группы
    /// (тулбар, док) разъезжаются по краям.
    static func fitToCanvas(_ project: inout GlassProject) {
        guard !project.elements.isEmpty else { return }

        let width = max(project.canvas.width, 1)
        let height = max(project.canvas.height, 1)
        let marginX = min(0.45, max(0.02, project.canvas.padding / width))
        let marginY = min(0.45, max(0.02, project.canvas.padding / height))

        let sizes = project.elements.map(\.estimatedSize)
        let halfX = sizes.map { $0.width / width / 2 }
        let halfY = sizes.map { $0.height / height / 2 }

        let fittedX = fitAxis(
            values: project.elements.map { $0.position.x },
            halfSizes: halfX,
            margin: marginX
        )
        let fittedY = fitAxis(
            values: project.elements.map { $0.position.y },
            halfSizes: halfY,
            margin: marginY
        )

        for i in project.elements.indices {
            project.elements[i].position = CGPoint(
                x: min(max(fittedX[i], 0.005), 0.995),
                y: min(max(fittedY[i], 0.005), 0.995)
            )
        }
    }

    private static func fitAxis(
        values: [Double],
        halfSizes: [Double],
        margin: Double
    ) -> [Double] {
        guard !values.isEmpty else { return values }

        let mins = zip(values, halfSizes).map { $0.0 - $0.1 }
        let maxs = zip(values, halfSizes).map { $0.0 + $0.1 }
        let minValue = mins.min() ?? 0
        let maxValue = maxs.max() ?? 1

        let available = max(0.01, 1 - margin * 2)
        let extent = maxValue - minValue
        let scale = extent > available ? available / extent : 1
        let center = (minValue + maxValue) / 2

        var scaled = values.map { center + ($0 - center) * scale }
        let scaledHalf = halfSizes.map { $0 * scale }

        // Если композиция целиком вылезла за пределы — сдвигаем её.
        // Если же за пределы выходит один элемент (например, угловая кнопка),
        // двигать весь макет не нужно: ниже прижмём только его.
        let scaledMins = zip(scaled, scaledHalf).map { $0.0 - $0.1 }
        let scaledMaxs = zip(scaled, scaledHalf).map { $0.0 + $0.1 }
        let scaledMin = scaledMins.min() ?? 0
        let scaledMax = scaledMaxs.max() ?? 1

        if scale < 1 || scaledMax < margin || scaledMin > 1 - margin {
            if scaledMin < margin {
                let shift = margin - scaledMin
                scaled = scaled.map { $0 + shift }
            } else if scaledMax > 1 - margin {
                let shift = (1 - margin) - scaledMax
                scaled = scaled.map { $0 + shift }
            }
        }

        // Если отдельный элемент всё ещё шире доступной области — прижимаем его.
        return zip(scaled, scaledHalf).map { pair in
            let value = pair.0
            let half = pair.1
            let lower = margin + half
            let upper = 1 - margin - half
            if lower > upper { return 0.5 }
            return min(max(value, lower), upper)
        }
    }

    /// Выравнивает ширину подписей внутри одной группы (для режима «Стопка»).
    /// Полезно, когда подписи разной длины и «пилюли» выглядят рвано.
    static func equalizeGroupWidths(_ elements: inout [GlassElement]) {
        let groupIDs = Set(elements.map(\.group)).filter { $0 > 0 }

        for group in groupIDs {
            let indices = elements.indices.filter { elements[$0].group == group }
            guard indices.count > 1 else { continue }

            let maxLabel = indices.map { elements[$0].labelWidth }.max() ?? 0
            for i in indices where elements[i].type == .button && elements[i].shapeKind != .circle {
                let extra = maxLabel - elements[i].labelWidth
                elements[i].paddingH = max(elements[i].paddingH, elements[i].paddingH + extra / 2)
            }
        }
    }
}
