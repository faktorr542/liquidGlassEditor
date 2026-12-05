import Foundation

// MARK: - Чтение и запись проектов

enum ProjectIO {
    static func encode(_ project: GlassProject) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(project)
    }

    static func decode(_ data: Data) throws -> GlassProject {
        try JSONDecoder().decode(GlassProject.self, from: data)
    }

    static func read(from url: URL) throws -> GlassProject {
        try decode(Data(contentsOf: url))
    }

    static func write(_ project: GlassProject, to url: URL) throws {
        let data = try encode(project)
        try data.write(to: url, options: .atomic)
    }
}

// MARK: - CLI

/// Небольшой CLI-режим приложения. Позволяет агенту (или скрипту)
/// превращать JSON-проект в готовый SwiftUI-код без запуска интерфейса.
enum CLIRunner {
    static func runIfNeeded() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        guard let command = arguments.first, command.hasPrefix("--") else { return }

        switch command {
        case "--help", "-h":
            print(helpText)
            exit(0)

        case "--export":
            exportCommand(arguments)
            exit(0)

        case "--new":
            newCommand(arguments)
            exit(0)

        case "--templates":
            printTemplateList()
            exit(0)

        case "--schema":
            printSchema()
            exit(0)

        case "--selftest":
            runSelfTest()
            exit(0)

        default:
            writeError("Неизвестная команда: \(command)\n\n\(helpText)")
            exit(2)
        }
    }

    // MARK: Команды

    private static func exportCommand(_ arguments: [String]) {
        let parsed = parse(arguments)

        guard let input = parsed.options["--input"]
            ?? parsed.options["-i"]
            ?? parsed.positionals.first else {
            writeError("Укажите входной проект: --export project.json --out View.swift")
            exit(1)
        }

        let inputURL = URL(fileURLWithPath: input)
        var project: GlassProject
        do {
            project = try ProjectIO.read(from: inputURL)
        } catch {
            writeError("Не удалось прочитать \(input): \(error.localizedDescription)")
            exit(1)
        }

        if parsed.options["--fixed"] != nil {
            project.canvas.adaptiveExport = false
        }
        if parsed.options["--adaptive"] != nil {
            project.canvas.adaptiveExport = true
        }
        if parsed.options["--no-preview"] != nil {
            project.canvas.includePreview = false
        }

        let name = parsed.options["--name"] ?? "GlassElementsView"
        let code = CodeGenerator(project: project, viewName: name).generate()

        if let output = parsed.options["--out"] ?? parsed.options["-o"] {
            let url = URL(fileURLWithPath: output)
            do {
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try code.write(to: url, atomically: true, encoding: .utf8)
                print("Экспортировано: \(url.path)")
            } catch {
                writeError("Не удалось записать \(output): \(error.localizedDescription)")
                exit(1)
            }
        } else {
            print(code)
        }
    }

    private static func newCommand(_ arguments: [String]) {
        let parsed = parse(arguments)
        let raw = parsed.positionals.first ?? parsed.options["--template"] ?? TemplateKind.player.rawValue

        guard let kind = TemplateKind(rawValue: raw) else {
            writeError("Неизвестный шаблон: \(raw)\nДоступны: \(TemplateKind.allCases.map(\.rawValue).joined(separator: ", "))")
            exit(1)
        }

        let project = kind.apply(to: GlassProject())

        do {
            let data = try ProjectIO.encode(project)
            if let output = parsed.options["--out"] ?? parsed.options["-o"] {
                let url = URL(fileURLWithPath: output)
                try FileManager.default.createDirectory(
                    at: url.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                try data.write(to: url, options: .atomic)
                print("Создан проект: \(url.path)")
            } else {
                print(String(decoding: data, as: UTF8.self))
            }
        } catch {
            writeError("Ошибка: \(error.localizedDescription)")
            exit(1)
        }
    }

    private static func printTemplateList() {
        for kind in TemplateKind.allCases {
            print("\(kind.rawValue)\t\(kind.title)")
        }
    }

    private static func printSchema() {
        // Валидный JSON-пример: по одному элементу каждого типа,
        // его можно сразу сохранить в файл и править.
        let data = (try? ProjectIO.encode(GlassProject.schemaSample)) ?? Data()
        print(String(decoding: data, as: UTF8.self))
    }

    // MARK: Самопроверка

    /// Быстрая проверка генератора без Xcode и без рендеринга.
    /// Полноценная проверка API — `swiftc -typecheck` (см. SKILL.md).
    private static func runSelfTest() {
        var failures: [String] = []

        func check(_ condition: Bool, _ message: String) {
            if !condition { failures.append(message) }
        }

        for kind in TemplateKind.allCases {
            var project = kind.apply(to: GlassProject())

            for layout in LayoutMode.allCases {
                project.canvas.layout = layout
                project.canvas.adaptiveExport = (layout == .free)

                let code = CodeGenerator(project: project, viewName: "TestView").generate()
                let label = "\(kind.rawValue)/\(layout.rawValue)"

                check(code.contains("import SwiftUI"), "\(label): нет import SwiftUI")
                check(code.contains("struct TestView"), "\(label): нет структуры")
                check(bracesBalanced(code), "\(label): несбалансированные скобки")
                check(!code.contains("Optional("), "\(label): в код попал Optional")
                // background-вариант стекла теряет текст внутри GlassEffectContainer.
                check(!code.contains("Color.clear"), "\(label): стекло ушло в background")
                check(code.contains(".glassEffect("), "\(label): нет glassEffect")
                check(code.contains("GlassPressStyle"), "\(label): нет стиля нажатия")
                check(code.contains(".glassEffectID("), "\(label): нет glassEffectID")
                check(code.contains(".glassEffectTransition("), "\(label): нет glassEffectTransition")
                check(code.contains(".onAppear"), "\(label): нет автопоявления")
                check(code.contains("withAnimation("), "\(label): нет withAnimation")
            }
        }

        // Все типы элементов и нативные контролы.
        let allCode = CodeGenerator(project: GlassProject.schemaSample, viewName: "AllView").generate()
        check(allCode.contains("@Namespace private var glassNamespace"), "нет @Namespace")
        check(allCode.contains("Toggle(isOn: $toggle"), "нет Toggle")
        check(allCode.contains("Slider(value: $slider"), "нет Slider")
        check(allCode.contains(".rotationEffect(.degrees(-90))"), "нет вертикального фейдера")
        check(allCode.contains("Menu {"), "нет Menu")
        check(allCode.contains("Stepper("), "нет Stepper")
        check(allCode.contains("GlassLensGroup("), "нет группы с линзой")
        check(allCode.contains("LensItem("), "нет пунктов линзы")
        check(allCode.contains("visibility: .always"), "нет режима линзы")
        check(allCode.contains("zoom:"), "нет масштаба под линзой")
        check(allCode.contains("FillStyle(eoFill: true)"), "нет выреза под линзу")
        check(allCode.contains(".glassEffect(.clear"), "линза не использует Clear-стекло")
        check(allCode.contains(".glassEffectUnion("), "нет glassEffectUnion")
        check(allCode.contains(".glassEffectTransition("), "нет перехода стекла")
        check(allCode.contains("duration:"), "нет длительности анимации")
        check(bracesBalanced(allCode), "all-types: несбалансированные скобки")

        var escaping = GlassProject()
        escaping.elements = [
            GlassElement(
                title: "Кавычки \" и \\ слэш\nновая строка",
                icon: "star.fill"
            )
        ]
        let escapedCode = CodeGenerator(project: escaping).generate()
        check(escapedCode.contains("\\\""), "экранирование кавычек")
        check(escapedCode.contains("\\\\"), "экранирование слэша")
        check(escapedCode.contains("\\nновая строка"), "перенос строки не экранирован")

        if failures.isEmpty {
            print("SELFTEST OK: \(TemplateKind.allCases.count) шаблонов × 2 раскладки + все типы элементов")
        } else {
            for failure in failures {
                writeError("FAIL: \(failure)")
            }
            exit(1)
        }
    }

    private static func bracesBalanced(_ code: String) -> Bool {
        var depth = 0
        var inString = false
        var escaped = false

        for character in code {
            if inString {
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inString = false
                }
                continue
            }

            if character == "\"" {
                inString = true
            } else if character == "{" {
                depth += 1
            } else if character == "}" {
                depth -= 1
                if depth < 0 { return false }
            }
        }

        return depth == 0 && !inString
    }

    // MARK: Разбор аргументов

    private struct ParsedArguments {
        var positionals: [String] = []
        var options: [String: String] = [:]
    }

    private static func parse(_ arguments: [String]) -> ParsedArguments {
        var result = ParsedArguments()
        var index = 1 // пропускаем саму команду

        while index < arguments.count {
            let value = arguments[index]

            if value.hasPrefix("-") {
                if value == "--fixed" || value == "--adaptive" || value == "--no-preview" {
                    result.options[value] = "true"
                    index += 1
                } else if index + 1 < arguments.count {
                    result.options[value] = arguments[index + 1]
                    index += 2
                } else {
                    result.options[value] = "true"
                    index += 1
                }
            } else {
                result.positionals.append(value)
                index += 1
            }
        }

        return result
    }

    // MARK: Текст

    private static func writeError(_ message: String) {
        FileHandle.standardError.write(Data((message + "\n").utf8))
    }

    private static var helpText: String {
        """
        LiquidGlassEditor CLI

        Использование:
          LiquidGlassEditor --export project.json --out View.swift [--name ViewName] [--fixed] [--no-preview]
          LiquidGlassEditor --new player --out project.json
          LiquidGlassEditor --templates
          LiquidGlassEditor --schema
          LiquidGlassEditor --selftest

        Элементы проекта: button, toggle, slider (horizontal/vertical), menu, stepper, lensGroup.
        Анимации: glassEffectID, glassEffectTransition, glassEffectUnion, withAnimation.
        Линза: Clear-стекло, вырез в группе и уменьшенная копия содержимого (zoom).

        Примечание: без аргументов запускается обычное приложение.
        """
    }
}
