import Foundation
import AppKit
import PDFKit

// MARK: - EPUB / PDF Data Models

struct BookBookmark: Identifiable, Codable, Hashable {
    let id: String
    let chapterIndex: Int
    let pageIndex: Int
    let chapterTitle: String
    let snippet: String
    let dateCreated: Date
}

struct BookHighlight: Identifiable, Codable, Hashable {
    let id: String
    let chapterIndex: Int
    let pageIndex: Int
    let chapterTitle: String
    let quote: String
    var note: String
    let dateCreated: Date
}

struct BookSearchResult: Identifiable, Hashable {
    let id: String
    let chapterIndex: Int
    let pageIndex: Int
    let chapterTitle: String
    let snippet: String
}

struct BookRecord: Identifiable, Codable, Hashable {
    let id: String
    var title: String
    var author: String
    var epubFileName: String
    var externalFilePath: String?
    var coverFileName: String?
    var dateAdded: Date
    var lastOpened: Date?
    var currentChapterIndex: Int
    var currentPageIndex: Int
    var totalChapters: Int
    var scrollFraction: Double
    var bookmarks: [BookBookmark]
    var highlights: [BookHighlight]

    init(
        id: String,
        title: String,
        author: String,
        epubFileName: String,
        externalFilePath: String? = nil,
        coverFileName: String?,
        dateAdded: Date,
        lastOpened: Date?,
        currentChapterIndex: Int,
        currentPageIndex: Int = 0,
        totalChapters: Int,
        scrollFraction: Double,
        bookmarks: [BookBookmark] = [],
        highlights: [BookHighlight] = []
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.epubFileName = epubFileName
        self.externalFilePath = externalFilePath
        self.coverFileName = coverFileName
        self.dateAdded = dateAdded
        self.lastOpened = lastOpened
        self.currentChapterIndex = currentChapterIndex
        self.currentPageIndex = currentPageIndex
        self.totalChapters = totalChapters
        self.scrollFraction = scrollFraction
        self.bookmarks = bookmarks
        self.highlights = highlights
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        author = try c.decode(String.self, forKey: .author)
        epubFileName = try c.decode(String.self, forKey: .epubFileName)
        externalFilePath = try c.decodeIfPresent(String.self, forKey: .externalFilePath)
        coverFileName = try c.decodeIfPresent(String.self, forKey: .coverFileName)
        dateAdded = try c.decode(Date.self, forKey: .dateAdded)
        lastOpened = try c.decodeIfPresent(Date.self, forKey: .lastOpened)
        currentChapterIndex = try c.decodeIfPresent(Int.self, forKey: .currentChapterIndex) ?? 0
        currentPageIndex = try c.decodeIfPresent(Int.self, forKey: .currentPageIndex) ?? 0
        totalChapters = try c.decodeIfPresent(Int.self, forKey: .totalChapters) ?? 1
        scrollFraction = try c.decodeIfPresent(Double.self, forKey: .scrollFraction) ?? 0.0
        bookmarks = try c.decodeIfPresent([BookBookmark].self, forKey: .bookmarks) ?? []
        highlights = try c.decodeIfPresent([BookHighlight].self, forKey: .highlights) ?? []
    }

    var progressPercent: Int {
        guard totalChapters > 0 else { return 0 }
        let raw = (Double(currentChapterIndex) + scrollFraction) / Double(totalChapters)
        return min(max(Int((raw * 100.0).rounded()), 0), 100)
    }
}

struct EPUBChapter: Identifiable, Hashable {
    let id: String
    let index: Int
    let title: String
    let href: String
    let blocks: [EPUBBlock]
}

enum EPUBBlock: Identifiable, Hashable {
    case heading(id: String, level: Int, text: String)
    case paragraph(id: String, text: String)
    case quote(id: String, text: String)
    case divider(id: String)

    var id: String {
        switch self {
        case .heading(let id, _, _): return id
        case .paragraph(let id, _): return id
        case .quote(let id, _): return id
        case .divider(let id): return id
        }
    }
}

struct ParsedEPUB {
    let title: String
    let author: String
    let coverImageData: Data?
    let chapters: [EPUBChapter]
}

// MARK: - Pure Swift EPUB 2 & 3 Parser

enum EPUBParser {

    static func parse(epubURL: URL) throws -> ParsedEPUB {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-epub-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Unzip using macOS built-in /usr/bin/unzip
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        proc.arguments = ["-q", "-o", epubURL.path, "-d", tempDir.path]
        let pipe = Pipe()
        proc.standardError = pipe
        try proc.run()
        proc.waitUntilExit()

        guard proc.terminationStatus == 0 || proc.terminationStatus == 1 else {
            throw NSError(domain: "SeekerEPUB", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Could not extract EPUB archive."
            ])
        }

