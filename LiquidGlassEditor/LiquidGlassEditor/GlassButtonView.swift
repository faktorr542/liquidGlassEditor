import SwiftUI
import AppKit

/// Отрисовка одного элемента холста. Кнопки используют Liquid Glass,
/// остальные типы — нативные SwiftUI-контролы (Toggle, Slider, Menu, Stepper).
/// Не содержит логики перемещения — ею управляет PreviewCanvas.
struct GlassElementView: View {
    @Binding var element: GlassElement
    var isSelected: Bool = false
    /// В свободном режиме элемент можно двигать.
    var isDraggable: Bool = false
    /// Автодемонстрация линзы при выборе элемента.
    var lensDemo: Bool = false

    @State private var isHovered = false

    var body: some View {
        control
            // Раньше здесь был scaleEffect на hover. Он перемножался
            // с анимацией нажатия (1.03 × 0.96 ≈ 1.0), и нажатие было
            // незаметным. Поэтому hover меняет только яркость.
            .brightness(isHovered ? 0.04 : 0)
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
                guard isDraggable else { return }
                if element.type == .button {
                    NSCursor.openHand.set() // тело кнопки можно тащить
                } else {
                    NSCursor.arrow.set()
                }
            }
            .overlay {
                if isSelected {
                    element.selectionShape
                        .stroke(Color.accentColor, lineWidth: 2)
                        .padding(-5)
                        .allowsHitTesting(false)
                }
            }
    }

    @ViewBuilder
    private var control: some View {
        switch element.type {
        case .button:
            buttonControl
        case .toggle:
            toggleControl
        case .slider:
            sliderControl
        case .menu:
            menuControl
        case .stepper:
            stepperControl
        case .lensGroup:
            lensGroupControl
        }
    }

    // MARK: - Кнопка

    @ViewBuilder
    private var buttonControl: some View {
        switch element.kind {
        case .custom:
            Button {} label: {
                labelContent(font: element.fontSize, weight: .semibold)
            }
            .buttonStyle(GlassPressButtonStyle(element: element))

        case .glass:
            Button {} label: {
                labelContent(font: element.fontSize, weight: .semibold)
            }
            .buttonStyle(.glass)
            .shadow(
                color: .black.opacity(element.shadowRadius > 0 ? 0.18 : 0),
                radius: element.shadowRadius,
                y: element.shadowRadius * 0.5
            )

        case .prominent:
            Button {} label: {
                labelContent(font: element.fontSize, weight: .semibold)
            }
            .buttonStyle(.glassProminent)
            .tint(element.tint.color)
            .shadow(
                color: .black.opacity(element.shadowRadius > 0 ? 0.18 : 0),
                radius: element.shadowRadius,
                y: element.shadowRadius * 0.5
            )
        }
    }

    // MARK: - Toggle

    private var toggleControl: some View {
        Toggle(isOn: $element.isOn) {
            labelContent(font: element.fontSize, weight: .medium)
                .foregroundStyle(element.textColor)
        }
        .toggleStyle(.switch)
        .tint(element.accentColor)
    }

    // MARK: - Slider

    @ViewBuilder
    private var sliderControl: some View {
        if element.sliderAxis == .horizontal {
            VStack(alignment: .leading, spacing: 5) {
                labelContent(font: element.fontSize, weight: .medium)
                    .foregroundStyle(element.textColor)
                Slider(value: $element.value, in: 0...1)
                    .tint(element.accentColor)
            }
            .frame(width: element.trackLength)
        } else {
            VStack(spacing: 7) {
                Slider(value: $element.value, in: 0...1)
                    .tint(element.accentColor)
                    .frame(width: element.trackLength)
                    .rotationEffect(.degrees(-90))
                    .frame(width: 28, height: element.trackLength)
                labelContent(font: element.fontSize, weight: .medium)
                    .foregroundStyle(element.textColor)
            }
        }
    }

    // MARK: - Menu

    private var menuControl: some View {
        Menu {
            menuItemsView(element.menuItems, prefix: "")
        } label: {
            HStack(spacing: 8) {
                if element.showIcon && !element.icon.isEmpty {
                    Image(systemName: element.icon)
                }
                Text(element.menuSelection.isEmpty ? element.title : element.menuSelection)
            }
            .font(.system(size: element.fontSize, weight: .medium))
            .foregroundStyle(element.textColor)
        }
        .menuStyle(.button)
        .buttonStyle(.glass)
        .tint(element.accentColor)
    }

    /// Рекурсивное меню возвращает `AnyView`: `some View` в рекурсивной
    /// функции даёт self-referential opaque type и не компилируется.
    private func menuItemsView(_ items: [MenuItem], prefix: String) -> AnyView {
        AnyView(
            ForEach(items) { item in
                if item.children.isEmpty {
                    Button {
                        element.menuSelection = prefix + item.title
                    } label: {
                        if item.icon.isEmpty {
                            Text(item.title)
                        } else {
                            Label(item.title, systemImage: item.icon)
                        }
                    }
                } else {
                    Menu {
                        menuItemsView(item.children, prefix: prefix + item.title + " / ")
                    } label: {
                        if item.icon.isEmpty {
                            Text(item.title)
                        } else {
                            Label(item.title, systemImage: item.icon)
                        }
                    }
                }
            }
        )
    }

    // MARK: - Stepper

    private var stepperControl: some View {
        Stepper(
            value: $element.stepValue,
            in: element.stepRange,
            step: max(element.stepIncrement, 0.01)
        ) {
            HStack(spacing: 8) {
                if element.showIcon && !element.icon.isEmpty {
                    Image(systemName: element.icon)
                }
                Text("\(element.title): \(element.stepValue.formatted())")
            }
            .font(.system(size: element.fontSize, weight: .medium))
            .foregroundStyle(element.textColor)
        }
        .tint(element.accentColor)
    }

    // MARK: - Группа с линзой

    private var lensGroupControl: some View {
        GlassLensGroup(
            items: element.lensItems,
            selection: $element.lensSelection,
            visibility: element.lensVisibility,
            shape: element.lensShape,
            itemWidth: element.lensItemWidth,
            height: element.lensHeight,
            useGlass: element.lensUseGlass,
            zoom: element.lensZoom,
            demoTrigger: lensDemo ? 1 : 0
        )
    }

    // MARK: - Подпись

    private func labelContent(font: Double, weight: Font.Weight) -> some View {
        HStack(spacing: 8) {
            if element.showIcon && !element.icon.isEmpty {
                Image(systemName: element.icon)
            }
            if !element.title.isEmpty {
                Text(element.title)
            }
        }
        .font(.system(size: font, weight: weight))
        .foregroundStyle(element.textColor)
    }
}

