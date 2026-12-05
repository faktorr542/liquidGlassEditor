import SwiftUI

/// Генератор SwiftUI-кода. Единственное место, где проект превращается
/// в текст: превью и экспорт используют одни и те же правила геометрии.
struct CodeGenerator {
    var project: GlassProject
    var viewName: String = "GlassButtonsView"

    private var elements: [GlassElement] { project.elements }

    func generate() -> String {
        var lines: [String] = [
            "// Сгенерировано LiquidGlassEditor",
            "// Проект: \(commentSafe(project.name))",
            "",
            "import SwiftUI",
            "import Foundation",
            "",
            "struct \(identifier(viewName)): View {"
        ]

        let states = stateDeclarations()
        if !states.isEmpty {
            lines.append(contentsOf: states.map { "    \($0)" })
            lines.append("")
        }

        lines.append("    var body: some View {")
        lines.append(indent(bodyCode(), 8))
        lines.append("    }")
        lines.append("}")

        if elements.contains(where: { $0.type == .button && $0.kind == .custom }) {
            lines.append("")
            lines.append(pressStyleCode())
        }

        if elements.contains(where: { $0.type == .lensGroup }) {
            lines.append("")
            lines.append(lensGroupSupportCode())
        }

        if project.canvas.includePreview {
            lines.append("")
            lines.append(previewCode())
        }

        return lines.joined(separator: "\n")
    }

    // MARK: - Состояния

    private var hasAppearanceAnimation: Bool {
        elements.contains { $0.animation.appearOnStart }
    }

    private var hasGlassElements: Bool {
        elements.contains { $0.type == .button }
    }

    private func stateDeclarations() -> [String] {
        guard !elements.isEmpty else { return [] }

        var lines: [String] = []

        if hasGlassElements {
            lines.append("@Namespace private var glassNamespace")
        }

        for (index, element) in elements.enumerated() {
            if element.animation.appearOnStart {
                lines.append("@State private var show\(index) = false")
            }

            switch element.type {
            case .button:
                break
            case .toggle:
                lines.append("@State private var toggle\(index) = \(element.isOn ? "true" : "false")")
            case .slider:
                lines.append("@State private var slider\(index) = \(num(element.value))")
            case .menu:
                lines.append("@State private var menu\(index) = \"\(escape(element.menuSelection))\"")
            case .stepper:
                lines.append("@State private var stepper\(index) = \(num(element.stepValue))")
            case .lensGroup:
                let selected = element.lensSelection.isEmpty
                    ? (element.lensItems.first?.id ?? "")
                    : element.lensSelection
                lines.append("@State private var lens\(index) = \"\(escape(selected))\"")
            }
        }

        return lines
    }

    // MARK: - Корневое тело

    private func bodyCode() -> String {
        let content: String
        switch project.canvas.layout {
        case .free:
            content = freeBodyCode()
        case .stack:
            content = stackBodyCode()
        }
        guard !elements.isEmpty, hasAppearanceAnimation else { return content }
        return content + "\n" + onAppearCode()
    }

    private func onAppearCode() -> String {
        var lines: [String] = [".onAppear {"]
        for (index, element) in elements.enumerated() where element.animation.appearOnStart {
            let animation = element.animation.curve.code(duration: element.animation.duration)
            lines.append("    withAnimation(\(animation)) {")
            lines.append("        show\(index) = true")
            lines.append("    }")
        }
        lines.append("}")
        return lines.joined(separator: "\n")
    }