        // 1. Locate OPF via META-INF/container.xml
        let containerURL = tempDir.appendingPathComponent("META-INF/container.xml")
        let opfRelativePath: String
        if let containerData = try? Data(contentsOf: containerURL),
           let parsedPath = ContainerXMLDelegate.parse(data: containerData) {
            opfRelativePath = parsedPath
        } else if let fallbackOPF = findFirstOPF(in: tempDir) {
            opfRelativePath = fallbackOPF.path.replacingOccurrences(of: tempDir.path + "/", with: "")
        } else {
            throw NSError(domain: "SeekerEPUB", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "No OPF package document found inside EPUB."
            ])
        }

        let opfURL = tempDir.appendingPathComponent(opfRelativePath)
        let opfDir = opfURL.deletingLastPathComponent()
        let opfData = try Data(contentsOf: opfURL)
        let opf = OPFParserDelegate.parse(data: opfData)

        let bookTitle = opf.title?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? epubURL.deletingPathExtension().lastPathComponent
        let bookAuthor = opf.author?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? "Unknown Author"

        // 2. Resolve cover image
        var coverData: Data? = nil
        if let coverHref = opf.coverHref {
            let decoded = coverHref.removingPercentEncoding ?? coverHref
            let url = opfDir.appendingPathComponent(decoded)
            coverData = try? Data(contentsOf: url)
        }
        if coverData == nil {
            // Fallback: find any image manifest item with "cover" in id or href
            for item in opf.manifest.values {
                if item.mediaType.hasPrefix("image/"),
                   (item.id.lowercased().contains("cover") || item.href.lowercased().contains("cover")) {
                    let decoded = item.href.removingPercentEncoding ?? item.href
                    if let d = try? Data(contentsOf: opfDir.appendingPathComponent(decoded)) {
                        coverData = d
                        break
                    }
                }
            }
        }

        // 3. Parse Table of Contents titles (NCX or EPUB 3 Nav)
        var tocTitlesByHref: [String: String] = [:]
        if let ncxHref = opf.ncxHref {
            let decoded = ncxHref.removingPercentEncoding ?? ncxHref
            if let data = try? Data(contentsOf: opfDir.appendingPathComponent(decoded)) {
                tocTitlesByHref = NCXParserDelegate.parse(data: data)
            }
        }
        if tocTitlesByHref.isEmpty, let navHref = opf.navHref {
            let decoded = navHref.removingPercentEncoding ?? navHref
            if let html = try? String(contentsOf: opfDir.appendingPathComponent(decoded), encoding: .utf8) {
                tocTitlesByHref = parseNavLinks(html: html)
            }
        }

        // 4. Parse spine chapters
        var chapters: [EPUBChapter] = []
        for (idx, itemID) in opf.spineIDRefs.enumerated() {
            guard let item = opf.manifest[itemID] else { continue }
            let lowerType = item.mediaType.lowercased()
            guard lowerType.contains("html") || lowerType.contains("xml") else { continue }

            let decodedHref = item.href.removingPercentEncoding ?? item.href
            let fileURL = opfDir.appendingPathComponent(decodedHref)
            guard let rawHTML = (try? String(contentsOf: fileURL, encoding: .utf8))
                ?? (try? String(contentsOf: fileURL, encoding: .isoLatin1)) else {
                continue
            }

            let (extractedTitle, blocks) = extractBlocks(from: rawHTML, chapterIndex: idx)
            guard !blocks.isEmpty else { continue }

            let normalizedHref = normalizeHref(decodedHref)
            let chapterTitle = tocTitlesByHref[normalizedHref]
                ?? tocTitlesByHref[URL(fileURLWithPath: decodedHref).lastPathComponent]
                ?? extractedTitle
                ?? "Chapter \(chapters.count + 1)"

            chapters.append(EPUBChapter(
                id: "\(idx)-\(itemID)",
                index: chapters.count,
                title: chapterTitle,
                href: decodedHref,
                blocks: blocks
            ))
        }

        if chapters.isEmpty {
            chapters.append(EPUBChapter(
                id: "empty-0",
                index: 0,
                title: bookTitle,
                href: "",
                blocks: [.paragraph(id: "empty-p", text: "This book did not contain readable XHTML text chapters (it may be DRM-protected or image-only).")]
            ))
        }

        return ParsedEPUB(
            title: bookTitle,
            author: bookAuthor,
            coverImageData: coverData,
            chapters: chapters
        )
    }

    private static func findFirstOPF(in dir: URL) -> URL? {
        guard let enumerator = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { return nil }
        for case let url as URL in enumerator {
            if url.pathExtension.lowercased() == "opf" { return url }
        }
        return nil
    }

    private static func normalizeHref(_ href: String) -> String {
        let noFragment = href.components(separatedBy: "#").first ?? href
        return (noFragment.removingPercentEncoding ?? noFragment).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    private static func parseNavLinks(html: String) -> [String: String] {
        var result: [String: String] = [:]
        let pattern = #"<a[^>]*href\s*=\s*["']([^"']+)["'][^>]*>([\s\S]*?)</a>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return result }
        let ns = html as NSString
        for match in regex.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            let href = normalizeHref(ns.substring(with: match.range(at: 1)))
            let rawText = ns.substring(with: match.range(at: 2))
            let cleanText = cleanHTMLText(rawText)
            if !href.isEmpty && !cleanText.isEmpty && result[href] == nil {
                result[href] = cleanText
                let lastComp = URL(fileURLWithPath: href).lastPathComponent
                if result[lastComp] == nil { result[lastComp] = cleanText }
            }
        }
        return result
    }

    // MARK: - Clean XHTML -> E-Ink Typography Blocks

    private static func extractBlocks(from html: String, chapterIndex: Int) -> (String?, [EPUBBlock]) {
        // Extract body if present
        var working = html
        if let bodyRange = working.range(of: #"<body[^>]*>([\s\S]*?)</body>"#, options: [.regularExpression, .caseInsensitive]) {
            working = String(working[bodyRange])
        }

        // Remove scripts, styles, svg, head
        for tag in ["script", "style", "head", "nav"] {
            working = working.replacingOccurrences(
                of: "<\(tag)[^>]*>[\\s\\S]*?</\(tag)>",
                with: "",
                options: [.regularExpression, .caseInsensitive]
            )
        }

        // Extract block-level elements in document order
        let blockPattern = #"<(h1|h2|h3|h4|p|blockquote|li|hr|div)(?:\s[^>]*)?>([\s\S]*?)</\1>|<hr\s*/?>"#
        guard let regex = try? NSRegularExpression(pattern: blockPattern, options: [.caseInsensitive]) else {
            let fallback = cleanHTMLText(working)
            return (nil, fallback.isEmpty ? [] : [.paragraph(id: "c\(chapterIndex)-0", text: fallback)])
        }

        let ns = working as NSString
        let matches = regex.matches(in: working, range: NSRange(location: 0, length: ns.length))
        var blocks: [EPUBBlock] = []
        var firstHeading: String? = nil

        for (i, match) in matches.enumerated() {
            let fullMatch = ns.substring(with: match.range)
            if fullMatch.lowercased().hasPrefix("<hr") {
                blocks.append(.divider(id: "c\(chapterIndex)-d\(i)"))
                continue
            }

            let tag = ns.substring(with: match.range(at: 1)).lowercased()
            let inner = ns.substring(with: match.range(at: 2))

            // Skip wrapper divs that contain nested block tags
            if tag == "div" && inner.range(of: #"<(p|h1|h2|h3|h4|div|blockquote)\b"#, options: [.regularExpression, .caseInsensitive]) != nil {
                continue
            }

            let text = cleanHTMLText(inner)
            guard !text.isEmpty else { continue }

            switch tag {
            case "h1":
                if firstHeading == nil { firstHeading = text }
                blocks.append(.heading(id: "c\(chapterIndex)-h\(i)", level: 1, text: text))
            case "h2":
                if firstHeading == nil { firstHeading = text }
                blocks.append(.heading(id: "c\(chapterIndex)-h\(i)", level: 2, text: text))
            case "h3", "h4":
                if firstHeading == nil { firstHeading = text }
                blocks.append(.heading(id: "c\(chapterIndex)-h\(i)", level: 3, text: text))
            case "blockquote":
                blocks.append(.quote(id: "c\(chapterIndex)-q\(i)", text: text))
            case "li":
                blocks.append(.paragraph(id: "c\(chapterIndex)-li\(i)", text: "• " + text))
            default:
                blocks.append(.paragraph(id: "c\(chapterIndex)-p\(i)", text: text))
            }
        }

        // Fallback if chapter used non-standard tags
        if blocks.isEmpty {
            let plain = cleanHTMLText(working)
            if !plain.isEmpty {
                let paras = plain.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                for (i, p) in paras.enumerated() {
                    blocks.append(.paragraph(id: "c\(chapterIndex)-fp\(i)", text: p))
                }
            }
        }

        return (firstHeading, blocks)
    }

    private static func cleanHTMLText(_ raw: String) -> String {
        var s = raw
        s = s.replacingOccurrences(of: #"<br\s*/?>"#, with: "\n", options: [.regularExpression, .caseInsensitive])
        s = s.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        s = decodeHTMLEntities(s)
        // Collapse horizontal whitespace while keeping deliberate line breaks
        s = s.replacingOccurrences(of: #"[ \t\r]+"#, with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: #"\n\s*\n+"#, with: "\n", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeHTMLEntities(_ str: String) -> String {
        var s = str
        let map: [(String, String)] = [
            ("&nbsp;", " "),
            ("&amp;", "&"),
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&apos;", "'"),
            ("&#39;", "'"),
            ("&mdash;", "—"),
            ("&ndash;", "–"),
            ("&hellip;", "…"),
            ("&lsquo;", "‘"),
            ("&rsquo;", "’"),
            ("&ldquo;", "“"),
            ("&rdquo;", "”"),
            ("&copy;", "©"),
            ("&times;", "×")
        ]
        for (entity, rep) in map {
            if s.contains(entity) { s = s.replacingOccurrences(of: entity, with: rep) }
        }
        // Numeric entities &#NNN; and &#xHHH;
        if s.contains("&#"), let regex = try? NSRegularExpression(pattern: #"&#(x?[0-9A-Fa-f]+);"#) {
            let ns = s as NSString
            let matches = regex.matches(in: s, range: NSRange(location: 0, length: ns.length)).reversed()
            for m in matches {
                let codeStr = ns.substring(with: m.range(at: 1))
                let val: UInt32?
                if codeStr.lowercased().hasPrefix("x") {
                    val = UInt32(codeStr.dropFirst(), radix: 16)
                } else {
                    val = UInt32(codeStr, radix: 10)
                }
                if let v = val, let scalar = UnicodeScalar(v) {
                    s = (s as NSString).replacingCharacters(in: m.range, with: String(scalar))
                }
            }
        }
        return s
    }
}

// MARK: - XML Delegates

private final class ContainerXMLDelegate: NSObject, XMLParserDelegate {
    var fullPath: String?

    static func parse(data: Data) -> String? {
        let d = ContainerXMLDelegate()
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        return d.fullPath
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        if elementName.lowercased().hasSuffix("rootfile"), let path = attributeDict["full-path"] {
            fullPath = path
        }
    }
}

private struct OPFManifestItem {
    let id: String
    let href: String
    let mediaType: String
    let properties: String
}

private final class OPFParserDelegate: NSObject, XMLParserDelegate {
    var title: String?
    var author: String?
    var coverMetaID: String?
    var manifest: [String: OPFManifestItem] = [:]
    var spineIDRefs: [String] = []
    var spineTOCAttr: String?

    private var currentElement = ""
    private var currentText = ""

    var coverHref: String? {
        // EPUB 3 cover-image property
        if let item = manifest.values.first(where: { $0.properties.contains("cover-image") }) {
            return item.href
        }
        // EPUB 2 <meta name="cover" content="id">
        if let id = coverMetaID, let item = manifest[id] {
            return item.href
        }
        return nil
    }

    var ncxHref: String? {
        if let tocID = spineTOCAttr, let item = manifest[tocID] {
            return item.href
        }
        return manifest.values.first(where: { $0.mediaType.contains("dtbncx") })?.href
    }

    var navHref: String? {
        manifest.values.first(where: { $0.properties.split(separator: " ").contains("nav") })?.href
    }

    static func parse(data: Data) -> OPFParserDelegate {
        let d = OPFParserDelegate()
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        return d
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let local = elementName.components(separatedBy: ":").last?.lowercased() ?? elementName.lowercased()
        currentElement = local
        currentText = ""

        switch local {
        case "meta":
            if attributeDict["name"]?.lowercased() == "cover", let content = attributeDict["content"] {
                coverMetaID = content
            }
        case "item":
            if let id = attributeDict["id"], let href = attributeDict["href"] {
                manifest[id] = OPFManifestItem(
                    id: id,
                    href: href,
                    mediaType: attributeDict["media-type"] ?? "",
                    properties: attributeDict["properties"] ?? ""
                )
            }
        case "spine":
            spineTOCAttr = attributeDict["toc"]
        case "itemref":
            if let idref = attributeDict["idref"], attributeDict["linear"]?.lowercased() != "no" {
                spineIDRefs.append(idref)
            }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let local = elementName.components(separatedBy: ":").last?.lowercased() ?? elementName.lowercased()
        let trimmed = currentText.trimmingCharacters(in: .whitespacesAndNewlines)
        if local == "title" && title == nil && !trimmed.isEmpty {
            title = trimmed
        } else if local == "creator" && author == nil && !trimmed.isEmpty {
            author = trimmed
        }
        currentElement = ""
        currentText = ""
    }
}

private final class NCXParserDelegate: NSObject, XMLParserDelegate {
    var titlesByHref: [String: String] = [:]
    private var inNavLabel = false
    private var inText = false
    private var currentLabel = ""

    static func parse(data: Data) -> [String: String] {
        let d = NCXParserDelegate()
        let p = XMLParser(data: data)
        p.delegate = d
        p.parse()
        return d.titlesByHref
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let local = elementName.components(separatedBy: ":").last?.lowercased() ?? elementName.lowercased()
        if local == "navlabel" {
            inNavLabel = true
            currentLabel = ""
        } else if local == "text" && inNavLabel {
            inText = true
        } else if local == "content", let src = attributeDict["src"] {
            let noFrag = (src.components(separatedBy: "#").first ?? src).removingPercentEncoding ?? src
            let clean = currentLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                if titlesByHref[noFrag] == nil { titlesByHref[noFrag] = clean }
                let file = URL(fileURLWithPath: noFrag).lastPathComponent
                if titlesByHref[file] == nil { titlesByHref[file] = clean }
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inText { currentLabel += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let local = elementName.components(separatedBy: ":").last?.lowercased() ?? elementName.lowercased()
        if local == "text" { inText = false }
        if local == "navlabel" { inNavLabel = false }
    }
}

private extension String {
    var nonEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

// MARK: - Native PDF Book Parser (PDFKit)

enum PDFBookParser {
    static func parse(pdfURL: URL) throws -> ParsedEPUB {
        guard let doc = PDFDocument(url: pdfURL) else {
            throw NSError(domain: "SeekerPDF", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to open PDF file"])
        }

        let attrs = doc.documentAttributes ?? [:]
        let rawTitle = (attrs[PDFDocumentAttribute.titleAttribute] as? String)?.nonEmpty
        let title = rawTitle ?? pdfURL.deletingPathExtension().lastPathComponent
        let author = (attrs[PDFDocumentAttribute.authorAttribute] as? String)?.nonEmpty ?? "PDF Document"

        // Render first page as a crisp e-ink book cover thumbnail
        var coverData: Data? = nil
        if let firstPage = doc.page(at: 0) {
            let thumb = firstPage.thumbnail(of: NSSize(width: 420, height: 600), for: .cropBox)
            if let tiff = thumb.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff) {
                coverData = rep.representation(using: .png, properties: [:])
            }
        }

        // Group PDF pages into readable chapters (10 pages per section or per outline item if small)
        let pageCount = doc.pageCount
        let groupSize = pageCount <= 20 ? 1 : 8
        var chapters: [EPUBChapter] = []

        var p = 0
        var chIdx = 0
        while p < pageCount {
            let end = min(p + groupSize, pageCount)
            var blocks: [EPUBBlock] = []
            for pageIdx in p..<end {
                guard let page = doc.page(at: pageIdx),
                      let raw = page.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !raw.isEmpty else { continue }

                if groupSize > 1 {
                    blocks.append(.heading(id: "pdf-\(pageIdx)-h", level: 3, text: "Page \(pageIdx + 1)"))
                }
                let paragraphs = raw.components(separatedBy: "\n\n")
                for (pi, para) in paragraphs.enumerated() {
                    let cleaned = para
                        .replacingOccurrences(of: "\n", with: " ")
                        .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    if !cleaned.isEmpty {
                        blocks.append(.paragraph(id: "pdf-\(pageIdx)-\(pi)", text: cleaned))
                    }
                }
            }
            if !blocks.isEmpty {
                let chTitle = groupSize == 1 ? "Page \(p + 1)" : "Pages \(p + 1)–\(end)"
                chapters.append(EPUBChapter(
                    id: "pdf-ch-\(chIdx)",
                    index: chIdx,
                    title: chTitle,
                    href: "",
                    blocks: blocks
                ))
                chIdx += 1
            }
            p = end
        }

        if chapters.isEmpty {
            chapters = [EPUBChapter(
                id: "pdf-empty",
                index: 0,
                title: title,
                href: "",
                blocks: [.paragraph(id: "pdf-empty-p", text: "This PDF appears to contain scanned images without embedded selectable text.")]
            )]
        }

        return ParsedEPUB(title: title, author: author, coverImageData: coverData, chapters: chapters)
    }
}
