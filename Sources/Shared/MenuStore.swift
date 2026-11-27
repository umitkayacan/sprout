import Foundation

/// One entry in Finder's "New File" menu.
struct MenuEntry: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var name: String
    var ext: String
    var enabled: Bool

    init(id: String = UUID().uuidString, name: String, ext: String, enabled: Bool = true) {
        self.id = id
        self.name = name
        self.ext = ext
        self.enabled = enabled
    }

    var templateURL: URL {
        SharedPaths.templates.appendingPathComponent(ext.isEmpty ? id : "\(id).\(ext)")
    }
}

/// Files shared by the app and the Finder extension.
///
/// The extension is sandboxed, so `NSHomeDirectory()` points into its container. The real home
/// folder comes from the password database instead.
enum SharedPaths {
    static let realHome: URL = {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }()

    static let support = realHome.appendingPathComponent("Library/Application Support/Sprout", isDirectory: true)
    static let config = support.appendingPathComponent("menu.json")
    static let templates = support.appendingPathComponent("Templates", isDirectory: true)
}

enum MenuStore {
    static func load() -> [MenuEntry]? {
        guard let data = try? Data(contentsOf: SharedPaths.config) else { return nil }
        return try? JSONDecoder().decode([MenuEntry].self, from: data)
    }

    static func save(_ entries: [MenuEntry]) throws {
        try FileManager.default.createDirectory(at: SharedPaths.support, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(entries).write(to: SharedPaths.config, options: .atomic)
    }
}

enum FileFactory {
    static let baseName = "Untitled"

    /// "Untitled.txt", then "Untitled 2.txt", "Untitled 3.txt"…
    static func uniqueURL(in dir: URL, ext: String) -> URL {
        let fm = FileManager.default
        func url(_ n: Int) -> URL {
            let name = n == 1 ? baseName : "\(baseName) \(n)"
            return dir.appendingPathComponent(ext.isEmpty ? name : "\(name).\(ext)")
        }
        var n = 1
        while fm.fileExists(atPath: url(n).path) { n += 1 }
        return url(n)
    }

    /// Copies the entry's template, or creates an empty file if it has none.
    @discardableResult
    static func create(_ entry: MenuEntry, in dir: URL) throws -> URL {
        let fm = FileManager.default
        let dest = uniqueURL(in: dir, ext: entry.ext)
        if fm.fileExists(atPath: entry.templateURL.path) {
            try fm.copyItem(at: entry.templateURL, to: dest)
        } else if !fm.createFile(atPath: dest.path, contents: Data()) {
            throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: dest.path])
        }
        return dest
    }
}