    private func freeBodyCode() -> String {
        guard !elements.isEmpty else { return "Color.clear" }

        var content: [String] = []
        content.append("GlassEffectContainer(spacing: \(num(project.canvas.spacing))) {")
        content.append("    ZStack {")

        for (index, element) in elements.enumerated() {
            var view = elementBlock(element, index: index)
                .appending("\n.position(x: proxy.size.width * \(num(element.position.x)), y: proxy.size.height * \(num(element.position.y)))")
            if element.animation.appearOnStart {
                view = "if show\(index) {\n\(indent(view, 4))\n}"
            }
            content.append(indent(view, 8))
        }

        content.append("    }")
        content.append("    .frame(width: proxy.size.width, height: proxy.size.height)")
        content.append("}")
        content.append(".frame(width: proxy.size.width, height: proxy.size.height)")

        var body = """
        GeometryReader { proxy in
        \(indent(content.joined(separator: "\n"), 4))
        }
        """

        if !project.canvas.adaptiveExport {
            body += "\n.frame(width: \(num(project.canvas.width)), height: \(num(project.canvas.height)))"
        }

        return body
    }

    private func stackBodyCode() -> String {
        guard !elements.isEmpty else { return "Color.clear" }

        var blocks: [String] = []
        var emittedGroups: Set<Int> = []

        for (index, element) in elements.enumerated() {
            if element.group > 0 {
                guard !emittedGroups.contains(element.group) else { continue }
                emittedGroups.insert(element.group)
                blocks.append(groupCode(for: element.group))
            } else {
                blocks.append(wrappedElementBlock(element, index: index))
            }
        }

        let inner = blocks.joined(separator: "\n\n")

        return """
        GlassEffectContainer(spacing: \(num(project.canvas.spacing))) {
            VStack(spacing: 24) {
        \(indent(inner, 8))
            }
            .padding(\(num(project.canvas.padding)))
        }
        """
    }

    // MARK: - Группы

    private func groupCode(for group: Int) -> String {
        let pairs = elements.enumerated().filter { $0.element.group == group }
        guard let first = pairs.first else { return "" }
        let main = first.element
        let sides = Array(pairs.dropFirst())
        let spacing = num(project.canvas.itemSpacing)
        let mainCode = wrappedElementBlock(main, index: first.offset)
        let sideCode = sides
            .map { wrappedElementBlock($0.element, index: $0.offset) }
            .joined(separator: "\n\n")
        let all = pairs
            .map { wrappedElementBlock($0.element, index: $0.offset) }
            .joined(separator: "\n\n")

        let layout: String

        switch main.groupAlignment {
        case .center:
            layout = """
            HStack(spacing: \(spacing)) {
            \(indent(all, 4))
            }
            """

        case .left:
            layout = """
            HStack(spacing: \(spacing)) {
                VStack(spacing: \(spacing)) {
            \(indent(sideCode, 8))
                }
            \(indent(mainCode, 4))
            }
            """

        case .right:
            layout = """
            HStack(spacing: \(spacing)) {
            \(indent(mainCode, 4))
                VStack(spacing: \(spacing)) {
            \(indent(sideCode, 8))
                }
            }
            """

        case .top:
            layout = """
            VStack(spacing: \(spacing)) {
                HStack(spacing: \(spacing)) {
            \(indent(sideCode, 8))
                }
            \(indent(mainCode, 4))
            }
            """

        case .bottom:
            layout = """
            VStack(spacing: \(spacing)) {
            \(indent(mainCode, 4))
                HStack(spacing: \(spacing)) {
            \(indent(sideCode, 8))
                }
            }
            """
        }

        return layout
    }

    // MARK: - Элемент

    private func wrappedElementBlock(_ element: GlassElement, index: Int) -> String {
        let block = elementBlock(element, index: index)
        guard element.animation.appearOnStart else { return block }
        return "if show\(index) {\n\(indent(block, 4))\n}"
    }

    private func elementBlock(_ element: GlassElement, index: Int) -> String {
        var code = elementViewCode(element, index: index)

        if element.type == .button {
            code += "\n.glassEffectID(\"glass\(index)\", in: glassNamespace)"
            code += "\n.glassEffectTransition(\(element.animation.transition.code))"
            if element.animation.useUnion && element.group > 0 {
                code += "\n.glassEffectUnion(id: \(element.group), namespace: glassNamespace)"
            }
        } else if element.animation.appearOnStart {
            code += "\n.transition(.scale(scale: 0.92).combined(with: .opacity))"
        }

        return code
    }