// MARK: - Стиль «Своя»

/// Геометрия кастомной стеклянной кнопки: отступы/диаметр и сам эффект стекла.
/// `glassEffect` наносится **прямо на контент**, а не через
/// `.background { Color.clear.glassEffect(...) }`: внутри
/// `GlassEffectContainer` вариант с background теряет текст (проверено на macOS 26/27).
struct GlassChrome: ViewModifier {
    let element: GlassElement

    func body(content: Content) -> some View {
        Group {
            if element.shapeKind == .circle {
                content
                    .frame(width: element.circleDiameter, height: element.circleDiameter)
            } else {
                content
                    .padding(.horizontal, element.paddingH)
                    .padding(.vertical, element.paddingV)
            }
        }
        .glassEffect(element.glass, in: element.shape)
    }
}

/// Кнопка «Своя» с собственной анимацией нажатия.
/// Если у модели включён `interactive`, реакцию даёт сам Liquid Glass,
/// и ручной scale отключается, чтобы не было двойного сжатия.
struct GlassPressButtonStyle: ButtonStyle {
    let element: GlassElement

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(GlassChrome(element: element))
            .shadow(
                color: .black.opacity(element.shadowRadius > 0 ? 0.18 : 0),
                radius: element.shadowRadius,
                y: element.shadowRadius * 0.5
            )
            .scaleEffect(element.interactive ? 1 : (configuration.isPressed ? 0.96 : 1))
            .opacity(element.interactive ? 1 : (configuration.isPressed ? 0.9 : 1))
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
