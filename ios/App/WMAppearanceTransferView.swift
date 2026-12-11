import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// Export only. Import uses an explicit picker and a bounded read.
private struct WMAppearanceExport: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration _: ReadConfiguration) throws { throw WMAppearanceTransfer.Failure.invalid }
    func fileWrapper(configuration _: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct WMAppearanceTransferView: View {
    @AppStorage(WMSettingsDisplayMode.storageKey) private var theme = WMSettingsDisplayMode.system
    @AppStorage(WMSettingsVision.contrastKey) private var strongerContrast = false
    @AppStorage(WMSettingsVision.grayscaleKey) private var grayscale = false
    @State private var importOpen = false
    @State private var exportOpen = false
    @State private var outgoing: WMAppearanceExport?
    @State private var pending: WMAppearanceTransfer?
    @State private var status: String?

    var body: some View {
        Form {
            Section {
                Text("El archivo solo incluye el tema de esta app, el contraste y la escala de grises. No incluye la paleta RGB ni los ajustes de la extensión, el diccionario, atajos o texto escrito. Si quieres evitar la nube, elige «En mi iPhone» en Archivos. El selector puede mostrar iCloud u otros proveedores; WM no puede verificar que un archivo esté guardado solo en este dispositivo.")
            }
            Section("Archivo JSON") {
                Button("Importar para revisar") {
                    pending = nil
                    status = nil
                    importOpen = true
                }
                .accessibilityIdentifier("wm.appearance.import")
                Button("Exportar apariencia") { exportCurrent() }
                    .accessibilityIdentifier("wm.appearance.export")
            }
            if let pending {
                Section("Revisa antes de aplicar") {
                    Text("Tema: " + (WMSettingsDisplayMode(rawValue: pending.theme.rawValue)?.title ?? pending.theme.rawValue))
                    Text(pending.strongerContrast ? "Contraste reforzado: sí" : "Contraste reforzado: no")
                    Text(pending.grayscale ? "Escala de grises: sí" : "Escala de grises: no")
                    Button("Aplicar estos tres ajustes") { apply(pending) }
                        .accessibilityIdentifier("wm.appearance.apply")
                    Button("Descartar") { self.pending = nil }
                }
            }
            if let status { Section { Text(status) } }
        }
        .navigationTitle("Transferir apariencia")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { pending = nil }
        .fileImporter(isPresented: $importOpen, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let scope = url.startAccessingSecurityScopedResource()
                defer { if scope { url.stopAccessingSecurityScopedResource() } }
                let metadata = try url.resourceValues(forKeys: [.isRegularFileKey, .isUbiquitousItemKey, .fileSizeKey])
                guard metadata.isRegularFile == true, metadata.isUbiquitousItem != true,
                      metadata.fileSize.map({ $0 <= WMAppearanceTransfer.maxBytes }) ?? true
                else { throw WMAppearanceTransfer.Failure.invalid }
                let handle = try FileHandle(forReadingFrom: url)
                defer { try? handle.close() }
                // The iCloud flag is only a best-effort filter, not proof of local storage.
                pending = try WMAppearanceTransfer.read(from: handle)
            } catch {
                pending = nil
                status = "No se pudo leer un archivo compatible. Prueba con una copia en «En mi iPhone»."
            }
        }
        .fileExporter(isPresented: $exportOpen, document: outgoing, contentType: .json,
                      defaultFilename: "WM-Apariencia") { result in
            outgoing = nil
            if case .success = result { status = "Archivo guardado en Archivos." }
            else { status = "No se guardó el archivo." }
        }
    }

    private func apply(_ incoming: WMAppearanceTransfer) {
        guard pending == incoming,
              let selected = WMSettingsDisplayMode(rawValue: incoming.theme.rawValue)
        else { return }
        theme = selected
        strongerContrast = incoming.strongerContrast
        grayscale = incoming.grayscale
        pending = nil
        status = "Apariencia actualizada."
    }

    private func exportCurrent() {
        guard let mode = WMAppearanceTransfer.Theme(rawValue: theme.rawValue) else { return }
        do {
            let current = WMAppearanceTransfer(theme: mode, strongerContrast: strongerContrast, grayscale: grayscale)
            outgoing = WMAppearanceExport(data: try current.encode())
            status = nil
            exportOpen = true
        } catch { status = "No se pudo preparar el archivo." }
    }
}