    private func elementViewCode(_ element: GlassElement, index: Int) -> String {
        switch element.type {
        case .button:
            return buttonCode(element)
        case .toggle:
            return toggleCode(element, index: index)
        case .slider:
            return sliderCode(element, index: index)
        case .menu:
            return menuCode(element, index: index)
        case .stepper:
            return stepperCode(element, index: index)
        case .lensGroup:
            return lensGroupCode(element, index: index)
        }
    }

    // MARK: Кнопка

    private func buttonCode(_ element: GlassElement) -> String {
        var lines: [String] = []
        lines.append("Button {")
        lines.append("    // действие")
        lines.append("} label: {")
        lines.append(indent(labelCode(element, fontSize: element.fontSize, weight: ".semibold"), 4))
        lines.append("}")

        switch element.kind {
        case .custom:
            lines.append(".buttonStyle(")
            lines.append(indent(pressStyleArguments(element), 4))
            lines.append(")")

        case .glass:
            lines.append(".buttonStyle(.glass)")

        case .prominent:
            lines.append(".buttonStyle(.glassProminent)")
            lines.append(".tint(\(colorCode(element.tint)))")
        }

        if element.kind != .custom && element.shadowRadius > 0 {
            let radius = element.shadowRadius
            lines.append(".shadow(color: .black.opacity(0.18), radius: \(num(radius)), y: \(num(radius * 0.5)))")
        }

        return lines.joined(separator: "\n")
    }

    private func pressStyleArguments(_ element: GlassElement) -> String {
        var arguments: [String] = []
        arguments.append("glass: \(glassCode(element)),")
        arguments.append("shape: AnyShape(\(shapeCode(element))),")

        if element.shapeKind == .circle {
            arguments.append("diameter: \(num(element.circleDiameter)),")
        } else {
            arguments.append("horizontalPadding: \(num(element.paddingH)),")
            arguments.append("verticalPadding: \(num(element.paddingV)),")
        }

        arguments.append("shadowRadius: \(num(element.shadowRadius)),")
        arguments.append("animatesPress: \(element.interactive ? "false" : "true")")

        return (["GlassPressStyle("] + arguments.map { "    " + $0 } + [")"]).joined(separator: "\n")
    }

    /// Стиль нажатия. Стекло наносится прямо на label, а не через
    /// `.background { Color.clear.glassEffect(...) }`: внутри
    /// `GlassEffectContainer` background-вариант теряет текст.
    private func pressStyleCode() -> String {
        """
        private struct GlassPressStyle: ButtonStyle {
            var glass: Glass
            var shape: AnyShape
            var horizontalPadding: CGFloat = 0
            var verticalPadding: CGFloat = 0
            var diameter: CGFloat?
            var shadowRadius: CGFloat = 0
            var animatesPress: Bool = true

            func makeBody(configuration: Configuration) -> some View {
                Group {
                    if let diameter {
                        configuration.label
                            .frame(width: diameter, height: diameter)
                    } else {
                        configuration.label
                            .padding(.horizontal, horizontalPadding)
                            .padding(.vertical, verticalPadding)
                    }
                }
                .glassEffect(glass, in: shape)
                .shadow(
                    color: .black.opacity(shadowRadius > 0 ? 0.18 : 0),
                    radius: shadowRadius,
                    y: shadowRadius * 0.5
                )
                .scaleEffect(animatesPress && configuration.isPressed ? 0.96 : 1)
                .opacity(animatesPress && configuration.isPressed ? 0.9 : 1)
                .animation(.snappy(duration: 0.15), value: configuration.isPressed)
            }
        }
        """
    }

    // MARK: Toggle

