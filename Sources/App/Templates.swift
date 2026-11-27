import Foundation

/// File types the user can add from the + menu.
struct Preset: Identifiable {
    let name: String
    let ext: String
    var id: String { ext }

    static let all: [Preset] = [
        Preset(name: "Text Document", ext: "txt"),
        Preset(name: "Word Document", ext: "docx"),
        Preset(name: "Excel Spreadsheet", ext: "xlsx"),
        Preset(name: "Word 97–2004 Document", ext: "doc"),
        Preset(name: "Rich Text Document", ext: "rtf"),
        Preset(name: "Markdown", ext: "md"),
        Preset(name: "CSV File", ext: "csv"),
        Preset(name: "HTML Page", ext: "html"),
        Preset(name: "JSON File", ext: "json"),
        Preset(name: "Python Script", ext: "py"),
        Preset(name: "Shell Script", ext: "sh"),
    ]

    static let defaults = ["txt", "docx", "xlsx"]
}

/// Writes valid starter content for known types, so new Word/Excel files open without errors.
enum TemplateWriter {
    static func write(ext: String, to url: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? fm.removeItem(at: url)
        switch ext.lowercased() {
        case "docx", "doc", "odt":
            try textutil(format: ext.lowercased(), to: url)
        case "xlsx":
            try writeXLSX(to: url)
        case "rtf":
            try #"{\rtf1\ansi\ansicpg1252\deff0{\fonttbl{\f0\fswiss Helvetica;}}\f0\fs24 }"#
                .write(to: url, atomically: true, encoding: .utf8)
        case "html", "htm":
            try """
            <!doctype html>
            <html lang="en">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width, initial-scale=1">
              <title>Untitled</title>
            </head>
            <body>

            </body>
            </html>

            """.write(to: url, atomically: true, encoding: .utf8)
        case "json":
            try "{\n  \n}\n".write(to: url, atomically: true, encoding: .utf8)
        case "py":
            try "#!/usr/bin/env python3\n\n" .write(to: url, atomically: true, encoding: .utf8)
        case "sh":
            try "#!/bin/zsh\n\n".write(to: url, atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        case "php":
            try "<?php\n\n".write(to: url, atomically: true, encoding: .utf8)
        default:
            fm.createFile(atPath: url.path, contents: Data())
        }
    }

    private static func textutil(format: String, to url: URL) throws {
        let tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }
        let src = tmp.appendingPathComponent("blank.txt")
        try "".write(to: src, atomically: true, encoding: .utf8)
        try run("/usr/bin/textutil", ["-convert", format, "-output", url.path, src.path])
    }

    private static var fm: FileManager { .default }

    private static func writeXLSX(to url: URL) throws {
        let ns = "http://schemas.openxmlformats.org/"
        let header = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"#
        let parts: [String: String] = [
            "[Content_Types].xml": header + #"<Types xmlns="\#(ns)package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>"#,
            "_rels/.rels": header + #"<Relationships xmlns="\#(ns)package/2006/relationships"><Relationship Id="rId1" Type="\#(ns)officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>"#,
            "xl/workbook.xml": header + #"<workbook xmlns="\#(ns)spreadsheetml/2006/main" xmlns:r="\#(ns)officeDocument/2006/relationships"><sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets></workbook>"#,
            "xl/_rels/workbook.xml.rels": header + #"<Relationships xmlns="\#(ns)package/2006/relationships"><Relationship Id="rId1" Type="\#(ns)officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="\#(ns)officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>"#,
            "xl/styles.xml": header + #"<styleSheet xmlns="\#(ns)spreadsheetml/2006/main"><fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts><fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs></styleSheet>"#,
            "xl/worksheets/sheet1.xml": header + #"<worksheet xmlns="\#(ns)spreadsheetml/2006/main"><sheetData/></worksheet>"#,
        ]
        let tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: tmp) }
        for (path, content) in parts {
            let file = tmp.appendingPathComponent(path)
            try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try content.write(to: file, atomically: true, encoding: .utf8)
        }
        let zip = tmp.appendingPathComponent("out.xlsx")
        try run("/usr/bin/zip", ["-X", "-r", "-q", zip.path, "[Content_Types].xml", "_rels", "xl"], cwd: tmp)
        try fm.moveItem(at: zip, to: url)
    }

    @discardableResult
    static func run(_ path: String, _ args: [String], cwd: URL? = nil) throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        if let cwd { p.currentDirectoryURL = cwd }
        let out = Pipe()
        p.standardOutput = out
        p.standardError = out
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        guard p.terminationStatus == 0 else {
            throw NSError(domain: "Sprout", code: Int(p.terminationStatus),
                          userInfo: [NSLocalizedDescriptionKey: "\(path) failed: \(text)"])
        }
        return text
    }
}
