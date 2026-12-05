import SwiftUI
import AppKit

// MARK: - Модель кнопки

struct GlassButtonModel: Identifiable, Equatable {
    var id = UUID()
    var title: String = "Кнопка"
    var icon: String = "star.fill"
    var showIcon: Bool = true
    var kind: Kind = .custom
    var shapeKind: ShapeKind = .capsule
    var cornerRadius: Double = 16
    var fontSize: Double = 15
    var paddingH: Double = 22
    var paddingV: Double = 11
    var variant: Variant = .regular
    var useTint: Bool = true
    var tint: Color = .blue
    var interactive: Bool = true
    var group: Int = 0            // 0 — без группы, 1...4 — группы

    enum Kind: String, CaseIterable, Identifiable, Equatable {
        case custom = "Своя"
        case glass = ".glass"
        case prominent = ".glassProminent"
        var id: String { rawValue }
    }

    enum ShapeKind: String, CaseIterable, Identifiable, Equatable {
        case capsule = "Пилюля"
        case rounded = "Скругление"
        case circle = "Круг"
        var id: String { rawValue }
    }

    enum Variant: String, CaseIterable, Identifiable, Equatable {
        case regular = "Regular"
        case clear = "Clear"
        var id: String { rawValue }
    }

    var glass: Glass {
        var g: Glass = variant == .clear ? .clear : .regular
        if useTint { g = g.tint(tint) }
        if interactive { g = g.interactive() }
        return g
    }

    var shape: AnyShape {
        switch shapeKind {
        case .capsule: AnyShape(Capsule())
        case .rounded: AnyShape(RoundedRectangle(cornerRadius: cornerRadius))
        case .circle: AnyShape(Circle())
        }
    }
}

// MARK: - Главный экран

struct ContentView: View {
    @State private var buttons: [GlassButtonModel] = [
        GlassButtonModel(title: "Играть", icon: "play.fill", group: 1),
        GlassButtonModel(title: "Поделиться", icon: "square.and.arrow.up", group: 1),
        GlassButtonModel(title: "Настройки", icon: "gearshape.fill", group: 0)
    ]
    @State private var selectedID: UUID?
    @State private var containerSpacing: Double = 12
    @State private var copied = false

    var selectedIndex: Int? { buttons.firstIndex { $0.id == selectedID } }
    var groupIDs: [Int] { Set(buttons.map(\.group)).filter { $0 > 0 }.sorted() }

    var body: some View {
        HSplitView {
            sidebar
                .frame(minWidth: 200, idealWidth: 220, maxWidth: 260)
            editor
                .frame(minWidth: 300, idealWidth: 320, maxWidth: 360)
            VSplitView {
                preview
                    .frame(minHeight: 300)
                codePanel
                    .frame(minHeight: 200)
            }
            .frame(minWidth: 500)
        }
        .frame(minWidth: 1100, minHeight: 700)
        .onAppear {
            if selectedID == nil { selectedID = buttons.first?.id }
        }
    }

    // MARK: Список

