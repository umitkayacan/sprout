import AppKit
import SwiftUI

final class AppModel: ObservableObject {
    static let extensionID = "local.sprout.app.FinderExtension"

    @Published var entries: [MenuEntry] {
        didSet { if entries != oldValue { persist() } }
    }
    @Published var selection: Set<String> = []
    @Published var extensionState: ExtensionState = .unknown

    // Add / rename sheet
    @Published var editor: EditorMode?
    @Published var editorName = ""
    @Published var editorExt = ""
    @Published var editorError: String?

    enum ExtensionState { case unknown, on, off }
    enum EditorMode: Identifiable {
        case add, rename(String)
        var id: String { if case .rename(let id) = self { return id }; return "add" }
    }

    init() {
        if let saved = MenuStore.load() {
            entries = saved
        } else {
            entries = Preset.defaults.compactMap { ext in
                Preset.all.first { $0.ext == ext }.map { MenuEntry(name: $0.name, ext: $0.ext) }
            }
            persist()
        }
        ensureTemplates()
        registerExtension()
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.refreshExtensionState()
        }
    }

    // MARK: Persistence

    private func persist() {
        do { try MenuStore.save(entries) } catch { NSLog("Sprout: couldn't save menu: \(error)") }
    }

    private func ensureTemplates() {
        for entry in entries where !FileManager.default.fileExists(atPath: entry.templateURL.path) {
            try? TemplateWriter.write(ext: entry.ext, to: entry.templateURL)
        }
    }

    // MARK: Editing

    func add(_ preset: Preset) {
        let entry = MenuEntry(name: preset.name, ext: preset.ext)
        try? TemplateWriter.write(ext: entry.ext, to: entry.templateURL)
        entries.append(entry)
        selection = [entry.id]
    }

    func contains(_ preset: Preset) -> Bool {
        entries.contains { $0.ext.lowercased() == preset.ext }
    }

    func addFromFile() {
        let panel = NSOpenPanel()
        panel.message = "Choose a file to use as a template. New files will be copies of it."
        panel.prompt = "Use as Template"
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let entry = MenuEntry(name: url.deletingPathExtension().lastPathComponent, ext: url.pathExtension.lowercased())
        do {
            try FileManager.default.createDirectory(at: SharedPaths.templates, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: url, to: entry.templateURL)
            entries.append(entry)
            selection = [entry.id]
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    func delete(_ ids: Set<String>) {
        for entry in entries where ids.contains(entry.id) {
            try? FileManager.default.removeItem(at: entry.templateURL)
        }
        entries.removeAll { ids.contains($0.id) }
        selection = []
    }

    func move(_ id: String, by offset: Int) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        let j = i + offset
        guard entries.indices.contains(j) else { return }
        entries.swapAt(i, j)
    }

    var selectedIndex: Int? {
        guard selection.count == 1, let id = selection.first else { return nil }
        return entries.firstIndex { $0.id == id }
    }

    func editTemplate(_ entry: MenuEntry) {
        if !FileManager.default.fileExists(atPath: entry.templateURL.path) {
            try? TemplateWriter.write(ext: entry.ext, to: entry.templateURL)
        }
        NSWorkspace.shared.open(entry.templateURL)
    }

    func restoreDefaults() {
        delete(Set(entries.map(\.id)))
        for ext in Preset.defaults { if let p = Preset.all.first(where: { $0.ext == ext }) { add(p) } }
        selection = []
    }

    // MARK: Add / rename sheet

    func beginAdd() {
        editorName = ""; editorExt = ""; editorError = nil
        editor = .add
    }

    func beginRename(_ entry: MenuEntry) {
        editorName = entry.name; editorExt = entry.ext; editorError = nil
        editor = .rename(entry.id)
    }

    func commitEditor() {
        let name = editorName.trimmingCharacters(in: .whitespaces)
        var ext = editorExt.trimmingCharacters(in: .whitespaces).lowercased()
        while ext.hasPrefix(".") { ext.removeFirst() }
        guard !name.isEmpty else { editorError = "Enter a name for the menu item."; return }
        guard ext.rangeOfCharacter(from: CharacterSet(charactersIn: "/: ")) == nil else {
            editorError = "The extension can't contain spaces, “/” or “:”."; return
        }
        switch editor {
        case .add:
            let entry = MenuEntry(name: name, ext: ext)
            try? TemplateWriter.write(ext: ext, to: entry.templateURL)
            entries.append(entry)
            selection = [entry.id]
        case .rename(let id):
            guard let i = entries.firstIndex(where: { $0.id == id }) else { break }
            let old = entries[i]
            entries[i].name = name
            if old.ext != ext {
                try? FileManager.default.removeItem(at: old.templateURL)
                entries[i].ext = ext
                try? TemplateWriter.write(ext: ext, to: entries[i].templateURL)
            }
        case nil:
            break
        }
        editor = nil
    }

    // MARK: Finder extension

    private var appexURL: URL? {
        Bundle.main.builtInPlugInsURL?.appendingPathComponent("SproutFinder.appex")
    }

    private func registerExtension() {
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            if let appex = appexURL { _ = try? TemplateWriter.run("/usr/bin/pluginkit", ["-a", appex.path]) }
            // Turn the extension on the first time only, so a later "off" in System Settings is respected.
            let key = "enabledExtensionOnce"
            if !UserDefaults.standard.bool(forKey: key) {
                _ = try? TemplateWriter.run("/usr/bin/pluginkit", ["-e", "use", "-i", Self.extensionID])
                UserDefaults.standard.set(true, forKey: key)
            }
            refreshExtensionState()
        }
    }

    func refreshExtensionState() {
        DispatchQueue.global(qos: .utility).async {
            let out = (try? TemplateWriter.run("/usr/bin/pluginkit", ["-m", "-i", Self.extensionID])) ?? ""
            let state: ExtensionState = out.trimmingCharacters(in: .whitespaces).hasPrefix("+") ? .on : .off
            DispatchQueue.main.async { self.extensionState = state }
        }
    }

    func turnOnExtension() {
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            _ = try? TemplateWriter.run("/usr/bin/pluginkit", ["-e", "use", "-i", Self.extensionID])
            let out = (try? TemplateWriter.run("/usr/bin/pluginkit", ["-m", "-i", Self.extensionID])) ?? ""
            let on = out.trimmingCharacters(in: .whitespaces).hasPrefix("+")
            DispatchQueue.main.async {
                self.extensionState = on ? .on : .off
                if !on { self.openExtensionSettings() }
            }
        }
    }

    func openExtensionSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.ExtensionsPreferences") {
            NSWorkspace.shared.open(url)
        }
    }
}
