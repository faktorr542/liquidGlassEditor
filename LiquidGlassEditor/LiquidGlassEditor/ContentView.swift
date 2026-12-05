import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Главный экран

struct ContentView: View {
    @State private var project: GlassProject = .demo
    @State private var selectedID: UUID?
    @State private var copied = false
    @State private var statusMessage: String?
    @State private var documentURL: URL?
    @State private var demoRequest = 0
    @State private var quickAddSelection = "button"

    private let quickAddItems: [LensItem] = [
        LensItem(id: "button", icon: "capsule", title: "Кнопка"),
        LensItem(id: "toggle", icon: "switch.2", title: "Переключатель"),
        LensItem(id: "slider", icon: "slider.horizontal.3", title: "Фейдер"),
        LensItem(id: "menu", icon: "filemenu.and.selection", title: "Меню"),
        LensItem(id: "stepper", icon: "plus.forwardslash.minus", title: "Stepper"),
        LensItem(id: "lensGroup", icon: "circle.hexagongrid.fill", title: "Линза")
    ]

    private let layoutLensItems: [LensItem] = [
        LensItem(id: "stack", icon: "square.stack.3d.up", title: "Стопка"),
        LensItem(id: "free", icon: "hand.draw", title: "Свободно")
    ]

    private var selectedIndex: Int? {
        project.elements.firstIndex { $0.id == selectedID }
    }

    private var selectedBinding: Binding<GlassElement>? {
        guard let index = selectedIndex else { return nil }
        return $project.elements[index]
    }

    private var generatedCode: String {
        CodeGenerator(project: project, viewName: "GlassElementsView").generate()
    }

    var body: some View {
        HSplitView {
            sidebar
                .frame(minWidth: 210, idealWidth: 240, maxWidth: 280)
                .panelCard()
                .padding(6)

            inspector
                .frame(minWidth: 300, idealWidth: 330, maxWidth: 380)
                .panelCard()
                .padding(6)

            VSplitView {
                preview
                    .frame(minHeight: 300)
                    .panelCard()
                    .padding(6)
                codePanel
                    // Длинный сгенерированный код иначе забирает
                    // половину окна у превью.
                    .frame(minHeight: 160, idealHeight: 220, maxHeight: 320)
                    .panelCard()
                    .padding(6)
            }
            // idealWidth не даёт длинной строке кода раздуть окно
            // при первом запуске: без него окно растягивается под Text.
            .frame(minWidth: 420, idealWidth: 620)
        }
        .frame(minWidth: 980, minHeight: 640)
        .navigationTitle(project.name)
        .toolbar { toolbarContent }
        .onAppear {
            if selectedID == nil { selectedID = project.elements.first?.id }
        }
        .onChange(of: project) { _, _ in copied = false }
    }

