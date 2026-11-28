import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Exports my data to a JSON file (app Ficheiros, AirDrop…) and restores it from one.
struct BackupView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var exported: BackupDocument?
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var pending: Backup?
    @State private var message: Message?

    private struct Message: Identifiable {
        let id = UUID()
        let title: String
        let text: String
    }

    var body: some View {
        // The file pickers and dialogs hang on the form: attached to a section of a list, they don't show.
        Form {
            Section {
                Button("Exportar cópia", systemImage: "square.and.arrow.up") {
                    export()
                }
            } footer: {
                Text("Guarda num ficheiro JSON as metas, a semana-tipo, as preferências, os supermercados, as tuas receitas e as semanas planeadas. Os dados só existem neste iPhone: exporta de vez em quando para a app Ficheiros ou para o iCloud Drive.")
            }
            Section {
                Button("Restaurar a partir de um ficheiro", systemImage: "square.and.arrow.down") {
                    isImporting = true
                }
            } footer: {
                Text("Substitui os teus dados pelos da cópia, depois de confirmares. Os alimentos e as receitas da biblioteca vêm com a app e não mudam.")
            }
        }
        .navigationTitle("Cópia de segurança")
        .fileExporter(
            isPresented: $isExporting,
            document: exported,
            contentType: .json,
            defaultFilename: defaultFilename
        ) { result in
            if case .failure = result {
                message = Message(title: "Não foi possível exportar", text: "Tenta outra vez ou escolhe outra pasta.")
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            read(result)
        }
        .confirmationDialog(
            "Substituir os dados pela cópia?",
            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
            titleVisibility: .visible,
            presenting: pending
        ) { backup in
            Button("Restaurar", role: .destructive) {
                restore(backup)
            }
        } message: { backup in
            Text("A cópia de \(backup.exportedAt, format: .dateTime.day().month().year().hour().minute()) tem \(Self.count(backup.recipes.count, "receita tua", "receitas tuas")) e \(Self.count(backup.weeks.count, "semana planeada", "semanas planeadas")). Substitui as metas, a semana-tipo, as preferências, os supermercados, as tuas receitas e as semanas que tens agora.")
        }
        .alert(item: $message) { message in
            Alert(title: Text(message.title), message: Text(message.text))
        }
    }

    /// "1 receita tua" or "3 receitas tuas".
    static func count(_ count: Int, _ singular: String, _ plural: String) -> String {
        "\(count) \(count == 1 ? singular : plural)"
    }

    private var defaultFilename: String {
        "PlanMyMeals \(Date.now.formatted(.iso8601.year().month().day()))"
    }

    private func export() {
        do {
            exported = BackupDocument(data: try BackupService.makeBackup(of: modelContext).encoded())
            isExporting = true
        } catch {
            message = Message(title: "Não foi possível exportar", text: "Não consegui ler os dados da app.")
        }
    }

    private func read(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }
        do {
            pending = try Backup.decode(from: Data(contentsOf: url))
        } catch Backup.ReadError.newerVersion {
            message = Message(title: "Cópia de uma versão mais recente", text: "Atualiza a app antes de restaurar esta cópia.")
        } catch {
            message = Message(title: "Ficheiro não reconhecido", text: "Escolhe um ficheiro exportado pelo PlanMyMeals.")
        }
    }

    private func restore(_ backup: Backup) {
        do {
            let summary = try BackupService.restore(backup, into: modelContext)
            var text = "Restaurei \(Self.count(summary.recipes, "receita tua", "receitas tuas")) e \(Self.count(summary.weeks, "semana planeada", "semanas planeadas"))."
            if !summary.missingFoods.isEmpty {
                text += " Alguns ingredientes ficaram de fora porque o alimento já não existe: \(summary.missingFoods.joined(separator: ", "))."
            }
            message = Message(title: "Cópia restaurada", text: text)
        } catch {
            message = Message(title: "Não foi possível restaurar", text: "Os dados da app não foram alterados.")
            modelContext.rollback()
        }
    }
}

/// A backup as a file for the share sheet and the Files app.
nonisolated struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

#Preview {
    NavigationStack {
        BackupView()
    }
    .modelContainer(previewContainer())
}
