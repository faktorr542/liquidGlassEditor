import SwiftUI
import AppKit

/// Превью холста. В режиме «Стопка» повторяет структуру экспортируемого кода,
/// в режиме «Свободно» позволяет перетаскивать элементы мышью.
/// При выборе элемента автоматически проигрывается его анимация появления.
struct PreviewCanvas: View {
    @Binding var project: GlassProject
    @Binding var selectedID: UUID?
    @Binding var demoRequest: Int

    @Namespace private var glassNamespace
    @State private var dragOrigins: [UUID: CGPoint] = [:]
    @State private var hiddenDemoIDs: Set<UUID> = []
    @State private var demoPulseIDs: Set<UUID> = []
    @State private var demoTask: Task<Void, Never>?

    private var canvasWidth: CGFloat { max(CGFloat(project.canvas.width), 1) }
    private var canvasHeight: CGFloat { max(CGFloat(project.canvas.height), 1) }

    var body: some View {
        GeometryReader { geo in
            let scale = min(geo.size.width / canvasWidth, geo.size.height / canvasHeight)
            let scaledWidth = canvasWidth * scale
            let scaledHeight = canvasHeight * scale

            ZStack {
                designCanvas
                    .frame(width: canvasWidth, height: canvasHeight)
                    .coordinateSpace(.named("GlassCanvas"))
                    .scaleEffect(scale)
                    .frame(width: scaledWidth, height: scaledHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onChange(of: selectedID) { _, newValue in
            runAnimationDemo(for: newValue)
        }
        .onChange(of: demoRequest) { _, _ in
            runAnimationDemo(for: selectedID)
        }
        .onDisappear {
            demoTask?.cancel()
        }
    }

    // MARK: - Холст

    private var designCanvas: some View {
        ZStack {
            BackgroundView(style: project.canvas.background)
                .contentShape(Rectangle())
                .onTapGesture { selectedID = nil }

            switch project.canvas.layout {
            case .free:
                freeContent
            case .stack:
                stackContent
            }
        }
    }

    // MARK: - Свободный режим

    private var freeContent: some View {
        ZStack {
            centerGuides
                .frame(width: canvasWidth, height: canvasHeight)

            if project.elements.isEmpty {
                Text("Добавьте элемент или выберите шаблон")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.6))
            } else {
                GlassEffectContainer(spacing: project.canvas.spacing) {
                    ZStack {
                        ForEach($project.elements) { $element in
                            freeElement($element)
                                .position(
                                    x: element.position.x * canvasWidth,
                                    y: element.position.y * canvasHeight
                                )
                                .zIndex(selectedID == element.id ? 1 : 0)
                        }
                    }
                    .frame(width: canvasWidth, height: canvasHeight)
                }
                .frame(width: canvasWidth, height: canvasHeight)
            }
        }
        .frame(width: canvasWidth, height: canvasHeight)
    }

    @ViewBuilder
    private func freeElement(_ element: Binding<GlassElement>) -> some View {
        if !hiddenDemoIDs.contains(element.wrappedValue.id) {
            draggableElement(element)
                .transition(transition(for: element.wrappedValue))
        }
    }

    @ViewBuilder
    private func draggableElement(_ element: Binding<GlassElement>) -> some View {
        let model = element.wrappedValue
        let selected = selectedID == model.id

        let content = GlassElementView(
            element: element,
            isSelected: selected,
            isDraggable: project.canvas.layout == .free,
            lensDemo: demoPulseIDs.contains(model.id)
        )
        .modifier(GlassAnimationModifier(element: model, namespace: glassNamespace))
        .scaleEffect(model.type == .button ? 1 : (demoPulseIDs.contains(model.id) ? 0.94 : 1))
        .opacity(model.type == .button ? 1 : (demoPulseIDs.contains(model.id) ? 0.45 : 1))
        .simultaneousGesture(
            TapGesture().onEnded { selectedID = model.id }
        )
        .overlay(alignment: .topTrailing) {
            if selected && model.type.hasNativeInteraction {
                dragHandle(for: element)
            }
        }

        if model.type == .button {
            content.highPriorityGesture(dragGesture(for: element))
        } else {
            content
        }
    }

    private func dragHandle(for element: Binding<GlassElement>) -> some View {
        Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(.white)
            .padding(5)
            .background(.black.opacity(0.55), in: Circle())
            .overlay {
                Circle().stroke(.white.opacity(0.45), lineWidth: 0.5)
            }
            .offset(x: 12, y: -12)
            .highPriorityGesture(dragGesture(for: element))
            .onHover { hovering in
                if hovering {
                    NSCursor.openHand.set()
                } else {
                    NSCursor.arrow.set()
                }
            }
            .help("Перетащить элемент")
    }

    private var centerGuides: some View {
        Path { path in
            path.move(to: CGPoint(x: canvasWidth / 2, y: 0))
            path.addLine(to: CGPoint(x: canvasWidth / 2, y: canvasHeight))
            path.move(to: CGPoint(x: 0, y: canvasHeight / 2))
            path.addLine(to: CGPoint(x: canvasWidth, y: canvasHeight / 2))
        }
        .stroke(
            Color.white.opacity(0.08),
            style: StrokeStyle(lineWidth: 1, dash: [5, 5])
        )
        .allowsHitTesting(false)
    }

    private func dragGesture(for binding: Binding<GlassElement>) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .named("GlassCanvas"))
            .onChanged { value in
                let id = binding.wrappedValue.id
                if dragOrigins[id] == nil {
                    dragOrigins[id] = binding.wrappedValue.position
                    selectedID = id
                    NSCursor.closedHand.set()
                }
                guard let origin = dragOrigins[id] else { return }

                var x = origin.x + value.translation.width / canvasWidth
                var y = origin.y + value.translation.height / canvasHeight

                // Магнит к центру холста.
                if abs(x - 0.5) * canvasWidth < 8 { x = 0.5 }
                if abs(y - 0.5) * canvasHeight < 8 { y = 0.5 }

                binding.wrappedValue.position = CGPoint(
                    x: min(max(x, 0.005), 0.995),
                    y: min(max(y, 0.005), 0.995)
                )
            }
            .onEnded { _ in
                dragOrigins[binding.wrappedValue.id] = nil
                NSCursor.arrow.set()
            }
    }

    // MARK: - Режим «Стопка»

    private var stackContent: some View {
        GlassEffectContainer(spacing: project.canvas.spacing) {
            VStack(spacing: 24) {
                ForEach(stackBlocks) { block in
                    switch block {
                    case .element(let id):
                        if let index = project.elements.firstIndex(where: { $0.id == id }) {
                            stackedElement($project.elements[index])
                        }
                    case .group(let group):
                        groupView(group)
                    }
                }
            }
            .padding(project.canvas.padding)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private enum StackBlock: Identifiable {
        case element(UUID)
        case group(Int)

        var id: String {
            switch self {
            case .element(let id): return "e-\(id.uuidString)"
            case .group(let group): return "g-\(group)"
            }
        }
    }

    private var stackBlocks: [StackBlock] {
        var blocks: [StackBlock] = []
        var emitted: Set<Int> = []

        for element in project.elements {
            if element.group == 0 {
                blocks.append(.element(element.id))
            } else if !emitted.contains(element.group) {
                emitted.insert(element.group)
                blocks.append(.group(element.group))
            }
        }
        return blocks
    }

    @ViewBuilder
    private func stackedElement(_ element: Binding<GlassElement>) -> some View {
        if !hiddenDemoIDs.contains(element.wrappedValue.id) {
            let model = element.wrappedValue
            GlassElementView(
                element: element,
                isSelected: selectedID == model.id,
                lensDemo: demoPulseIDs.contains(model.id)
            )
            .modifier(GlassAnimationModifier(element: model, namespace: glassNamespace))
            .scaleEffect(model.type == .button ? 1 : (demoPulseIDs.contains(model.id) ? 0.94 : 1))
            .opacity(model.type == .button ? 1 : (demoPulseIDs.contains(model.id) ? 0.45 : 1))
            .simultaneousGesture(
                TapGesture().onEnded { selectedID = model.id }
            )
            .transition(transition(for: model))
        }
    }

    @ViewBuilder
    private func groupView(_ group: Int) -> some View {
        let indices = project.elements.indices.filter { project.elements[$0].group == group }

        if let firstIndex = indices.first {
            let main = project.elements[firstIndex]
            let sideIndices = Array(indices.dropFirst())
            let spacing = project.canvas.itemSpacing

            switch main.groupAlignment {
            case .center:
                HStack(spacing: spacing) {
                    ForEach(indices, id: \.self) { index in
                        stackedElement($project.elements[index])
                    }
                }

            case .left:
                HStack(spacing: spacing) {
                    VStack(spacing: spacing) {
                        ForEach(sideIndices, id: \.self) { index in
                            stackedElement($project.elements[index])
                        }
                    }
                    stackedElement($project.elements[firstIndex])
                }

            case .right:
                HStack(spacing: spacing) {
                    stackedElement($project.elements[firstIndex])
                    VStack(spacing: spacing) {
                        ForEach(sideIndices, id: \.self) { index in
                            stackedElement($project.elements[index])
                        }
                    }
                }

            case .top:
                VStack(spacing: spacing) {
                    HStack(spacing: spacing) {
                        ForEach(sideIndices, id: \.self) { index in
                            stackedElement($project.elements[index])
                        }
                    }
                    stackedElement($project.elements[firstIndex])
                }

            case .bottom:
                VStack(spacing: spacing) {
                    stackedElement($project.elements[firstIndex])
                    HStack(spacing: spacing) {
                        ForEach(sideIndices, id: \.self) { index in
                            stackedElement($project.elements[index])
                        }
                    }
                }
            }
        }
    }

    // MARK: - Анимация

    private func transition(for element: GlassElement) -> AnyTransition {
        guard element.animation.appearOnStart else { return .identity }
        if element.type == .button { return .identity }
        return .scale(scale: 0.92).combined(with: .opacity)
    }

    private func runAnimationDemo(for id: UUID?) {
        demoTask?.cancel()

        // Предыдущий элемент мог остаться скрытым, если выбор
        // переключили во время демонстрации.
        hiddenDemoIDs.removeAll()
        demoPulseIDs.removeAll()

        guard let id,
              let element = project.elements.first(where: { $0.id == id }),
              element.animation.autoDemo else {
            return
        }

        let animation = element.animation.swiftUIAnimation
        let duration = min(max(element.animation.duration, 0.12), 10)

        // Кнопка демонстрирует именно glass-переход: её силуэт
        // на мгновение убирается из контейнера и возвращается.
        // Нативные контролы не трогаем структурно: иначе клик по Toggle
        // или Slider приводил бы к исчезновению контрола во время демо.
        if element.type == .button {
            demoTask = Task { @MainActor in
                withAnimation(animation) {
                    _ = hiddenDemoIDs.insert(id)
                }
                try? await Task.sleep(for: .seconds(duration + 0.12))
                guard !Task.isCancelled else { return }
                withAnimation(animation) {
                    _ = hiddenDemoIDs.remove(id)
                }
            }
        } else {
            demoTask = Task { @MainActor in
                withAnimation(animation) {
                    _ = demoPulseIDs.insert(id)
                }
                try? await Task.sleep(for: .seconds(duration * 0.55 + 0.1))
                guard !Task.isCancelled else { return }
                withAnimation(animation) {
                    _ = demoPulseIDs.remove(id)
                }
            }
        }
    }
}

// MARK: - Стеклянные переходы

/// Переносит настройки анимации элемента в реальные модификаторы SwiftUI.
/// `glassEffectID`/`glassEffectTransition`/`glassEffectUnion` применяются
/// только к кнопкам: у них есть собственный `glassEffect`.
struct GlassAnimationModifier: ViewModifier {
    let element: GlassElement
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        if element.type == .button {
            if element.animation.useUnion && element.group > 0 {
                content
                    .glassEffectID("glass-\(element.id.uuidString)", in: namespace)
                    .glassEffectTransition(element.animation.transition.glassEffectTransition)
                    .glassEffectUnion(id: element.group, namespace: namespace)
            } else {
                content
                    .glassEffectID("glass-\(element.id.uuidString)", in: namespace)
                    .glassEffectTransition(element.animation.transition.glassEffectTransition)
            }
        } else {
            content
        }
    }
}

extension ElementAnimation.GlassTransition {
    var glassEffectTransition: GlassEffectTransition {
        switch self {
        case .identity: return .identity
        case .matchedGeometry: return .matchedGeometry
        case .materialize: return .materialize
        }
    }
}