    // MARK: - Панель инструментов

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                newProject()
            } label: {
                Label("Новый", systemImage: "doc.badge.plus")
            }
            .help("Новый проект (⌘N)")
            .keyboardShortcut("n", modifiers: .command)

            Button {
                openProject()
            } label: {
                Label("Открыть", systemImage: "folder")
            }
            .help("Открыть проект (⌘O)")
            .keyboardShortcut("o", modifiers: .command)

            Button {
                saveProject()
            } label: {
                Label("Сохранить", systemImage: "square.and.arrow.down")
            }
            .help("Сохранить проект (⌘S)")
            .keyboardShortcut("s", modifiers: .command)

            Button {
                exportSwiftFile()
            } label: {
                Label("Экспорт", systemImage: "square.and.arrow.up")
            }
            .help("Сохранить сгенерированный Swift-файл")
        }
    }

    // MARK: - Список элементов

    private var sidebar: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                sectionTitle("Быстрое добавление")
                GlassLensGroup(
                    items: quickAddItems,
                    selection: $quickAddSelection,
                    visibility: .press,
                    shape: .circle,
                    itemWidth: 32,
                    height: 28,
                    useGlass: true,
                    zoom: 0.9
                ) { item in
                    addQuickElement(item.id)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 4)

            List(selection: $selectedID) {
                ForEach($project.elements) { $element in
                    HStack(spacing: 8) {
                        Image(systemName: rowIcon(element))
                            .frame(width: 20)
                        Text(element.displayTitle)
                            .lineLimit(1)
                        Spacer()
                        if element.group > 0 {
                            Text("G\(element.group)")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(.quaternary, in: Capsule())
                        }
                    }
                    .tag(element.id)
                }
                .onMove { project.elements.move(fromOffsets: $0, toOffset: $1) }
            }
            .frame(minHeight: 130, maxHeight: 260)
            .scrollContentBackground(.hidden)
            .onDeleteCommand { deleteSelected() }

            HStack(spacing: 10) {
                Menu {
                    Button("Кнопка") { addElement(.button) }
                    Button("Переключатель") { addElement(.toggle) }
                    Divider()
                    Button("Фейдер ↔") { addElement(.slider, axis: .horizontal) }
                    Button("Фейдер ↕") { addElement(.slider, axis: .vertical) }
                    Divider()
                    Button("Меню") { addElement(.menu) }
                    Button("Stepper") { addElement(.stepper) }
                    Divider()
                    Button("Стеклянная линза") { addElement(.lensGroup) }
                } label: {
                    Image(systemName: "plus")
                }
                .menuStyle(.button)
                .buttonStyle(.borderless)
                .fixedSize()
                .help("Добавить элемент")

                Button { duplicateSelected() } label: { Image(systemName: "plus.square.on.square") }
                    .disabled(selectedID == nil)
                    .help("Дублировать")
                Button { deleteSelected() } label: { Image(systemName: "trash") }
                    .disabled(selectedID == nil)
                    .help("Удалить")
                Spacer()
            }
            .buttonStyle(.borderless)
            .padding(8)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    nameSection
                    layoutSection
                    templateSection
                    canvasSection
                    spacingSection
                    backgroundSection
                    exportSection
                }
                .padding(12)
            }
            .scrollIndicators(.visible)
        }
    }

    private func rowIcon(_ element: GlassElement) -> String {
        if element.showIcon && !element.icon.isEmpty { return element.icon }
        return element.type.listIcon
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionTitle("Проект")
            TextField("Название", text: $project.name)
                .textFieldStyle(.roundedBorder)
        }
    }

    private var layoutSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Раскладка")

            GlassLensGroup(
                items: layoutLensItems,
                selection: layoutLensBinding,
                visibility: .always,
                shape: .circle,
                itemWidth: 32,
                height: 28,
                useGlass: true,
                zoom: 0.9
            )

            if project.canvas.layout == .free {
                Text("Кнопки тянутся за тело, нативные контролы — за маркер после выбора.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("Элементы выстраиваются группами в стопку.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var templateSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Шаблоны")
            Menu {
                ForEach(TemplateKind.allCases) { kind in
                    Button(kind.title) { applyTemplate(kind) }
                }
            } label: {
                Label("Новый из шаблона", systemImage: "square.grid.2x2")
                    .frame(maxWidth: .infinity)
            }
            .menuStyle(.button)
            .buttonStyle(.bordered)

            Button {
                LayoutEngine.fitToCanvas(&project)
                LayoutEngine.equalizeGroupWidths(&project.elements)
                statusMessage = "Композиция подогнана под холст"
            } label: {
                Label("Подогнать под холст", systemImage: "arrow.down.right.and.arrow.up.left")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    private var canvasSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                sectionTitle("Холст")
                Spacer()
                Menu {
                    Button("Mac — 1000 × 640") { setCanvasSize(1000, 640) }
                    Button("iPhone — 393 × 852") { setCanvasSize(393, 852) }
                    Button("iPad — 820 × 1180") { setCanvasSize(820, 1180) }
                    Button("Квадрат — 800 × 800") { setCanvasSize(800, 800) }
                } label: {
                    Image(systemName: "rectangle.arrowtriangle.2.inward")
                }
                .menuStyle(.button)
                .buttonStyle(.borderless)
                .fixedSize()
                .help("Пресеты размера")
            }
            slider("Ширина", $project.canvas.width, 320...1600)
            slider("Высота", $project.canvas.height, 240...1200)
        }
    }

    private var spacingSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Стекло")
            slider("Слияние", $project.canvas.spacing, 0...40)
            slider("Зазор в группе", $project.canvas.itemSpacing, 0...40)
            slider("Поля холста", $project.canvas.padding, 0...120)
        }
    }

    private var backgroundSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Фон превью")
            Picker("Фон", selection: $project.canvas.background) {
                ForEach(BackgroundStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionTitle("Экспорт")
            Toggle("Адаптивный (GeometryReader)", isOn: $project.canvas.adaptiveExport)
                .font(.caption)
            Toggle("Добавлять #Preview", isOn: $project.canvas.includePreview)
                .font(.caption)
        }
    }

    // MARK: - Инспектор

    @ViewBuilder
    private var inspector: some View {
        if let model = selectedBinding {
            Form {
                Section("Элемент") {
                    Picker("Тип", selection: typeBinding(model)) {
                        ForEach(GlassElement.ElementType.allCases) { type in
                            Text(type.title).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("Текст и иконка") {
                    TextField("Текст", text: model.title)
                    Toggle("Показать иконку", isOn: model.showIcon)

                    if model.wrappedValue.showIcon {
                        LabeledContent("Иконка") {
                            SymbolPicker(selection: model.icon)
                        }
                        TextField("Имя SF Symbol", text: model.icon)
                            .font(.system(.body, design: .monospaced))
                            .textFieldStyle(.roundedBorder)
                    }

                    Picker("Цвет текста", selection: model.labelTone) {
                        ForEach(GlassElement.LabelTone.allCases) { tone in
                            Text(tone.title).tag(tone)
                        }
                    }
                    .pickerStyle(.segmented)
                    .help("На стекле поверх пёстрого фона авто-цвет может не читаться. Задайте светлый или тёмный явно.")
                }

                typeSection(model)

                Section("Размер") {
                    slider("Шрифт", model.fontSize, 10...32)

                    if model.wrappedValue.type == .button
                        && model.wrappedValue.kind == .custom
                        && model.wrappedValue.shapeKind != .circle {
                        slider("Отступ по горизонтали", model.paddingH, 0...60)
                        slider("Отступ по вертикали", model.paddingV, 0...40)
                    }

                    if model.wrappedValue.type == .button && model.wrappedValue.shapeKind == .circle {
                        Text("Диаметр: \(Int(model.wrappedValue.circleDiameter)) pt")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Цвет") {
                    Toggle("Оттенок", isOn: model.useTint)
                    ColorPicker("Цвет", selection: tintBinding(model))
                        .disabled(!model.wrappedValue.useTint)
                }

                Section("Группа") {
                    Picker("Группа", selection: model.group) {
                        Text("Без группы").tag(0)
                        ForEach(1...4, id: \.self) { group in
                            Text("Группа \(group)").tag(group)
                        }
                    }

                    if model.wrappedValue.group > 0 {
                        Picker("Сторона слияния", selection: model.groupAlignment) {
                            ForEach(GlassElement.GroupAlignment.allCases) { alignment in
                                Text(alignment.title).tag(alignment)
                            }
                        }
                        .pickerStyle(.menu)

                        Button("Выровнять ширину в группе") {
                            LayoutEngine.equalizeGroupWidths(&project.elements)
                        }
                    }
                }

                Section("Позиция") {
                    if project.canvas.layout == .free {
                        slider("X, %", positionBinding(model, axis: .horizontal), 0...100)
                        slider("Y, %", positionBinding(model, axis: .vertical), 0...100)

                        Button("По центру холста") {
                            model.wrappedValue.position = CGPoint(x: 0.5, y: 0.5)
                        }
                    } else {
                        Text("Свободное перемещение доступно в режиме «Свободно».")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                animationSection(model)
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.visible)
        } else {
            VStack(spacing: 12) {
                Image(systemName: "square.on.circle")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text("Выберите элемент слева\nили добавьте новый")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func typeSection(_ model: Binding<GlassElement>) -> some View {
        switch model.wrappedValue.type {
        case .button:
            Section("Кнопка") {
                Picker("Тип кнопки", selection: model.kind) {
                    ForEach(GlassElement.ButtonKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }

                if model.wrappedValue.kind == .custom {
                    Picker("Форма", selection: model.shapeKind) {
                        ForEach(GlassElement.ButtonShape.allCases) { shape in
                            Text(shape.title).tag(shape)
                        }
                    }
                    .pickerStyle(.segmented)
                    .controlSize(.small)

                    if model.wrappedValue.shapeKind == .rounded {
                        slider("Радиус", model.cornerRadius, 0...60)
                    }

                    Picker("Вариант", selection: model.variant) {
                        ForEach(GlassElement.GlassVariant.allCases) { variant in
                            Text(variant.title).tag(variant)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("Нативная реакция стекла", isOn: model.interactive)
                        .help("Включает встроенную реакцию Liquid Glass. Своя анимация нажатия при этом отключается.")
                }

                slider("Тень", model.shadowRadius, 0...30)
            }

        case .toggle:
            Section("Переключатель") {
                Toggle("Включён", isOn: model.isOn)
                Text("В превью переключатель работает нативно.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

        case .slider:
            Section("Фейдер") {
                Picker("Ориентация", selection: model.sliderAxis) {
                    ForEach(GlassElement.SliderAxis.allCases) { axis in
                        Text(axis.title).tag(axis)
                    }
                }
                .pickerStyle(.segmented)
                percentSlider("Значение", model.value)
                slider("Длина", model.trackLength, 80...360)
            }

        case .menu:
            Section("Меню") {
                TextField("Выбранный пункт", text: model.menuSelection)
                    .font(.system(.body, design: .monospaced))
                    .textFieldStyle(.roundedBorder)
                Button("Сбросить выбор") {
                    model.wrappedValue.menuSelection = ""
                }
                .buttonStyle(.borderless)

                MenuItemsEditor(items: model.menuItems)
            }

        case .stepper:
            Section("Stepper") {
                secondsSlider("Значение", value: model.stepValue, range: model.wrappedValue.stepRange)
                secondsSlider("Минимум", value: model.stepMin, range: 0...50)
                secondsSlider("Максимум", value: model.stepMax, range: 0...100)
                secondsSlider("Шаг", value: model.stepIncrement, range: 0.1...10)
            }

        case .lensGroup:
            Section("Стеклянная линза") {
                Picker("Линза", selection: model.lensVisibility) {
                    ForEach(LensVisibility.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Форма", selection: model.lensShape) {
                    ForEach(LensShape.allCases) { shape in
                        Text(shape.title).tag(shape)
                    }
                }
                .pickerStyle(.segmented)

                slider("Ширина пункта", model.lensItemWidth, 24...72)
                slider("Высота", model.lensHeight, 24...56)
                zoomSlider("Зум под линзой", model.lensZoom)

                Toggle("Настоящее стекло", isOn: model.lensUseGlass)

                Picker("Выбранный пункт", selection: model.lensSelection) {
                    ForEach(model.wrappedValue.lensItems) { item in
                        Text(item.title).tag(item.id)
                    }
                }

                Text("Линза скользит за курсором при нажатии и фиксируется на выбранном пункте. В превью группу можно тянуть за маркер после выбора.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Section("Пункты линзы") {
                LensItemsEditor(items: model.lensItems)
            }
        }
    }

    @ViewBuilder
    private func animationSection(_ model: Binding<GlassElement>) -> some View {
        let animation = animationBinding(model)

        Section("Анимация") {
            Picker("Переход стекла", selection: animation.transition) {
                ForEach(ElementAnimation.GlassTransition.allCases) { transition in
                    Text(transition.title).tag(transition)
                }
            }
            .help("matchedGeometry — морфинг между близкими состояниями, materialize — появление из размытия, identity — без перехода.")

            Picker("Кривая", selection: animation.curve) {
                ForEach(ElementAnimation.AnimationCurve.allCases) { curve in
                    Text(curve.title).tag(curve)
                }
            }

            Menu {
                ForEach(ElementAnimation.presets.indices, id: \.self) { index in
                    let preset = ElementAnimation.presets[index]
                    Button("\(preset.title) — \(String(format: "%.2f", preset.duration)) с") {
                        model.wrappedValue.animation.duration = preset.duration
                    }
                }
            } label: {
                Label("Пресет скорости", systemImage: "speedometer")
            }
            .menuStyle(.button)
            .buttonStyle(.bordered)

            secondsSlider("Длительность", value: animation.duration, range: 0.1...2.0)
            Toggle("Автопоказ при выборе", isOn: animation.autoDemo)
            Toggle("Появление при запуске", isOn: animation.appearOnStart)

            Button {
                demoRequest += 1
            } label: {
                Label("Проиграть анимацию", systemImage: "play.circle")
            }
            .buttonStyle(.bordered)

            if model.wrappedValue.type == .button {
                Toggle("Объединять стекло (union)", isOn: animation.useUnion)
                if model.wrappedValue.animation.useUnion && model.wrappedValue.group == 0 {
                    Text("Для union сначала выберите группу.")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }

            Text("glassEffectTransition и glassEffectID действуют на кнопки. Остальные нативные контролы появляются масштабом и прозрачностью.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private func animationBinding(_ model: Binding<GlassElement>) -> Binding<ElementAnimation> {
        Binding(
            get: { model.wrappedValue.animation },
            set: { model.wrappedValue.animation = $0 }
        )
    }

    // MARK: - Биндинги

    private func typeBinding(_ model: Binding<GlassElement>) -> Binding<GlassElement.ElementType> {
        Binding(
            get: { model.wrappedValue.type },
            set: { newType in
                var element = model.wrappedValue
                let oldType = element.type
                element.type = newType
                if element.title == oldType.title {
                    element.title = newType.title
                }
                if element.icon == oldType.defaultIcon {
                    element.icon = newType.defaultIcon
                }
                model.wrappedValue = element
            }
        )
    }

    private func tintBinding(_ model: Binding<GlassElement>) -> Binding<Color> {
        Binding(
            get: { model.wrappedValue.tint.color },
            set: { model.wrappedValue.tint = RGBAColor($0) }
        )
    }

    private enum Axis {
        case horizontal
        case vertical
    }

    private func positionBinding(_ model: Binding<GlassElement>, axis: Axis) -> Binding<Double> {
        Binding(
            get: {
                let position = model.wrappedValue.position
                return (axis == .horizontal ? position.x : position.y) * 100
            },
            set: { value in
                var position = model.wrappedValue.position
                if axis == .horizontal {
                    position.x = value / 100
                } else {
                    position.y = value / 100
                }
                model.wrappedValue.position = position
            }
        )
    }

    // MARK: - Превью

    private var preview: some View {
        VStack(spacing: 0) {
            HStack {
                Label(project.canvas.layout == .free ? "Свободный холст" : "Стопка групп",
                      systemImage: project.canvas.layout == .free ? "hand.draw" : "square.stack.3d.up")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                // Слияние всегда под рукой: в свёрнутом сайдбаре
                // этот ползунок легко потерять.
                HStack(spacing: 6) {
                    Text("Слияние")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                    Slider(value: $project.canvas.spacing, in: 0...40)
                        .frame(width: 100)
                    Text("\(Int(project.canvas.spacing.rounded()))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 20, alignment: .trailing)
                }

                // Размер холста уже есть в сайдбаре; в узком окне
                // убираем его, чтобы «Слияние» не сжималось в столбик.
                ViewThatFits(in: .horizontal) {
                    Text("\(Int(project.canvas.width)) × \(Int(project.canvas.height))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                    EmptyView()
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)

            PreviewCanvas(project: $project, selectedID: $selectedID, demoRequest: $demoRequest)
                .padding([.horizontal, .bottom], 16)
                .padding(.top, 8)
        }
    }

    // MARK: - Код

    private var codePanel: some View {
        let code = generatedCode

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SwiftUI код").font(.headline)

                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button(copied ? "Скопировано ✓" : "Скопировать") {
                    copyCode(code)
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button("Сохранить…") {
                    exportSwiftFile()
                }
            }

            ScrollView([.vertical, .horizontal]) {
                Text(code)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 8))
        }
        .padding()
    }

    // MARK: - Действия со списком

    private var layoutLensBinding: Binding<String> {
        Binding(
            get: { project.canvas.layout == .free ? "free" : "stack" },
            set: { project.canvas.layout = $0 == "free" ? .free : .stack }
        )
    }

    private func addQuickElement(_ id: String) {
        switch id {
        case "button": addElement(.button)
        case "toggle": addElement(.toggle)
        case "slider": addElement(.slider, axis: .horizontal)
        case "menu": addElement(.menu)
        case "stepper": addElement(.stepper)
        case "lensGroup": addElement(.lensGroup)
        default: break
        }
    }

    private func addElement(
        _ type: GlassElement.ElementType,
        axis: GlassElement.SliderAxis = .horizontal
    ) {
        var element = GlassElement(type: type)
        element.sliderAxis = axis

        if type == .button {
            element.title = "Новая"
            element.icon = "circle.fill"
        }

        let step = Double(project.elements.count % 5) * 0.04
        element.position = CGPoint(x: 0.5 + step, y: 0.5 + step)
        project.elements.append(element)
        selectedID = element.id
    }

    private func duplicateSelected() {
        guard let index = selectedIndex else { return }
        var copy = project.elements[index]
        copy.id = UUID()
        copy.position = CGPoint(
            x: min(copy.position.x + 0.05, 0.95),
            y: min(copy.position.y + 0.05, 0.95)
        )
        project.elements.insert(copy, at: index + 1)
        selectedID = copy.id
    }

    private func deleteSelected() {
        guard let index = selectedIndex else { return }
        project.elements.remove(at: index)
        selectedID = project.elements.first?.id
    }

    private func applyTemplate(_ kind: TemplateKind) {
        project = kind.apply(to: project)
        selectedID = project.elements.first?.id
        statusMessage = "Шаблон «\(kind.title)» применён"
    }

    private func setCanvasSize(_ width: Double, _ height: Double) {
        project.canvas.width = width
        project.canvas.height = height
        LayoutEngine.fitToCanvas(&project)
    }

    // MARK: - Файлы

    private func newProject() {
        project = .demo
        selectedID = project.elements.first?.id
        documentURL = nil
        statusMessage = "Новый проект"
    }

    private func openProject() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            project = try ProjectIO.read(from: url)
            selectedID = project.elements.first?.id
            documentURL = url
            statusMessage = "Открыт \(url.lastPathComponent)"
        } catch {
            statusMessage = "Ошибка чтения: \(error.localizedDescription)"
        }
    }

    private func saveProject() {
        if let documentURL {
            writeProject(to: documentURL)
        } else {
            saveProjectAs()
        }
    }

    private func saveProjectAs() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "\(project.name).json"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        writeProject(to: url)
    }

    private func writeProject(to url: URL) {
        do {
            try ProjectIO.write(project, to: url)
            documentURL = url
            statusMessage = "Сохранено: \(url.lastPathComponent)"
        } catch {
            statusMessage = "Ошибка сохранения: \(error.localizedDescription)"
        }
    }

    private func exportSwiftFile() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "swift") ?? .plainText]
        panel.nameFieldStringValue = "GlassElementsView.swift"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try generatedCode.write(to: url, atomically: true, encoding: .utf8)
            statusMessage = "Экспортировано: \(url.lastPathComponent)"
        } catch {
            statusMessage = "Ошибка экспорта: \(error.localizedDescription)"
        }
    }

    private func copyCode(_ code: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(code, forType: .string)
        copied = true
        statusMessage = "Код скопирован"
    }

    // MARK: - Мелкие элементы

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private func slider(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(title): \(Int(value.wrappedValue.rounded()))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Slider(value: value, in: range)
        }
    }

    private func secondsSlider(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(title): \(String(format: "%.2f", value.wrappedValue))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Slider(value: value, in: range)
        }
    }

    private func percentSlider(_ title: String, _ value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(title): \(Int((value.wrappedValue * 100).rounded()))%")
                .font(.caption)
                .foregroundStyle(.secondary)
            Slider(value: value, in: 0...1)
        }
    }

    private func zoomSlider(_ title: String, _ value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(title): \(Int((value.wrappedValue * 100).rounded()))%")
                .font(.caption)
                .foregroundStyle(.secondary)
            Slider(value: value, in: 0.5...1.2)
        }
    }
}

// MARK: - Редактор пунктов линзы

struct LensItemsEditor: View {
    @Binding var items: [LensItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach($items) { $item in
                HStack(spacing: 6) {
                    TextField("Заголовок", text: $item.title)
                        .textFieldStyle(.roundedBorder)

                    TextField("SF Symbol", text: $item.icon)
                        .font(.system(.caption, design: .monospaced))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 96)

                    Button {
                        let id = $item.wrappedValue.id
                        items.removeAll { $0.id == id }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .help("Удалить пункт")
                }
                .buttonStyle(.borderless)
            }

            Button {
                let index = items.count + 1
                items.append(
                    LensItem(
                        id: "item-\(UUID().uuidString.prefix(6))",
                        icon: "circle.fill",
                        title: "Пункт \(index)"
                    )
                )
            } label: {
                Label("Добавить пункт", systemImage: "plus")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
        }
    }
}

// MARK: - Редактор иерархического меню

struct MenuItemsEditor: View {
    @Binding var items: [MenuItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach($items) { $item in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        TextField("Пункт", text: $item.title)
                            .textFieldStyle(.roundedBorder)

                        TextField("SF Symbol", text: $item.icon)
                            .font(.system(.caption, design: .monospaced))
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 96)

                        Button {
                            $item.children.wrappedValue.append(MenuItem(title: "Подменю"))
                        } label: {
                            Image(systemName: "plus")
                        }
                        .help("Добавить подменю")

                        Button {
                            let id = $item.wrappedValue.id
                            items.removeAll { $0.id == id }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .help("Удалить пункт")
                    }
                    .buttonStyle(.borderless)

                    if !$item.children.wrappedValue.isEmpty {
                        MenuItemsEditor(items: $item.children)
                            .padding(.leading, 14)
                            .overlay(alignment: .leading) {
                                Rectangle()
                                    .fill(.quaternary)
                                    .frame(width: 1)
                            }
                    }
                }
            }

            Button {
                items.append(MenuItem(title: "Новый пункт"))
            } label: {
                Label("Добавить пункт", systemImage: "plus")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
        }
    }
}

// MARK: - Панели

extension View {
    /// Скруглённая панель в духе Xcode/Telegram: тонкая кромка и лёгкое
    /// затемнение вместо материала, чтобы текст оставался чётким.
    func panelCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return self
            .background(shape.fill(.black.opacity(0.08)))
            .overlay {
                shape
                    .strokeBorder(.white.opacity(0.08), lineWidth: 1)
            }
            .clipShape(shape)
    }
}
