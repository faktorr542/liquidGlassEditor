import SwiftUI

// MARK: - Enhanced Dynamic Background with Liquid Glass

struct DynamicBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var phase: CGFloat = 0
    
    var body: some View {
        GlassDynamicBackground()
    }
}

// MARK: - Legacy Dynamic Background (for backward compatibility)

struct LegacyDynamicBackground: View {
    @State private var animate1 = false
    @State private var animate2 = false
    @State private var animate3 = false
    
    var body: some View {
        ZStack {
            Color.platformTextBackground
            
            GeometryReader { proxy in
                ZStack {
                    Circle()
                        .fill(Color.purple.opacity(0.6))
                        .frame(width: proxy.size.width * 0.8, height: proxy.size.width * 0.8)
                        .offset(
                            x: animate1 ? proxy.size.width * 0.2 : proxy.size.width * 0.6,
                            y: animate1 ? proxy.size.height * 0.2 : proxy.size.height * 0.5
                        )
                        .blur(radius: 80)
                    
                    Circle()
                        .fill(Color.blue.opacity(0.6))
                        .frame(width: proxy.size.width * 0.9, height: proxy.size.width * 0.9)
                        .offset(
                            x: animate2 ? proxy.size.width * 0.5 : proxy.size.width * -0.1,
                            y: animate2 ? proxy.size.height * 0.7 : proxy.size.height * 0.3
                        )
                        .blur(radius: 90)
                    
                    Circle()
                        .fill(Color.teal.opacity(0.5))
                        .frame(width: proxy.size.width * 0.7, height: proxy.size.width * 0.7)
                        .offset(
                            x: animate3 ? proxy.size.width * 0.8 : proxy.size.width * 0.3,
                            y: animate3 ? proxy.size.height * 0.8 : proxy.size.height * 0.1
                        )
                        .blur(radius: 70)
                }
            }
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 10).repeatForever(autoreverses: true)) {
                animate1.toggle()
            }
            withAnimation(.easeInOut(duration: 12).repeatForever(autoreverses: true)) {
                animate2.toggle()
            }
            withAnimation(.easeInOut(duration: 8).repeatForever(autoreverses: true)) {
                animate3.toggle()
            }
        }
    }
}

// MARK: - Плавное появление и исчезновение фона

/// Показывает динамический фон и плавно гасит его при выключении.
/// Фон не удаляется сразу: сначала меняется прозрачность, и только после паузы он убирается из иерархии.
/// Поэтому исчезновение такое же плавное, как появление.
struct DynamicBackgroundHost: View {
    let isOn: Bool

    private let fadeDuration: Double = 0.8

    @State private var mounted = false
    @State private var visible = false
    @State private var generation = 0

    var body: some View {
        ZStack {
            if mounted {
                GlassDynamicBackground()
                    .opacity(visible ? 1 : 0)
                    .animation(.easeInOut(duration: fadeDuration), value: visible)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: isOn, initial: true) { _, newValue in
            update(to: newValue)
        }
    }

    private func update(to on: Bool) {
        generation += 1
        let current = generation

        if on {
            mounted = true
            Task { @MainActor in
                // Короткая пауза, чтобы фон успел появиться с нулевой прозрачностью
                try? await Task.sleep(for: .milliseconds(30))
                if generation == current { visible = true }
            }
        } else {
            visible = false
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(fadeDuration + 0.1))
                if generation == current { mounted = false }
            }
        }
    }
}