    var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: $selectedID) {
                ForEach(buttons) { b in
                    HStack {
                        Image(systemName: b.icon.isEmpty ? "questionmark" : b.icon)
                            .frame(width: 20)
                        Text(b.title).lineLimit(1)
                        Spacer()
                        if b.group > 0 {
                            Text("G\(b.group)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.quaternary, in: Capsule())
                        }
                    }
                    .tag(b.id)
                }
                .onMove { buttons.move(fromOffsets: $0, toOffset: $1) }
            }

            HStack {
                Button { addButton() } label: { Image(systemName: "plus") }
                Button { duplicateSelected() } label: { Image(systemName: "plus.square.on.square") }
                    .disabled(selectedID == nil)
                Button { deleteSelected() } label: { Image(systemName: "trash") }
                    .disabled(selectedID == nil)
                Spacer()
            }
            .buttonStyle(.borderless)
            .padding(8)

            Divider()
            slider("Слияние групп", $containerSpacing, 0...60)
                .padding()
        }
    }

    func addButton() {
        let new = GlassButtonModel(title: "Новая", icon: "circle.fill")
        buttons.append(new)
        selectedID = new.id
    }

    func duplicateSelected() {
        guard let i = selectedIndex else { return }
        var copy = buttons[i]
        copy.id = UUID()
        buttons.insert(copy, at: i + 1)
        selectedID = copy.id
    }

    func deleteSelected() {
        guard let i = selectedIndex else { return }
        buttons.remove(at: i)
        selectedID = buttons.first?.id
    }

    // MARK: Редактор

    @ViewBuilder
    var editor: some View {
        if let i = selectedIndex {
            let model = buttons[i]
            let m = $buttons[i]

            Form {
                Section("Текст и иконка") {
                    TextField("Текст", text: m.title)
                    Toggle("Показать иконку", isOn: m.showIcon)
                    TextField("SF Symbol (имя иконки)", text: m.icon)
                }

                Section("Группа") {
                    Picker("Группа", selection: m.group) {
                        Text("Без группы").tag(0)
                        ForEach(1...4, id: \.self) { Text("Группа \($0)").tag($0) }
                    }
                }

                Section("Тип") {
                    Picker("Тип", selection: m.kind) {
                        ForEach(GlassButtonModel.Kind.allCases) { Text($0.rawValue).tag($0) }
                    }
                }

                if model.kind == .custom {
                    Section("Форма") {
                        Picker("Форма", selection: m.shapeKind) {
                            ForEach(GlassButtonModel.ShapeKind.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)

                        if model.shapeKind == .rounded {
                            slider("Радиус", m.cornerRadius, 0...60)
                        }
                    }
                }

                Section("Размер") {
                    slider("Шрифт", m.fontSize, 10...32)
                    if model.kind == .custom {
                        slider("Отступ по горизонтали", m.paddingH, 0...60)
                        slider("Отступ по вертикали", m.paddingV, 0...40)
                    }
                }

                Section("Стекло") {
                    if model.kind == .custom {
                        Picker("Вариант", selection: m.variant) {
                            ForEach(GlassButtonModel.Variant.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        Toggle("Оттенок", isOn: m.useTint)
                        Toggle("Интерактивность (реакция на наведение и нажатие)", isOn: m.interactive)
                    }
                    if model.kind == .prominent || (model.kind == .custom && model.useTint) {
                        ColorPicker("Цвет", selection: m.tint)
                    }
                }
            }
            .formStyle(.grouped)
        } else {
            Text("Выберите кнопку слева или добавьте новую")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(title): \(String(format: "%.0f", value.wrappedValue))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Slider(value: value, in: range)
        }
    }

    // MARK: Превью

    var preview: some View {
        ZStack {
            GradientBackground()
            ScrollView {
                VStack(spacing: 28) {
                    ForEach(buttons.filter { $0.group == 0 }) { m in
                        GlassButtonView(model: m)
                    }
                    ForEach(groupIDs, id: \.self) { g in
                        GlassEffectContainer(spacing: containerSpacing) {
                            HStack(spacing: 12) {
                                ForEach(buttons.filter { $0.group == g }) { m in
                                    GlassButtonView(model: m)
                                }
                            }
                        }
                    }
                }
                .padding(40)
                .frame(maxWidth: .infinity)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding([.horizontal, .top])
    }

    // MARK: Код

    var codePanel: some View {
        let code = generateCode()
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SwiftUI код").font(.headline)
                Spacer()
                Button(copied ? "Скопировано ✓" : "Скопировать код") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                    copied = true
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
            }

            ScrollView([.vertical, .horizontal]) {
                Text(code)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 8))
        }
        .padding()
        .onChange(of: buttons) { _, _ in copied = false }
    }

    func generateCode() -> String {
        var blocks: [String] = []

        for m in buttons.filter({ $0.group == 0 }) {
            blocks.append(buttonCode(m))
        }

        for g in groupIDs {
            let items = buttons.filter { $0.group == g }.map { buttonCode($0) }
            let inner = "HStack(spacing: 12) {\n" + indent(items.joined(separator: "\n"), 4) + "\n}"
            let container = "GlassEffectContainer(spacing: \(fmt(containerSpacing))) {\n" + indent(inner, 4) + "\n}"
            blocks.append(container)
        }

        let content = blocks.joined(separator: "\n\n")

        return """
        import SwiftUI

        struct GlassButtonsView: View {
            var body: some View {
                VStack(spacing: 24) {
        \(indent(content, 8))
                }
                .padding(40)
            }
        }
        """
    }

    func buttonCode(_ m: GlassButtonModel) -> String {
        var label: [String] = ["HStack(spacing: 8) {"]
        if m.showIcon && !m.icon.isEmpty {
            label.append("    Image(systemName: \"\(escape(m.icon))\")")
        }
        if !m.title.isEmpty {
            label.append("    Text(\"\(escape(m.title))\")")
        }
        label.append("}")
        label.append(".font(.system(size: \(fmt(m.fontSize)), weight: .semibold))")

        var suffix: [String] = []

        switch m.kind {
        case .custom:
            label.append(".padding(.horizontal, \(fmt(m.paddingH)))")
            label.append(".padding(.vertical, \(fmt(m.paddingV)))")
            if m.shapeKind == .circle {
                label.append(".aspectRatio(1, contentMode: .fit)")
            }
            var g = m.variant == .clear ? ".clear" : ".regular"
            if m.useTint { g += ".tint(\(colorCode(m.tint)))" }
            if m.interactive { g += ".interactive()" }
            label.append(".glassEffect(\(g), in: \(shapeCode(m)))")
            suffix.append(".buttonStyle(.plain)")

        case .glass:
            suffix.append(".buttonStyle(.glass)")

        case .prominent:
            suffix.append(".buttonStyle(.glassProminent)")
            suffix.append(".tint(\(colorCode(m.tint)))")
        }

        var out = ["Button {", "    // действие", "} label: {"]
        out += label.map { "    " + $0 }
        out.append("}")
        out += suffix
        return out.joined(separator: "\n")
    }

    func shapeCode(_ m: GlassButtonModel) -> String {
        switch m.shapeKind {
        case .capsule: return "Capsule()"
        case .rounded: return "RoundedRectangle(cornerRadius: \(fmt(m.cornerRadius)))"
        case .circle: return "Circle()"
        }
    }

    func colorCode(_ c: Color) -> String {
        let ns = NSColor(c).usingColorSpace(.sRGB) ?? NSColor.systemBlue
        return "Color(red: \(String(format: "%.2f", ns.redComponent)), green: \(String(format: "%.2f", ns.greenComponent)), blue: \(String(format: "%.2f", ns.blueComponent)))"
    }

    func fmt(_ v: Double) -> String { String(format: "%g", v) }

    func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "\"", with: "\\\"")
    }

    func indent(_ text: String, _ n: Int) -> String {
        let pad = String(repeating: " ", count: n)
        return text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.isEmpty ? "" : pad + $0 }
            .joined(separator: "\n")
    }
}

