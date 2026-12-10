import Foundation
import Testing
@testable import SeekerCore

struct ConfigTests {

    @Test func parseAndSerializeRoundTripAndClamping() {
        let input = """
        # Custom comment
        theme = ink-night
        app-icon = telescope-dawn
        font = new-york
        font-size = 99
        line-spacing = 1.62
        column-width = 200
        paper-warmth = 0.22
        paper-grain = -0.5
        notes-folder = ~/Notes/Test
        library-folder = ~/Books/Test
        linked-books-folder = /tmp/books
        last-opened-book = book-42
        typewriter-model = retro1980s
        typewriter-sound = yes
        typewriter-haptics = false
        auto-save = 0
        reader-paged = on
        show-bible-tab = false
        """

        let cfg = SeekerConfig.parse(input)
        #expect(cfg.themeID == "ink-night")
        #expect(cfg.appIconKey == "telescope-night")
        #expect(cfg.fontKey == "new-york")
        #expect(cfg.fontSize == 30.0)
        #expect(abs(cfg.lineSpacing - 1.62) < 0.001)
        #expect(cfg.columnWidth == 480.0)
        #expect(abs(cfg.paperWarmth - 0.22) < 0.001)
        #expect(abs(cfg.paperGrain - 0.0) < 0.001)
        #expect(cfg.notesFolder == "~/Notes/Test")
        #expect(cfg.libraryFolder == "~/Books/Test")
        #expect(cfg.linkedBooksFolder == "/tmp/books")
        #expect(cfg.lastOpenedBookID == "book-42")
        #expect(cfg.typewriterModel == "retro1980s")
        #expect(cfg.typewriterSoundEnabled == true)
        #expect(cfg.typewriterHapticsEnabled == false)
        #expect(cfg.autoSave == false)
        #expect(cfg.readerPagedMode == true)
        #expect(cfg.showBibleTab == false)

        let serialized = cfg.serialize()
        let reparsed = SeekerConfig.parse(serialized)
        #expect(reparsed == cfg)
    }

    @Test func readingWidthDefaultsPresetsAndUpperClamping() {
        let defaults = SeekerConfig()
        #expect(defaults.columnWidth == 920.0)
        #expect(defaults.appIconKey == "lens-dark")
        #expect(defaults.showBibleTab == true)
        #expect(defaults.typewriterHapticsEnabled == true)

        let wideCfg = SeekerConfig.parse("column-width = 1440\n")
        #expect(wideCfg.columnWidth == 1440.0)
        #expect(ReadingWidthPreset.isFullWidth(wideCfg.columnWidth))
        #expect(ReadingWidthPreset.nearest(to: wideCfg.columnWidth) == .full)

        let clampedHigh = SeekerConfig.parse("column-width = 2500\n")
        #expect(clampedHigh.columnWidth == 1600.0)

        #expect(ReadingWidthPreset.nearest(to: 680) == .narrow)
        #expect(ReadingWidthPreset.nearest(to: 860) == .medium)
        #expect(ReadingWidthPreset.nearest(to: 1040) == .wide)
    }

    @Test func serializeUsesPOSIXDecimalSeparator() {
        var cfg = SeekerConfig()
        cfg.lineSpacing = 1.62
        cfg.paperWarmth = 0.22
        cfg.paperGrain = 0.45

        let serialized = cfg.serialize()
        #expect(serialized.contains("line-spacing = 1.62"))
        #expect(serialized.contains("paper-warmth = 0.22"))
        #expect(serialized.contains("paper-grain = 0.45"))
        #expect(!serialized.contains("1,62"))
    }

    @Test func loadCreatesDefaultsWhenMissingAndDoesNotOverwriteUnreadableExistingFile() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("seeker-config-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Missing file -> creates defaults on disk
        let missingURL = tempDir.appendingPathComponent("config")
        let created = SeekerConfig.load(from: missingURL)
        #expect(created == SeekerConfig())
        #expect(FileManager.default.fileExists(atPath: missingURL.path))

        // Existing path that fails String(contentsOf:) (e.g. a directory at config path) -> must NOT overwrite
        let dirAsConfigURL = tempDir.appendingPathComponent("dir-config", isDirectory: true)
        try FileManager.default.createDirectory(at: dirAsConfigURL, withIntermediateDirectories: true)
        let sentinel = dirAsConfigURL.appendingPathComponent("keep.txt")
        try "keep".write(to: sentinel, atomically: true, encoding: .utf8)

        let fallback = SeekerConfig.load(from: dirAsConfigURL)
        #expect(fallback == SeekerConfig())
        var isDir: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: dirAsConfigURL.path, isDirectory: &isDir) && isDir.boolValue)
        #expect(FileManager.default.fileExists(atPath: sentinel.path))
    }
}
