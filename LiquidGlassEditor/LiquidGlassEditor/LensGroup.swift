import SwiftUI

// MARK: - Данные линзы

/// Пункт группы с общей стеклянной линзой.
/// `id` — стабильная строка, чтобы её было удобно писать в JSON и в
/// сгенерированный Swift-код.
struct LensItem: Identifiable, Hashable, Codable {
    var id: String
    var icon: String
    var title: String

    init(id: String, icon: String, title: String) {
        self.id = id
        self.icon = icon
        self.title = title
    }

    static let defaults: [LensItem] = [
        LensItem(id: "sidebar", icon: "sidebar.left", title: "Навигатор"),
        LensItem(id: "list", icon: "list.bullet", title: "Список"),
        LensItem(id: "sparkles", icon: "sparkles", title: "Помощник"),
        LensItem(id: "play", icon: "play.fill", title: "Запуск"),
        LensItem(id: "stop", icon: "stop.fill", title: "Стоп")
    ]
}

/// Когда показывать стеклянную линзу.
enum LensVisibility: String, CaseIterable, Identifiable, Codable {
    case press
    case always

    var id: String { rawValue }

    var title: String {
        switch self {
        case .press: return "При нажатии"
        case .always: return "Всегда"
        }
    }

    var code: String {
        switch self {
        case .press: return ".press"
        case .always: return ".always"
        }
    }
}

/// Форма линзы.
enum LensShape: String, CaseIterable, Identifiable, Codable {
    case circle
    case capsule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .circle: return "Круг"
        case .capsule: return "Капсула"
        }
    }

    var code: String {
        switch self {
        case .circle: return ".circle"
        case .capsule: return ".capsule"
        }
    }
}

// MARK: - Компонент

/// Группа кнопок с общей стеклянной линзой в духе тулбара Xcode.
///
/// В покое выбранный пункт подчёркнут кружком из `Material`. При нажатии
/// из центра вырастает круглая `Clear`-линза: она следует за курсором,
/// мягко примагничивается к пунктам и показывает уменьшенную копию
/// содержимого — то есть работает как настоящая лупа.
struct GlassLensGroup: View {
    var items: [LensItem]
    @Binding var selection: String
    var visibility: LensVisibility = .press
    var shape: LensShape = .circle
    var itemWidth: CGFloat = 42
    var height: CGFloat = 34
    var useGlass: Bool = true
    /// Масштаб содержимого под линзой. 1.0 — без искажения,
    /// меньше 1.0 — уменьшение (zoom-out), больше 1.0 — увеличение.
    var zoom: CGFloat = 0.86
    var showTitles: Bool = false
    /// Счётчик для автодемонстрации: каждое изменение запускает проход линзы.
    var demoTrigger: Int = 0
    /// Вызывается при клике по пункту.
    var onSelect: ((LensItem) -> Void)? = nil

    @State private var pressing = false
    @State private var dragIndex = 0
    @State private var lensCenter: CGFloat?

    private var selectedIndex: Int {
        items.firstIndex { $0.id == selection } ?? 0
    }

    private var lensIndex: Int {
        pressing ? dragIndex : selectedIndex
    }

    private var lensVisible: Bool {
        visibility == .always || pressing
    }

    /// Линза всегда помещается внутри полосы с отступом 3 pt:
    /// она не вылезает за границы и не задевает кромку.
    private var lensWidth: CGFloat {
        shape == .circle ? max(16, height - 6) : max(20, itemWidth - 10)
    }

    private var lensHeight: CGFloat {
        shape == .circle ? max(16, height - 6) : max(18, height - 8)
    }

    private var selectionDiameter: CGFloat {
        max(14, height - 8)
    }

    private var totalWidth: CGFloat {
        itemWidth * CGFloat(items.count)
    }

    /// Центр пункта: к нему примагничивается линза.
    private func slotCenter(_ index: Int) -> CGFloat {
        CGFloat(index) * itemWidth + itemWidth / 2
    }

    /// Центр линзы: примагничен к центру пункта и плавно перетекает
    /// между пунктами пружиной, а не перескакивает рывком.
    private var lensCenterX: CGFloat {
        lensCenter ?? slotCenter(lensIndex)
    }

    private var lensX: CGFloat {
        lensCenterX - lensWidth / 2
    }

    private var lensY: CGFloat {
        (height - lensHeight) / 2
    }

    private var anyLensShape: AnyShape {
        shape == .circle ? AnyShape(Circle()) : AnyShape(Capsule())
    }

    @Namespace private var lensNamespace

    var body: some View {
        if items.isEmpty {
            EmptyView()
        } else {
            GlassEffectContainer(spacing: 0) {
                content
            }
        }
    }

    private var content: some View {
        ZStack(alignment: .topLeading) {
            groupBase

            if lensVisible {
                lensLayer
                    .offset(x: lensX, y: lensY)
                    .allowsHitTesting(false)
                    .glassEffectID("lens", in: lensNamespace)
                    .glassEffectTransition(.materialize)
            }
        }
        .frame(width: totalWidth, height: height, alignment: .topLeading)
        .animation(.snappy(duration: 0.17), value: pressing)
        .animation(.snappy(duration: 0.19), value: selectedIndex)
        .task(id: demoTrigger) {
            guard demoTrigger > 0 else { return }
            withAnimation {
                pressing = true
            }
            for index in items.indices {
                dragIndex = index
                withAnimation(.interactiveSpring(response: 0.30, dampingFraction: 0.80)) {
                    lensCenter = slotCenter(index)
                }
                try? await Task.sleep(for: .milliseconds(420))
            }
            withAnimation {
                lensCenter = nil
                pressing = false
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !pressing {
                        pressing = true
                        dragIndex = selectedIndex
                        lensCenter = slotCenter(selectedIndex)
                    }
                    let next = index(at: value.location.x)
                    guard next != dragIndex else { return }
                    dragIndex = next
                    withAnimation(.interactiveSpring(response: 0.30, dampingFraction: 0.80)) {
                        lensCenter = slotCenter(next)
                    }
                }
                .onEnded { value in
                    // Клик по кнопке уже вызывает onSelect. Здесь только
                    // фиксируем выбор после перетаскивания, иначе быстрый
                    // клик добавлял бы элемент дважды.
                    let index = index(at: value.location.x)
                    selection = items[index].id
                    dragIndex = index
                    lensCenter = nil
                    pressing = false
                }
        )
    }

