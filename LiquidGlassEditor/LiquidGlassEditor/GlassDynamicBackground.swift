import SwiftUI

struct GlassDynamicBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var animate1 = false
    @State private var animate2 = false
    @State private var animate3 = false

    var body: some View {
        ZStack {
            // Базовый фон
            Color.platformTextBackground

            GeometryReader { proxy in
                ZStack {
                    // Стеклянные круги с материалом
                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: proxy.size.width * 0.8)
                        .offset(
                            x: animate1 ? proxy.size.width * 0.2 : proxy.size.width * 0.6,
                            y: animate1 ? proxy.size.height * 0.2 : proxy.size.height * 0.5
                        )
                        .blur(radius: 80)

                    Circle()
                        .fill(.thinMaterial)
                        .frame(width: proxy.size.width * 0.9)
                        .offset(
                            x: animate2 ? proxy.size.width * 0.5 : proxy.size.width * -0.1,
                            y: animate2 ? proxy.size.height * 0.7 : proxy.size.height * 0.3
                        )
                        .blur(radius: 90)

                    Circle()
                        .fill(.regularMaterial)
                        .frame(width: proxy.size.width * 0.7)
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
