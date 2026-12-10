import Foundation
import Testing
@testable import SeekerCore

struct EPUBParserSecurityTests {

    @Test func safeChildURLContainment() throws {
        let baseDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-epub-safe-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: baseDir) }

        let valid = EPUBParser.safeChildURL(base: baseDir, relativePath: "OEBPS/Text/chapter%201.xhtml")
        #expect(valid != nil)
        #expect(valid?.path.hasSuffix("/OEBPS/Text/chapter 1.xhtml") == true)

        #expect(EPUBParser.safeChildURL(base: baseDir, relativePath: "../../etc/passwd") == nil)
        #expect(EPUBParser.safeChildURL(base: baseDir, relativePath: "/etc/passwd") == nil)
        #expect(EPUBParser.safeChildURL(base: baseDir, relativePath: "%2e%2e/%2e%2e/secret.txt") == nil)
        #expect(EPUBParser.safeChildURL(base: baseDir, relativePath: "") == nil)
    }

    @Test func parseMinimalValidEPUB() throws {
        let workDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-epub-valid-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: workDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: workDir) }

        let bookSrc = workDir.appendingPathComponent("src", isDirectory: true)
        let metaInf = bookSrc.appendingPathComponent("META-INF", isDirectory: true)
        let oebps = bookSrc.appendingPathComponent("OEBPS", isDirectory: true)
        try FileManager.default.createDirectory(at: metaInf, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: oebps, withIntermediateDirectories: true)

        let containerXML = """
        <?xml version="1.0"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
        """
        try containerXML.write(to: metaInf.appendingPathComponent("container.xml"), atomically: true, encoding: .utf8)

        let opfXML = """
        <?xml version="1.0" encoding="utf-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="2.0">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:title>Test Book</dc:title>
            <dc:creator>Test Author</dc:creator>
          </metadata>
          <manifest>
            <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
          </manifest>
          <spine>
            <itemref idref="ch1"/>
          </spine>
        </package>
        """
        try opfXML.write(to: oebps.appendingPathComponent("content.opf"), atomically: true, encoding: .utf8)

        let ch1HTML = """
        <?xml version="1.0" encoding="utf-8"?>
        <html xmlns="http://www.w3.org/1999/xhtml">
          <body>
            <h1>Chapter One</h1>
            <p>Hello e-ink world.</p>
          </body>
        </html>
        """
        try ch1HTML.write(to: oebps.appendingPathComponent("ch1.xhtml"), atomically: true, encoding: .utf8)

        let epubURL = workDir.appendingPathComponent("valid.epub")
        try runZip(directory: bookSrc, entries: ["META-INF/container.xml", "OEBPS/content.opf", "OEBPS/ch1.xhtml"], outputZip: epubURL)

        let parsed = try EPUBParser.parse(epubURL: epubURL)
        #expect(parsed.title == "Test Book")
        #expect(parsed.author == "Test Author")
        #expect(parsed.chapters.count == 1)
        #expect(parsed.chapters.first?.title == "Chapter One")
        #expect(parsed.chapters.first?.blocks.count == 2)
    }

    @Test func parseRejectsZipSlipTraversalArchive() throws {
        let workDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-epub-evil-\(UUID().uuidString)", isDirectory: true)
        let nestedDir = workDir.appendingPathComponent("nested", isDirectory: true)
        try FileManager.default.createDirectory(at: nestedDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: workDir) }

        let outsideFile = workDir.appendingPathComponent("escape.txt")
        try "escaped".write(to: outsideFile, atomically: true, encoding: .utf8)

        let evilZip = workDir.appendingPathComponent("evil.epub")
        try runZip(directory: nestedDir, entries: ["../escape.txt"], outputZip: evilZip)

        #expect(throws: (any Error).self) {
            try EPUBParser.parse(epubURL: evilZip)
        }
    }

    private func runZip(directory: URL, entries: [String], outputZip: URL) throws {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        proc.currentDirectoryURL = directory
        proc.arguments = ["-q", outputZip.path] + entries
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try proc.run()
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)
    }
}
