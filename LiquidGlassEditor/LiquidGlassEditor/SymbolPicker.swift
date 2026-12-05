import SwiftUI

struct SymbolPicker: View {
    @Binding var selection: String
    @State private var isPresented = false
    @State private var query: String = ""

    private var filtered: [String] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return SFSymbols.unique }
        return SFSymbols.unique.filter { $0.lowercased().contains(q) }
    }

    var body: some View {
        HStack(spacing: 8) {
            // Текущее превью
            Image(systemName: selection.isEmpty ? "questionmark" : selection)
                .frame(width: 22, height: 22)
                .foregroundStyle(.primary)
                .padding(6)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))

            Text(selection.isEmpty ? "Не выбрано" : selection)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(selection.isEmpty ? .secondary : .primary)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            Button("Выбрать…") {
                isPresented = true
            }
            .buttonStyle(.borderless)
        }
        .sheet(isPresented: $isPresented) {
            SymbolPickerSheet(selection: $selection, isPresented: $isPresented)
        }
    }
}

private struct SymbolPickerSheet: View {
    @Binding var selection: String
    @Binding var isPresented: Bool
    @State private var query: String = ""

    private var filtered: [String] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return SFSymbols.unique }
        return SFSymbols.unique.filter { $0.lowercased().contains(q) }
    }

    private let columns = [GridItem(.adaptive(minimum: 56), spacing: 8)]

    var body: some View {
        VStack(spacing: 0) {
            // Поиск
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Поиск символа", text: $query)
                    .textFieldStyle(.plain)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(8)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            .padding()

            Divider()

            // Сетка символов
            ScrollView {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(filtered, id: \.self) { name in
                        Button {
                            selection = name
                            isPresented = false
                        } label: {
                            VStack(spacing: 2) {
                                Image(systemName: name)
                                    .font(.system(size: 22))
                                    .frame(width: 44, height: 36)
                                Text(name)
                                    .font(.system(size: 8, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .frame(maxWidth: 50)
                            }
                            .padding(4)
                            .background(
                                selection == name
                                ? Color.accentColor.opacity(0.2)
                                : Color.clear,
                                in: RoundedRectangle(cornerRadius: 8)
                            )
                        }
                        .buttonStyle(.plain)
                        .help(name)
                    }
                }
                .padding()
            }

            Divider()

            // Нижняя панель
            HStack {
                Text("\(filtered.count) символов")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Отмена") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)
            }
            .padding()
        }
        .frame(minWidth: 520, minHeight: 480)
    }
}