// MARK: - Отрисовка одной кнопки

struct GlassButtonView: View {
    let model: GlassButtonModel

    var body: some View {
        switch model.kind {
        case .custom:
            Button {} label: {
                label
                    .padding(.horizontal, model.paddingH)
                    .padding(.vertical, model.paddingV)
                    .aspectRatio(model.shapeKind == .circle ? 1 : nil, contentMode: .fit)
                    .glassEffect(model.glass, in: model.shape)
            }
            .buttonStyle(.plain)

        case .glass:
            Button {} label: { label }
                .buttonStyle(.glass)

        case .prominent:
            Button {} label: { label }
                .buttonStyle(.glassProminent)
                .tint(model.tint)
        }
    }

    private var label: some View {
        HStack(spacing: 8) {
            if model.showIcon && !model.icon.isEmpty {
                Image(systemName: model.icon)
            }
            if !model.title.isEmpty {
                Text(model.title)
            }
        }
        .font(.system(size: model.fontSize, weight: .semibold))
    }
}

// MARK: - Фон для превью

struct GradientBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [.indigo, .black],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
            Circle().fill(.blue).frame(width: 220).offset(x: -120, y: -80).blur(radius: 40)
            Circle().fill(.orange).frame(width: 260).offset(x: 130, y: 90).blur(radius: 40)
            Circle().fill(.green).frame(width: 160).offset(x: 110, y: -90).blur(radius: 30)
        }
    }
}


