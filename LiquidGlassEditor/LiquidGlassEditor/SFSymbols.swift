import SwiftUI

// MARK: - Каталог SF Symbols

enum SFSymbols {
    /// Базовый набор популярных символов.
    /// Можно расширять вручную или генерировать из системного каталога.
    static let all: [String] = [
        // Управление
        "play.fill", "pause.fill", "stop.fill", "forward.fill", "backward.fill",
        "play.circle.fill", "pause.circle.fill", "stop.circle.fill",
        "arrow.left", "arrow.right", "arrow.up", "arrow.down",
        "chevron.left", "chevron.right", "chevron.up", "chevron.down",
        "plus", "minus", "xmark", "checkmark", "trash", "pencil",

        // Действия
        "square.and.arrow.up", "square.and.arrow.down", "doc.on.doc",
        "arrow.clockwise", "arrow.counterclockwise", "arrow.triangle.2.circlepath",
        "magnifyingglass", "line.3.horizontal.decrease.circle",
        "slider.horizontal.3", "gearshape.fill", "gearshape",

        // Коммуникация
        "message.fill", "envelope.fill", "phone.fill", "video.fill",
        "bell.fill", "bell.badge.fill", "bubble.left.fill",
        "person.fill", "person.2.fill", "person.crop.circle.fill",
        "paperplane.fill", "at", "link",

        // Медиа
        "camera.fill", "photo.fill", "photo.on.rectangle",
        "music.note", "speaker.wave.2.fill", "mic.fill",
        "headphones", "airplayaudio", "tv.fill",

        // Системные
        "star.fill", "star", "heart.fill", "heart",
        "bookmark.fill", "flag.fill", "tag.fill",
        "folder.fill", "doc.fill", "doc.text.fill",
        "externaldrive.fill", "icloud.fill", "lock.fill", "lock.open.fill",
        "key.fill", "shield.fill", "eye.fill", "eye.slash.fill",

        // Разное
        "circle.fill", "square.fill", "triangle.fill", "diamond.fill",
        "bolt.fill", "flame.fill", "drop.fill", "leaf.fill",
        "sun.max.fill", "moon.fill", "cloud.fill", "snowflake",
        "cart.fill", "bag.fill", "creditcard.fill", "gift.fill",
        "house.fill", "building.fill", "map.fill", "location.fill",
        "car.fill", "airplane", "bicycle", "figure.walk",
        "wand.and.stars", "sparkles", "lightbulb.fill", "questionmark.circle.fill",
        "exclamationmark.triangle.fill", "info.circle.fill", "checkmark.circle.fill",
        "xmark.circle.fill", "plus.circle.fill", "minus.circle.fill"
    ]

    /// Уникальные символы (на случай дублей в массиве).
    static var unique: [String] {
        Array(Set(all)).sorted()
    }
}