    // MARK: Содержимое группы

    private var groupBase: some View {
        ZStack(alignment: .topLeading) {
            // Полоса без стеклянной плёнки: только лёгкая заливка и кромка,
            // чтобы фон не мутнел. Стекло остаётся у линзы и кружка выбора.
            Capsule()
                .fill(.white.opacity(0.045))
                .overlay {
                    Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 1)
                }
                .frame(width: totalWidth, height: height)

            // Вырезаем только иконки и кружок выбора. Сама полоса остаётся
            // под линзой, поэтому стекло не темнеет на пустом фоне.
            ZStack(alignment: .topLeading) {
                selectionCircle
                groupIcons
            }
            .mask {
                if lensVisible {
                    lensHoleMask
                } else {
                    Rectangle().fill(.white)
                }
            }
        }
        .frame(width: totalWidth, height: height)
    }

    /// Постоянный индикатор выбранного пункта: кружок из `Material`,
    /// как у выбранной кнопки в тулбаре Xcode.
    private var selectionCircle: some View {
        Circle()
            .fill(.thickMaterial)
            .overlay {
                Circle().fill(
                    LinearGradient(
                        colors: [.white.opacity(0.16), .white.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .blendMode(.plusLighter)
            }
            .overlay {
                Circle().strokeBorder(.white.opacity(0.16), lineWidth: 0.8)
            }
            .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
            .frame(width: selectionDiameter, height: selectionDiameter)
            .offset(
                x: CGFloat(selectedIndex) * itemWidth + (itemWidth - selectionDiameter) / 2,
                y: (height - selectionDiameter) / 2
            )
            .opacity(pressing ? 0 : 1)
            .animation(.snappy(duration: 0.10), value: pressing)
    }

    /// Только иконки, без стеклянной подложки. Используются и в группе,
    /// и в уменьшенной копии под линзой, чтобы стекло не мутнело.
    private var groupIcons: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                Button {
                    selection = item.id
                    onSelect?(item)
                } label: {
                    itemLabel(item)
                        .frame(width: itemWidth, height: height)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .help(item.title)
            }
        }
        .frame(width: totalWidth, height: height)
    }

    /// Маска с вырезом под линзу. even-odd: прямоугольник минус форма линзы.
    private var lensHoleMask: some View {
        Path { path in
            path.addRect(CGRect(x: 0, y: 0, width: totalWidth, height: height))

            // Вырез чуть больше линзы: стекло не должно «видеть»
            // оригинальную иконку за своей кромкой, иначе появляется
            // её размытый двойник.
            let margin: CGFloat = 6
            let rect = CGRect(
                x: lensX - margin,
                y: lensY - margin,
                width: lensWidth + margin * 2,
                height: lensHeight + margin * 2
            )
            switch shape {
            case .circle:
                path.addEllipse(in: rect)
            case .capsule:
                path.addRoundedRect(
                    in: rect,
                    cornerSize: CGSize(width: rect.height / 2, height: rect.height / 2)
                )
            }
        }
        .fill(.white, style: FillStyle(eoFill: true))
    }

    /// Линза в собственных координатах: стекло снизу, чёткое содержимое
    /// сверху. Так иконки и подписи не размываются стеклом.
    private var lensLayer: some View {
        ZStack(alignment: .topLeading) {
            lensGlass
            zoomedContent
                .accessibilityHidden(true)
        }
        .frame(width: lensWidth, height: lensHeight)
    }

    /// Уменьшенная копия группы, обрезанная по форме линзы.
    private var zoomedContent: some View {
        groupIcons
            .scaleEffect(
                zoom,
                anchor: UnitPoint(x: lensCenterX / max(totalWidth, 1), y: 0.5)
            )
            .frame(width: totalWidth, height: height)
            .offset(x: -lensX, y: -lensY)
            .frame(width: lensWidth, height: lensHeight, alignment: .topLeading)
            .clipShape(anyLensShape)
    }

    private func index(at x: CGFloat) -> Int {
        guard !items.isEmpty else { return 0 }
        let raw = Int(x / max(itemWidth, 1))
        return min(max(raw, 0), items.count - 1)
    }

    @ViewBuilder
    private func itemLabel(_ item: LensItem) -> some View {
        if showTitles {
            HStack(spacing: 5) {
                Image(systemName: item.icon)
                Text(item.title)
                    .lineLimit(1)
            }
            .font(.system(size: 12, weight: .medium))
        } else {
            Image(systemName: item.icon)
                .font(.system(size: 14, weight: .medium))
        }
    }

    // MARK: Стекло линзы

    private var lensGlass: some View {
        Group {
            if useGlass {
                anyLensShape
                    .fill(.clear)
                    .glassEffect(.clear.interactive(), in: anyLensShape)
            } else {
                anyLensShape
                    .fill(.ultraThinMaterial)
            }
        }
        .frame(width: lensWidth, height: lensHeight)
    }
}
