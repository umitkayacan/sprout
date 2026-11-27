import Cocoa
import FinderSync
import UniformTypeIdentifiers

/// Adds "New File ▸" to Finder's right-click menu in every folder, plus an optional toolbar button.
@objc(FinderSync)
final class FinderSync: FIFinderSync {
    override init() {
        super.init()
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    // MARK: Toolbar button (Finder → View → Customize Toolbar…)

    override var toolbarItemName: String { "New File" }
    override var toolbarItemToolTip: String { "Create a new file in this folder" }
    override var toolbarItemImage: NSImage {
        NSImage(systemSymbolName: "doc.badge.plus", accessibilityDescription: "New File") ?? NSImage()
    }

    // MARK: Menus

    // The menu is rebuilt on every right-click, so everything it needs is cached:
    // the settings are only re-read when menu.json's modification date changes.
    private var cachedEntries: [MenuEntry] = []
    private var cachedStamp: Date?
    private var iconCache: [String: NSImage] = [:]
    private var symbolCache: (dark: Bool, image: NSImage?)?
    /// The entries as shown in the last menu, so a click always maps to what the user saw.
    private var shownEntries: [MenuEntry] = []

    private func entries() -> [MenuEntry] {
        let stamp = (try? FileManager.default.attributesOfItem(atPath: SharedPaths.config.path))?[.modificationDate] as? Date
        if stamp == nil || stamp != cachedStamp {
            cachedEntries = (MenuStore.load() ?? []).filter(\.enabled)
            cachedStamp = stamp
        }
        return cachedEntries
    }

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        let entries = entries()
        guard !entries.isEmpty else { return nil }
        shownEntries = entries
        let menu = NSMenu(title: "")
        switch menuKind {
        case .contextualMenuForContainer, .contextualMenuForItems:
            let parent = NSMenuItem(title: "New File", action: nil, keyEquivalent: "")
            parent.image = menuSymbol()
            let sub = NSMenu(title: "New File")
            fill(sub, with: entries)
            parent.submenu = sub
            menu.addItem(parent)
        case .toolbarItemMenu:
            fill(menu, with: entries)
        default:
            return nil
        }
        return menu
    }

    /// Finder copies menu images without their template tint, so the symbol is drawn in the menu
    /// text colour explicitly: white in Dark Mode, black in Light Mode.
    private func menuSymbol() -> NSImage? {
        let dark = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
        if let cached = symbolCache, cached.dark == dark { return cached.image }
        let image = drawSymbol(dark: dark)
        symbolCache = (dark, image)
        return image
    }

    private func drawSymbol(dark: Bool) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
            .applying(.init(paletteColors: [dark ? .white : .black]))
        guard let symbol = NSImage(systemSymbolName: "doc.badge.plus", accessibilityDescription: "New File")?
            .withSymbolConfiguration(config) else { return nil }
        // Flatten to a bitmap so Finder keeps the colour instead of re-tinting it.
        let image = NSImage(size: symbol.size, flipped: false) { rect in
            symbol.draw(in: rect)
            return true
        }
        image.isTemplate = false
        return image
    }

    private func fill(_ menu: NSMenu, with entries: [MenuEntry]) {
        for (index, entry) in entries.enumerated() {
            let item = NSMenuItem(title: entry.name, action: #selector(createFile(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.image = icon(for: entry.ext)
            menu.addItem(item)
        }
    }

    private func icon(for ext: String) -> NSImage {
        if let cached = iconCache[ext] { return cached }
        let icon = NSWorkspace.shared.icon(for: UTType(filenameExtension: ext) ?? .data)
        icon.size = NSSize(width: 16, height: 16)
        iconCache[ext] = icon
        return icon
    }

    @objc private func createFile(_ sender: NSMenuItem) {
        guard shownEntries.indices.contains(sender.tag) else { return }
        let entry = shownEntries[sender.tag]
        let dir = FIFinderSyncController.default().targetedURL()
            ?? SharedPaths.realHome.appendingPathComponent("Desktop", isDirectory: true)
        // Copy off the main thread so a large custom template never stalls the menu.
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try FileFactory.create(entry, in: dir)
            } catch {
                NSLog("Sprout: couldn't create file in \(dir.path): \(error)")
                DispatchQueue.main.async {
                    let alert = NSAlert()
                    alert.messageText = "Couldn't create the file"
                    alert.informativeText = error.localizedDescription
                    alert.runModal()
                }
            }
        }
    }
}
