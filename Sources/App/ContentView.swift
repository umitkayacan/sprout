import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            list
            Divider()
            bottomBar
        }
        .frame(width: 480, height: 540)
        .sheet(item: $model.editor) { mode in EditorSheet(model: model, mode: mode) }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text("Sprout").font(.title2.weight(.semibold))
                Text("Right-click in any Finder folder and choose New File.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 14)
    }

    // MARK: List

    private var list: some View {
        VStack(spacing: 0) {
            if model.extensionState == .off {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("The Finder extension is off, so the menu won't appear.")
                        .font(.callout)
                    Spacer()
                    Button("Turn On") { model.turnOnExtension() }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.orange.opacity(0.12))
                Divider()
            }
            List(selection: $model.selection) {
                Section {
                    ForEach($model.entries) { $entry in
                        EntryRow(entry: $entry)
                            .tag(entry.id)
                            .contextMenu { rowMenu(entry) }
                    }
                    .onMove { model.entries.move(fromOffsets: $0, toOffset: $1) }
                } header: {
                    Text("Menu items — drag to reorder, untick to hide")
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: false))
            .onDeleteCommand { model.delete(model.selection) }
            .overlay {
                if model.entries.isEmpty {
                    Text("No items. Click + to add a file type.")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func rowMenu(_ entry: MenuEntry) -> some View {
        Button("Rename…") { model.beginRename(entry) }
        Button("Edit Template…") { model.editTemplate(entry) }
        Divider()
        Button("Move Up") { model.move(entry.id, by: -1) }
            .disabled(model.entries.first?.id == entry.id)
        Button("Move Down") { model.move(entry.id, by: 1) }
            .disabled(model.entries.last?.id == entry.id)
        Divider()
        Button("Delete") { model.delete([entry.id]) }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 6) {
            Menu {
                ForEach(Preset.all) { preset in
                    Button("\(preset.name)  (.\(preset.ext))") { model.add(preset) }
                        .disabled(model.contains(preset))
                }
                Divider()
                Button("Custom Type…") { model.beginAdd() }
                Button("From Template File…") { model.addFromFile() }
            } label: {
                Image(systemName: "plus")
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Add a file type")

            Button { model.delete(model.selection) } label: { Image(systemName: "minus") }
                .disabled(model.selection.isEmpty)
                .help("Delete the selected items")

            Divider().frame(height: 16).padding(.horizontal, 4)

            Button { if let id = model.selection.first { model.move(id, by: -1) } } label: {
                Image(systemName: "chevron.up")
            }
            .disabled((model.selectedIndex ?? 0) == 0)
            .help("Move up")

            Button { if let id = model.selection.first { model.move(id, by: 1) } } label: {
                Image(systemName: "chevron.down")
            }
            .disabled(model.selectedIndex.map { $0 >= model.entries.count - 1 } ?? true)
            .help("Move down")

            Spacer()

            if model.extensionState == .on {
                Label("Finder extension on", systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.green)
                    .labelStyle(.titleAndIcon)
            }
            Menu {
                Button("Restore Default Items") { model.restoreDefaults() }
                Button("Open Extension Settings…") { model.openExtensionSettings() }
                Button("Show Templates Folder") { NSWorkspace.shared.open(SharedPaths.templates) }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .buttonStyle(.borderless)
        .controlSize(.large)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

struct EntryRow: View {
    @Binding var entry: MenuEntry

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: $entry.enabled)
                .labelsHidden()
                .toggleStyle(.checkbox)
                .help(entry.enabled ? "Shown in the menu" : "Hidden from the menu")
            Image(nsImage: FileIcon.image(for: entry.ext))
                .resizable()
                .frame(width: 24, height: 24)
                .opacity(entry.enabled ? 1 : 0.45)
            Text(entry.name)
                .foregroundStyle(entry.enabled ? .primary : .secondary)
            Spacer()
            Text(entry.ext.isEmpty ? "no extension" : ".\(entry.ext)")
                .font(.callout.monospaced())
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
    }
}

enum FileIcon {
    static func image(for ext: String) -> NSImage {
        NSWorkspace.shared.icon(for: UTType(filenameExtension: ext) ?? .data)
    }
}

struct EditorSheet: View {
    @ObservedObject var model: AppModel
    let mode: AppModel.EditorMode

    private var isAdd: Bool { if case .add = mode { return true }; return false }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isAdd ? "Add a File Type" : "Edit Menu Item").font(.headline)
            Form {
                TextField("Menu name:", text: $model.editorName, prompt: Text("e.g. Invoice"))
                TextField("Extension:", text: $model.editorExt, prompt: Text("e.g. php"))
            }
            .frame(width: 320)
            Group {
                if let error = model.editorError {
                    Text(error).foregroundStyle(.red)
                } else {
                    Text("New files are named “Untitled\(model.editorExt.isEmpty ? "" : "." + model.editorExt.trimmingCharacters(in: CharacterSet(charactersIn: ". ")))”.")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.callout)
            HStack {
                Spacer()
                Button("Cancel") { model.editor = nil }.keyboardShortcut(.cancelAction)
                Button(isAdd ? "Add" : "Save") { model.commitEditor() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
    }
}
