import SwiftUI
import AppKit

// MARK: - Тип фона
enum BackgroundStyle: String, CaseIterable, Identifiable, Codable {
    case gradient
    case wallpaper
    case matrix

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gradient: return "Градиент + круги"
        case .wallpaper: return "Обои рабочего стола"
        case .matrix: return "Матрица (символы)"
        }
    }
}

// MARK: - 1. Градиент + круги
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

// MARK: - 2. Обои рабочего стола
struct WallpaperBackground: View {
    let customImage: NSImage?
    @State private var systemImage: NSImage?

    private var image: NSImage? { customImage ?? systemImage }

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity, maxHeight: .infinity) // <-- Привязываем к размеру окна
                    .clipped() // <-- Обрезаем лишнее
            } else {
                GradientBackground()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear(perform: loadSystemWallpaper)
    }

    private func loadSystemWallpaper() {
        if let url = NSWorkspace.shared.desktopImageURL(for: NSScreen.main ?? NSScreen.screens[0]),
           let img = NSImage(contentsOf: url) {
            systemImage = img
            return
        }
        let paths = [
            "/System/Library/Desktop Pictures/Sonoma.heic",
            "/System/Library/Desktop Pictures/Ventura.heic",
            "/System/Library/Desktop Pictures/Monterey.heic"
        ]
        for p in paths {
            if let img = NSImage(contentsOfFile: p) {
                systemImage = img
                return
            }
        }
    }
}

// MARK: - 3. Матрица (бегущие символы)
struct FloatingSymbol: Identifiable {
    let id = UUID()
    var character: String
    var position: CGPoint
    var velocity: CGVector
    var size: CGFloat
    var opacity: Double
}

struct MatrixBackground: View {
    let color: Color
    let speedMultiplier: Double
    let density: Int

    @State private var symbols: [FloatingSymbol] = []

    private let symbolsPool = Array("アイウエオカキクケコサシスセソタチツテトナニヌネノ0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ#$%&@*+=<>")
    private let minSpeed: CGFloat = 20
    private let maxSpeed: CGFloat = 80

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                TimelineView(.animation) { timeline in
                    Canvas { context, size in
                        let now = timeline.date.timeIntervalSinceReferenceDate
                        for symbol in symbols {
                            var x = symbol.position.x + symbol.velocity.dx * CGFloat(now) * CGFloat(speedMultiplier)
                            var y = symbol.position.y + symbol.velocity.dy * CGFloat(now) * CGFloat(speedMultiplier)
                            let margin: CGFloat = 40
                            x = x.truncatingRemainder(dividingBy: size.width + margin * 2)
                            y = y.truncatingRemainder(dividingBy: size.height + margin * 2)
                            if x < 0 { x += size.width + margin * 2 }
                            if y < 0 { y += size.height + margin * 2 }
                            x -= margin
                            y -= margin

                            let text = Text(symbol.character)
                                .font(.system(size: symbol.size, weight: .bold, design: .monospaced))
                                .foregroundColor(color.opacity(symbol.opacity))
                            context.draw(text, at: CGPoint(x: x, y: y))
                        }
                    }
                }
            }
            .onAppear { generateSymbols(in: geo.size) }
            .onChange(of: geo.size) { _, newSize in generateSymbols(in: newSize) }
            .onChange(of: density) { _, _ in generateSymbols(in: geo.size) }
        }
        .clipped()
    }

    private func generateSymbols(in size: CGSize) {
        guard size.width > 0 && size.height > 0 else { return }
        symbols = (0..<density).map { _ in
            let angle = Double.random(in: 0...(2 * .pi))
            let speed = CGFloat.random(in: minSpeed...maxSpeed)
            return FloatingSymbol(
                character: String(symbolsPool.randomElement()!),
                position: CGPoint(x: .random(in: 0...size.width),
                                  y: .random(in: 0...size.height)),
                velocity: CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed),
                size: CGFloat.random(in: 14...36),
                opacity: Double.random(in: 0.2...0.9)
            )
        }
    }
}

// MARK: - Универсальный переключатель
struct BackgroundView: View {
    let style: BackgroundStyle
    var customWallpaper: NSImage? = nil
    var matrixColor: Color = .green
    var matrixSpeed: Double = 1
    var matrixDensity: Int = 40

    var body: some View {
        switch style {
        case .gradient:
            GradientBackground()
        case .wallpaper:
            WallpaperBackground(customImage: customWallpaper)
        case .matrix:
            MatrixBackground(
                color: matrixColor,
                speedMultiplier: matrixSpeed,
                density: matrixDensity
            )
        }
    }
}
