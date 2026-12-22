import SwiftUI
import CryptoKit
import Metal
import UniformTypeIdentifiers

struct Catalog: Decodable {
    struct Entry: Decodable {
        let guest_path: String
        let size_bytes: Int64
        let sha256: String
    }
    let files: [Entry]
}

func inspect(_ root: URL) throws -> String {
    let scoped = root.startAccessingSecurityScopedResource()
    defer { if scoped { root.stopAccessingSecurityScopedResource() } }
    let catalog = Bundle.main.url(forResource: "supported-extracted-ms-2505", withExtension: "json")!
    let entries = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalog)).files
    var issues = [String]()
    for entry in entries {
        let url = root.appendingPathComponent(entry.guest_path)
        do {
            let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            guard values.isRegularFile == true, let bytes = values.fileSize, Int64(bytes) == entry.size_bytes else {
                issues.append("Size mismatch · " + entry.guest_path)
                continue
            }
            if entry.guest_path == "default.xex" {
                let hash = SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02X", $0) }.joined()
                if hash != entry.sha256 { issues.append("Different build · default.xex") }
            }
        } catch { issues.append("Missing or unreadable · " + entry.guest_path) }
    }
    return (["\(entries.count - issues.count) of \(entries.count) files matched"] + issues.prefix(6)).joined(separator: "\n")
}

@main
struct Launcher: App {
    @State private var picking = false
    @State private var busy = false
    @State private var report = ""
    @State private var probe = "Testing…"
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    Section {
                        Label("Developer preview", systemImage: "wrench.and.screwdriver")
                            .foregroundStyle(.orange)
                        Text("Test your iPhone and game folder. Gameplay is unavailable in this build.")
                    }
                    Section("Graphics") {
                        LabeledContent("GPU", value: MTLCreateSystemDefaultDevice()?.name ?? "Unavailable")
                        LabeledContent("Metal indirect pipeline", value: probe)
                    }
                    Section {
                        Button("Select game folder", systemImage: "folder") { picking = true }
                            .disabled(busy)
                        if busy { ProgressView("Checking files…") }
                        if !report.isEmpty { Text(report).font(.callout.monospaced()).textSelection(.enabled) }
                    } header: { Text("USA retail · MS-2505") } footer: {
                        Text("Choose the extracted folder containing default.xex and media. Checks file sizes and the executable’s SHA-256 locally. Nothing is copied or uploaded.")
                    }
                }
                .navigationTitle("Pinyon Shift")
                .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { result in
                    busy = true
                    report = ""
                    Task { @MainActor in
                        defer { busy = false }
                        do {
                            let url = try result.get()
                            report = try await Task.detached(priority: .userInitiated) { try inspect(url) }.value
                        } catch { report = error.localizedDescription }
                    }
                }
                .task {
                    let code = await Task.detached { fhMetalProbe() }.value
                    probe = code == 0 ? "Passed" : "Failed"
                }
            }
            .preferredColorScheme(.dark)
            .tint(.orange)
        }
    }
}