    private func toggleCode(_ element: GlassElement, index: Int) -> String {
        var lines: [String] = []
        lines.append("Toggle(isOn: $toggle\(index)) {")
        lines.append(indent(labelCode(element, fontSize: element.fontSize, weight: ".medium"), 4))
        lines.append("}")
        lines.append(".toggleStyle(.switch)")
        if element.useTint {
            lines.append(".tint(\(colorCode(element.tint)))")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Slider

    private func sliderCode(_ element: GlassElement, index: Int) -> String {
        var lines: [String] = []

        if element.sliderAxis == .horizontal {
            lines.append("VStack(alignment: .leading, spacing: 5) {")
            lines.append(indent(labelCode(element, fontSize: element.fontSize, weight: ".medium"), 4))
            lines.append("    Slider(value: $slider\(index), in: 0...1)")
            if element.useTint {
                lines.append("        .tint(\(colorCode(element.tint)))")
            }
            lines.append("}")
            lines.append(".frame(width: \(num(element.trackLength)))")
        } else {
            lines.append("VStack(spacing: 7) {")
            lines.append("    Slider(value: $slider\(index), in: 0...1)")
            if element.useTint {
                lines.append("        .tint(\(colorCode(element.tint)))")
            }
            lines.append("        .frame(width: \(num(element.trackLength)))")
            lines.append("        .rotationEffect(.degrees(-90))")
            lines.append("        .frame(width: 28, height: \(num(element.trackLength)))")
            lines.append(indent(labelCode(element, fontSize: element.fontSize, weight: ".medium"), 4))
            lines.append("}")
        }

        return lines.joined(separator: "\n")
    }

    // MARK: Menu

    private func menuCode(_ element: GlassElement, index: Int) -> String {
        var lines: [String] = []
        lines.append("Menu {")
        lines.append(contentsOf: menuItemsCode(
            element.menuItems,
            prefix: "",
            state: "menu\(index)",
            depth: 1
        ))
        lines.append("} label: {")
        lines.append(indent(menuLabelCode(element, index: index), 4))
        lines.append("}")
        lines.append(".menuStyle(.button)")
        lines.append(".buttonStyle(.glass)")
        if element.useTint {
            lines.append(".tint(\(colorCode(element.tint)))")
        }
        return lines.joined(separator: "\n")
    }

    private func menuLabelCode(_ element: GlassElement, index: Int) -> String {
        var lines: [String] = []
        lines.append("HStack(spacing: 8) {")
        if element.showIcon && !element.icon.isEmpty {
            lines.append("    Image(systemName: \"\(escape(element.icon))\")")
        }
        let fallback = element.title.isEmpty ? element.type.title : element.title
        lines.append("    Text(menu\(index).isEmpty ? \"\(escape(fallback))\" : menu\(index))")
        lines.append("}")
        lines.append(".font(.system(size: \(num(element.fontSize)), weight: .medium))")
        lines.append(".foregroundStyle(\(textColorCode(element)))")
        return lines.joined(separator: "\n")
    }

    private func menuItemsCode(
        _ items: [MenuItem],
        prefix: String,
        state: String,
        depth: Int
    ) -> [String] {
        let pad = String(repeating: "    ", count: depth)
        var lines: [String] = []

        for item in items {
            if item.children.isEmpty {
                lines.append("\(pad)Button {")
                lines.append("\(pad)    \(state) = \"\(escape(prefix + item.title))\"")
                lines.append("\(pad)} label: {")
                lines.append("\(pad)    \(menuItemLabelCode(item))")
                lines.append("\(pad)}")
            } else {
                lines.append("\(pad)Menu {")
                lines.append(contentsOf: menuItemsCode(
                    item.children,
                    prefix: prefix + item.title + " / ",
                    state: state,
                    depth: depth + 1
                ))
                lines.append("\(pad)} label: {")
                lines.append("\(pad)    \(menuItemLabelCode(item))")
                lines.append("\(pad)}")
            }
        }

        return lines
    }

    private func menuItemLabelCode(_ item: MenuItem) -> String {
        if item.icon.isEmpty {
            return "Text(\"\(escape(item.title))\")"
        }
        return "Label(\"\(escape(item.title))\", systemImage: \"\(escape(item.icon))\")"
    }

    // MARK: Stepper

    private func stepperCode(_ element: GlassElement, index: Int) -> String {
        let range = element.stepRange
        let step = max(element.stepIncrement, 0.01)
        var lines: [String] = []
        lines.append("Stepper(")
        lines.append("    value: $stepper\(index),")
        lines.append("    in: \(num(range.lowerBound))...\(num(range.upperBound)),")
        lines.append("    step: \(num(step))")
        lines.append(") {")
        lines.append(indent(stepperLabelCode(element, index: index), 4))
        lines.append("}")
        if element.useTint {
            lines.append(".tint(\(colorCode(element.tint)))")
        }
        return lines.joined(separator: "\n")
    }

    private func stepperLabelCode(_ element: GlassElement, index: Int) -> String {
        var lines: [String] = []
        lines.append("HStack(spacing: 8) {")
        if element.showIcon && !element.icon.isEmpty {
            lines.append("    Image(systemName: \"\(escape(element.icon))\")")
        }
        let title = escape(element.title)
        lines.append("    Text(\"\(title): \\(stepper\(index).formatted())\")")
        lines.append("}")
        lines.append(".font(.system(size: \(num(element.fontSize)), weight: .medium))")
        lines.append(".foregroundStyle(\(textColorCode(element)))")
        return lines.joined(separator: "\n")
    }

    // MARK: Группа с линзой

    private func lensGroupCode(_ element: GlassElement, index: Int) -> String {
        var lines: [String] = []
        lines.append("GlassLensGroup(")
        lines.append("    items: [")

        for item in element.lensItems {
            lines.append("        LensItem(")
            lines.append("            id: \"\(escape(item.id))\",")
            lines.append("            icon: \"\(escape(item.icon))\",")
            lines.append("            title: \"\(escape(item.title))\"")
            lines.append("        ),")
        }

        lines.append("    ],")
        lines.append("    selection: $lens\(index),")
        lines.append("    visibility: \(element.lensVisibility.code),")
        lines.append("    shape: \(element.lensShape.code),")
        lines.append("    itemWidth: \(num(element.lensItemWidth)),")
        lines.append("    height: \(num(element.lensHeight)),")
        lines.append("    useGlass: \(element.lensUseGlass ? "true" : "false"),")
        lines.append("    zoom: \(num(element.lensZoom)),")
        lines.append("    demoTrigger: \(element.lensDemoTrigger)")
        lines.append(")")

        return lines.joined(separator: "\n")
    }

    /// Самодостаточный компонент линзы для экспортированного файла.
    private func lensGroupSupportCode() -> String {
        """
        private struct LensItem: Identifiable, Hashable {
            let id: String
            let icon: String
            let title: String

            init(id: String, icon: String, title: String) {
                self.id = id
                self.icon = icon
                self.title = title
            }
        }

        private enum LensVisibility: String {
            case press
            case always
        }

        private enum LensShape: String {
            case circle
            case capsule
        }

        private struct GlassLensGroup: View {
            var items: [LensItem]
            @Binding var selection: String
            var visibility: LensVisibility = .press
            var shape: LensShape = .circle
            var itemWidth: CGFloat = 42
            var height: CGFloat = 34
            var useGlass: Bool = true
            var zoom: CGFloat = 0.86
            var demoTrigger: Int = 0

            @Namespace private var lensNamespace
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

            private func slotCenter(_ index: Int) -> CGFloat {
                CGFloat(index) * itemWidth + itemWidth / 2
            }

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
                            withAnimation(
                                .interactiveSpring(response: 0.30, dampingFraction: 0.80)
                            ) {
                                lensCenter = slotCenter(next)
                            }
                        }
                        .onEnded { value in
                            let index = index(at: value.location.x)
                            selection = items[index].id
                            dragIndex = index
                            lensCenter = nil
                            pressing = false
                        }
                )
            }

            private var groupBase: some View {
                ZStack(alignment: .topLeading) {
                    Capsule()
                        .fill(.white.opacity(0.045))
                        .overlay {
                            Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 1)
                        }
                        .frame(width: totalWidth, height: height)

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
                        x: CGFloat(selectedIndex) * itemWidth
                            + (itemWidth - selectionDiameter) / 2,
                        y: (height - selectionDiameter) / 2
                    )
                    .opacity(pressing ? 0 : 1)
                    .animation(.snappy(duration: 0.10), value: pressing)
            }

            private var groupIcons: some View {
                HStack(spacing: 0) {
                    ForEach(items) { item in
                        Button {
                            selection = item.id
                        } label: {
                            Image(systemName: item.icon)
                                .font(.system(size: 14, weight: .medium))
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

            private var lensHoleMask: some View {
                Path { path in
                    path.addRect(CGRect(x: 0, y: 0, width: totalWidth, height: height))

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

            private var lensLayer: some View {
                ZStack(alignment: .topLeading) {
                    lensGlass
                    zoomedContent
                }
                .frame(width: lensWidth, height: lensHeight)
            }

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
        """
    }

    // MARK: - Подпись

    private func labelCode(
        _ element: GlassElement,
        fontSize: Double,
        weight: String
    ) -> String {
        var lines: [String] = []
        lines.append("HStack(spacing: 8) {")
        if element.showIcon && !element.icon.isEmpty {
            lines.append("    Image(systemName: \"\(escape(element.icon))\")")
        }
        if !element.title.isEmpty {
            lines.append("    Text(\"\(escape(element.title))\")")
        }
        lines.append("}")
        lines.append(".font(.system(size: \(num(fontSize)), weight: \(weight)))")
        lines.append(".foregroundStyle(\(textColorCode(element)))")
        return lines.joined(separator: "\n")
    }

    private func textColorCode(_ element: GlassElement) -> String {
        switch element.labelTone {
        case .auto: return ".primary"
        case .light: return ".white"
        case .dark: return ".black"
        }
    }

    private func glassCode(_ element: GlassElement) -> String {
        var code = element.variant == .clear ? ".clear" : ".regular"
        if element.useTint {
            code += ".tint(\(colorCode(element.tint)))"
        }
        if element.interactive {
            code += ".interactive()"
        }
        return code
    }

    private func shapeCode(_ element: GlassElement) -> String {
        switch element.shapeKind {
        case .capsule: return "Capsule()"
        case .rounded: return "RoundedRectangle(cornerRadius: \(num(element.cornerRadius)))"
        case .circle: return "Circle()"
        }
    }

    // MARK: - Превью

    private func previewCode() -> String {
        """
        #Preview {
            ZStack {
                LinearGradient(
                    colors: [.indigo, .black],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                \(identifier(viewName))()
            }
            .frame(width: \(num(project.canvas.width)), height: \(num(project.canvas.height)))
        }
        """
    }

    // MARK: - Утилиты

    private func colorCode(_ color: RGBAColor) -> String {
        let r = clamp(color.red)
        let g = clamp(color.green)
        let b = clamp(color.blue)
        let a = clamp(color.alpha)

        if a >= 0.999 {
            return "Color(red: \(num(r)), green: \(num(g)), blue: \(num(b)))"
        }
        return "Color(red: \(num(r)), green: \(num(g)), blue: \(num(b)), opacity: \(num(a)))"
    }

    private func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }

    private func num(_ value: Double) -> String {
        CodeFormat.number(value)
    }

    private func commentSafe(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func escape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "\t", with: "\\t")
    }

    private func identifier(_ raw: String) -> String {
        let allowed = raw.map { ch -> Character in
            if ch.isLetter || ch.isNumber || ch == "_" { return ch }
            return "_"
        }
        var result = String(allowed)
        if result.isEmpty { result = "GlassButtonsView" }
        if let first = result.first, first.isNumber {
            result = "V" + result
        }
        return result
    }

    private func indent(_ text: String, _ spaces: Int) -> String {
        let pad = String(repeating: " ", count: spaces)
        return text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.isEmpty ? "" : pad + $0 }
            .joined(separator: "\n")
    }
}
