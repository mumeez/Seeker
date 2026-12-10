import SwiftUI
import AppKit
import UniformTypeIdentifiers
import SeekerCore

struct LibraryView: View {
    @Bindable var store: SeekerStore
    @State private var isDropTargeted = false
    @State private var hoveredDropFolderID: String? = nil
    @State private var isHoveringAllBooksDrop = false
    @State private var showNewFolderPopover = false
    @State private var newFolderName = ""
    @State private var pendingBookForNewFolder: BookRecord? = nil
    @State private var renamingFolder: BookFolder? = nil
    @State private var renameFolderDraft = ""

    private let gridColumns = [
        GridItem(.adaptive(minimum: 156, maximum: 190), spacing: 26)
    ]

    var body: some View {
        ZStack {
            store.theme.paper.ignoresSafeArea()

            VStack(spacing: 0) {
                // Clean E-Ink Library Header
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Library")
                            .font(store.font.swiftUIFont(size: 26, weight: .bold))
                            .foregroundStyle(store.theme.ink)
                        HStack(spacing: 8) {
                            Text("\(store.books.count) \(store.books.count == 1 ? "book" : "books")")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)
                            if !store.linkedBooksFolderPath.isEmpty {
                                let folderName = URL(fileURLWithPath: store.linkedBooksFolderPath).lastPathComponent
                                Button {
                                    store.rescanLinkedBooksFolder(silent: false)
                                } label: {
                                    Label("Linked: \(folderName)", systemImage: "arrow.triangle.2.circlepath")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(store.theme.accent)
                                }
                                .buttonStyle(.plain)
                                .help("Click to rescan \(store.linkedBooksFolderPath)")
                            }
                        }
                    }

                    Spacer()

                    if let recent = store.lastOpenedBook {
                        Button {
                            store.openBook(recent)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "book.fill")
                                    .font(.caption2)
                                Text("Continue: \(recent.title)")
                                    .font(.caption.weight(.medium))
                                    .lineLimit(1)
                                    .frame(maxWidth: 150)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(store.theme.surface)
                            .foregroundStyle(store.theme.ink)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help("Resume \(recent.title) (\(recent.progressPercent)%)")
                    }

                    if !store.books.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption)
                                .foregroundStyle(store.theme.inkMuted)
                            TextField("Search books…", text: $store.librarySearchQuery)
                                .textFieldStyle(.plain)
                                .font(.callout)
                                .foregroundStyle(store.theme.ink)
                                .frame(width: 155)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(store.theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                    }

                    Menu {
                        Button {
                            store.promptAddBooks()
                        } label: {
                            Label("Add Book Files or Folder…", systemImage: "doc.badge.plus")
                        }

                        Button {
                            store.promptImportBooksFolder()
                        } label: {
                            Label("Import Folder of Books…", systemImage: "folder.badge.plus")
                        }

                        Divider()

                        Button {
                            store.promptLinkBooksFolder()
                        } label: {
                            Label(
                                store.linkedBooksFolderPath.isEmpty ? "Link E-Book Folder…" : "Change Linked E-Book Folder…",
                                systemImage: "link.badge.plus"
                            )
                        }

                        if !store.linkedBooksFolderPath.isEmpty {
                            Button {
                                store.rescanLinkedBooksFolder(silent: false)
                            } label: {
                                Label("Rescan Linked Folder", systemImage: "arrow.clockwise")
                            }

                            Button(role: .destructive) {
                                store.unlinkBooksFolder()
                            } label: {
                                Label("Unlink E-Book Folder", systemImage: "link.badge.minus")
                            }
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 32, height: 32)
                            .background(store.theme.accent)
                            .foregroundStyle(store.theme.accentForeground)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Add Books or Link E-Book Folder")
                }
                .padding(.top, 56)
                .padding(.horizontal, 44)
                .padding(.bottom, store.books.isEmpty ? 22 : 14)

                // Minimal E-Ink Format Filter Pills & Sort Control
                if !store.books.isEmpty {
                    HStack(spacing: 12) {
                        HStack(spacing: 4) {
                            ForEach(LibraryFormatFilter.allCases) { format in
                                let isSelected = store.libraryFormatFilter == format
                                Button {
                                    store.libraryFormatFilter = format
                                } label: {
                                    Text(format.rawValue)
                                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .monospaced))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(isSelected ? store.theme.accent : store.theme.surface)
                                        .foregroundStyle(isSelected ? store.theme.accentForeground : store.theme.inkMuted)
                                        .clipShape(Capsule())
                                        .overlay(
                                            Capsule()
                                                .stroke(isSelected ? store.theme.accent : store.theme.border, lineWidth: 1)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Spacer()

                        if store.filteredBooks.count != store.books.count {
                            Text("\(store.filteredBooks.count) shown")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(store.theme.inkMuted)
                        }

                        HStack(spacing: 5) {
                            Menu {
                                ForEach(LibrarySortOrder.allCases) { order in
                                    Button {
                                        store.setLibrarySortOrder(order)
                                    } label: {
                                        if store.librarySortOrder == order {
                                            Label(order.rawValue, systemImage: "checkmark")
                                        } else {
                                            Text(order.rawValue)
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "arrow.up.arrow.down")
                                        .font(.system(size: 10))
                                        .foregroundStyle(store.theme.inkMuted)
                                    Text(store.librarySortOrder.rawValue)
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                        .foregroundStyle(store.theme.ink)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(store.theme.surface)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                            }
                            .menuStyle(.borderlessButton)
                            .menuIndicator(.hidden)
                            .fixedSize()
                            .help("Sort Library")

                            Button {
                                store.librarySortAscending.toggle()
                            } label: {
                                Image(systemName: store.librarySortAscending ? "arrow.up" : "arrow.down")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(store.theme.ink)
                                    .frame(width: 24, height: 24)
                                    .background(store.theme.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(store.theme.border, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .help(store.librarySortAscending ? "Ascending (click to reverse)" : "Descending (click to reverse)")
                        }
                    }
                    .padding(.horizontal, 44)
                    .padding(.bottom, 10)

                    // Folders / Collections Bar (supports click-to-filter & drag-and-drop book assignment)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            folderPill(
                                title: "All Books",
                                count: store.bookCount(inFolderID: nil),
                                isSelected: store.selectedFolderID == nil,
                                isDropTargeted: isHoveringAllBooksDrop
                            ) {
                                store.selectedFolderID = nil
                            }
                            .onDrop(of: [.plainText], isTargeted: $isHoveringAllBooksDrop) { providers in
                                handleBookDrop(providers: providers, toFolderID: nil)
                            }

                            ForEach(store.bookFolders) { folder in
                                let isSelected = store.selectedFolderID == folder.id
                                let isDropTarget = hoveredDropFolderID == folder.id
                                folderPill(
                                    title: folder.name,
                                    count: store.bookCount(inFolderID: folder.id),
                                    isSelected: isSelected,
                                    isDropTargeted: isDropTarget,
                                    systemImage: "folder"
                                ) {
                                    store.selectedFolderID = folder.id
                                }
                                .contextMenu {
                                    Button("Rename Folder…") {
                                        renamingFolder = folder
                                        renameFolderDraft = folder.name
                                    }
                                    Divider()
                                    Button("Delete Folder", role: .destructive) {
                                        store.deleteBookFolder(id: folder.id)
                                    }
                                }
                                .onDrop(
                                    of: [.plainText],
                                    isTargeted: Binding(
                                        get: { hoveredDropFolderID == folder.id },
                                        set: { targeted in
                                            if targeted {
                                                hoveredDropFolderID = folder.id
                                            } else if hoveredDropFolderID == folder.id {
                                                hoveredDropFolderID = nil
                                            }
                                        }
                                    )
                                ) { providers in
                                    handleBookDrop(providers: providers, toFolderID: folder.id)
                                }
                            }

                            Button {
                                pendingBookForNewFolder = nil
                                newFolderName = ""
                                showNewFolderPopover = true
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "folder.badge.plus")
                                        .font(.system(size: 10.5))
                                    Text("New Folder")
                                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4.5)
                                .background(store.theme.paper)
                                .foregroundStyle(store.theme.inkMuted)
                                .clipShape(Capsule())
                                .overlay(
                                    Capsule()
                                        .stroke(store.theme.border, style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                                )
                            }
                            .buttonStyle(.plain)
                            .popover(isPresented: $showNewFolderPopover, arrowEdge: .bottom) {
                                newFolderPopoverContent
                            }
                        }
                        .padding(.horizontal, 44)
                    }
                    .padding(.bottom, 12)
                }

                Rectangle()
                    .fill(store.theme.border.opacity(0.8))
                    .frame(height: 1)
                    .padding(.horizontal, 44)

                // Live Import Progress or Post-Import Summary Banner
                if store.isImportingBook {
                    importProgressBanner
                        .padding(.horizontal, 44)
                        .padding(.top, 14)
                } else if let summary = store.lastImportSummary {
                    importSummaryBanner(summary)
                        .padding(.horizontal, 44)
                        .padding(.top, 14)
                }

                // Missing Linked Books Banner (never auto-deletes silently)
                if store.showMissingLinkedBooksBanner && store.missingLinkedBookCount > 0 {
                    missingLinkedBooksBanner
                        .padding(.horizontal, 44)
                        .padding(.top, 12)
                }

                // Book Grid or Minimal Empty State
                if store.filteredBooks.isEmpty {
                    emptyLibraryView
                } else {
                    ScrollView {
                        LazyVGrid(columns: gridColumns, alignment: .leading, spacing: 30) {
                            ForEach(store.filteredBooks) { book in
                                BookCoverCard(book: book, store: store)
                                    .onTapGesture {
                                        store.openBook(book)
                                    }
                                    .onDrag {
                                        NSItemProvider(object: book.id as NSString)
                                    }
                                    .contextMenu {
                                        Button("Read") { store.openBook(book) }
                                        Button("Reveal File in Finder") {
                                            let url = store.resolvedBookURL(for: book)
                                            NSWorkspace.shared.activateFileViewerSelecting([url])
                                        }
                                        Divider()
                                        Menu("Move to Folder") {
                                            if book.folderID != nil {
                                                Button("Remove from Folder") {
                                                    store.moveBook(book, toFolderID: nil)
                                                }
                                                Divider()
                                            }
                                            ForEach(store.bookFolders) { folder in
                                                Button {
                                                    store.moveBook(book, toFolderID: folder.id)
                                                } label: {
                                                    if book.folderID == folder.id {
                                                        Label(folder.name, systemImage: "checkmark")
                                                    } else {
                                                        Text(folder.name)
                                                    }
                                                }
                                            }
                                            if !store.bookFolders.isEmpty {
                                                Divider()
                                            }
                                            Button("New Folder…") {
                                                pendingBookForNewFolder = book
                                                newFolderName = ""
                                                showNewFolderPopover = true
                                            }
                                        }
                                        Divider()
                                        Button("Remove from Library", role: .destructive) {
                                            store.removeBook(book)
                                        }
                                    }
                            }
                        }
                        .padding(.horizontal, 44)
                        .padding(.top, 28)
                        .padding(.bottom, 64)
                    }
                }
            }

            if isDropTargeted {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(store.theme.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                    .background(store.theme.selection.opacity(0.25))
                    .padding(24)
                    .overlay {
                        VStack(spacing: 8) {
                            Image(systemName: "book.closed")
                                .font(.system(size: 32, weight: .light))
                            Text("Drop EPUB, PDF, TXT files or a folder of books")
                                .font(store.font.swiftUIFont(size: 18, weight: .semibold))
                        }
                        .foregroundStyle(store.theme.ink)
                    }
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
        .sheet(item: $renamingFolder) { folder in
            VStack(alignment: .leading, spacing: 14) {
                Text("Rename Folder")
                    .font(.headline)
                    .foregroundStyle(store.theme.ink)
                TextField("Folder name", text: $renameFolderDraft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        commitRename(folder)
                    }
                HStack {
                    Spacer()
                    Button("Cancel") {
                        renamingFolder = nil
                    }
                    Button("Rename") {
                        commitRename(folder)
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(renameFolderDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(20)
            .frame(width: 300)
            .background(store.theme.paper)
        }
    }

    private func commitRename(_ folder: BookFolder) {
        let trimmed = renameFolderDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.renameBookFolder(id: folder.id, to: trimmed)
        renamingFolder = nil
    }

    private func folderPill(
        title: String,
        count: Int,
        isSelected: Bool,
        isDropTargeted: Bool,
        systemImage: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 10))
                }
                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .monospaced))
                    .lineLimit(1)
                Text("\(count)")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        Capsule()
                            .fill(isSelected ? store.theme.accentForeground.opacity(0.22) : store.theme.border.opacity(0.45))
                    )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4.5)
            .background(isDropTargeted ? store.theme.selection : (isSelected ? store.theme.accent : store.theme.surface))
            .foregroundStyle(isSelected && !isDropTargeted ? store.theme.accentForeground : store.theme.ink)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isDropTargeted || isSelected ? store.theme.accent : store.theme.border, lineWidth: isDropTargeted ? 1.8 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var newFolderPopoverContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(pendingBookForNewFolder != nil ? "New Folder for Book" : "New E-Book Folder")
                .font(.caption.weight(.semibold))
            TextField("e.g. Theology, Fiction, Study…", text: $newFolderName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 210)
                .onSubmit { commitNewFolder() }
            HStack {
                Spacer()
                Button("Cancel") {
                    pendingBookForNewFolder = nil
                    showNewFolderPopover = false
                }
                .controlSize(.small)
                Button("Create") {
                    commitNewFolder()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(newFolderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(14)
    }

    private func commitNewFolder() {
        let trimmed = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let folder = store.createBookFolder(named: trimmed) {
            if let book = pendingBookForNewFolder {
                store.moveBook(book, toFolderID: folder.id)
            } else {
                store.selectedFolderID = folder.id
            }
        }
        pendingBookForNewFolder = nil
        newFolderName = ""
        showNewFolderPopover = false
    }

    private func handleBookDrop(providers: [NSItemProvider], toFolderID folderID: String?) -> Bool {
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: NSString.self) }) else {
            return false
        }
        _ = provider.loadObject(ofClass: NSString.self) { item, _ in
            guard let bookID = item as? String else { return }
            DispatchQueue.main.async {
                store.moveBook(id: bookID, toFolderID: folderID)
            }
        }
        return true
    }

    private var importProgressBanner: some View {
        HStack(spacing: 12) {
            if store.importTotalCount > 0 {
                ProgressView(
                    value: Double(store.importProcessedCount),
                    total: Double(max(1, store.importTotalCount))
                )
                .progressViewStyle(.linear)
                .tint(store.theme.accent)
                .frame(width: 140)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .tint(store.theme.accent)
            }

            Text(store.importProgressText ?? "Importing books…")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(store.theme.ink)
                .lineLimit(1)

            Spacer()

            Button("Cancel") {
                store.cancelBookImport()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(store.theme.inkMuted)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(store.theme.paper)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(store.theme.border, lineWidth: 1))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(store.theme.border, lineWidth: 1))
    }

    private func importSummaryBanner(_ summary: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle")
                .font(.caption)
                .foregroundStyle(store.theme.accent)

            Text(summary)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(store.theme.ink)
                .lineLimit(2)

            Spacer()

            Button {
                store.dismissImportSummary()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(store.theme.inkMuted)
                    .padding(4)
            }
            .buttonStyle(.plain)
            .help("Dismiss")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(store.theme.border, lineWidth: 1))
    }

    private var missingLinkedBooksBanner: some View {
        let count = store.missingLinkedBookCount
        let bookWord = count == 1 ? "linked book is" : "linked books are"
        return HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(store.theme.accent)

            Text("\(count) \(bookWord) no longer on disk")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(store.theme.ink)
                .lineLimit(2)

            Spacer()

            Button("Remove Missing") {
                store.removeMissingLinkedBooks()
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(store.theme.accent)
            .foregroundStyle(store.theme.accentForeground)
            .clipShape(RoundedRectangle(cornerRadius: 6))

            Button {
                store.dismissMissingLinkedBooksBanner()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(store.theme.inkMuted)
                    .padding(4)
            }
            .buttonStyle(.plain)
            .help("Dismiss")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(store.theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(store.theme.border, lineWidth: 1))
    }

    private var emptyLibraryView: some View {
        VStack(spacing: 14) {
            Spacer()
            if store.books.isEmpty && store.isImportingBook {
                ProgressView()
                    .controlSize(.regular)
                    .tint(store.theme.accent)

                Text("Loading your library…")
                    .font(store.font.swiftUIFont(size: 21, weight: .semibold))
                    .foregroundStyle(store.theme.ink)

                Text(store.importProgressText ?? "Scanning folder for books…")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(store.theme.inkMuted)
            } else {
                Image(systemName: "books.vertical")
                    .font(.system(size: 38, weight: .ultraLight))
                    .foregroundStyle(store.theme.inkMuted)

                Text(store.books.isEmpty ? "Your shelf is quiet." : "No matching books.")
                    .font(store.font.swiftUIFont(size: 21, weight: .semibold))
                    .foregroundStyle(store.theme.ink)

                Text(store.books.isEmpty
                     ? "Add EPUB, PDF, or text files, link your e-book folder, or drag books onto this page."
                     : "Try a different title, author, or format filter.")
                    .font(.callout)
                    .foregroundStyle(store.theme.inkMuted)

                if !store.books.isEmpty && (store.libraryFormatFilter != .all || !store.librarySearchQuery.isEmpty || store.selectedFolderID != nil) {
                    Button {
                        store.libraryFormatFilter = .all
                        store.librarySearchQuery = ""
                        store.selectedFolderID = nil
                    } label: {
                        Text("Clear Filters")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(store.theme.surface)
                            .foregroundStyle(store.theme.ink)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }

                if store.books.isEmpty {
                    HStack(spacing: 10) {
                        Button {
                            store.promptAddBooks()
                        } label: {
                            Label("Add Files / Folder", systemImage: "plus")
                                .font(.callout.weight(.semibold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(store.theme.accent)
                                .foregroundStyle(store.theme.accentForeground)
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)

                        Button {
                            store.promptLinkBooksFolder()
                        } label: {
                            Label("Link E-Book Folder", systemImage: "folder.badge.plus")
                                .font(.callout.weight(.medium))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(store.theme.surface)
                                .foregroundStyle(store.theme.ink)
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 6)
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        let lock = NSLock()
        var collected: [URL] = []
        let group = DispatchGroup()

        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                let resolvedURL: URL?
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    resolvedURL = url
                } else if let url = item as? URL {
                    resolvedURL = url
                } else {
                    resolvedURL = nil
                }
                if let resolvedURL {
                    lock.lock()
                    collected.append(resolvedURL)
                    lock.unlock()
                }
            }
        }

        group.notify(queue: .main) {
            store.importBooks(from: collected)
        }
        return true
    }
}

// MARK: - E-Ink Book Cover Card

private struct BookCoverCard: View {
    let book: BookRecord
    let store: SeekerStore
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack(alignment: .bottomLeading) {
                if let cover = store.coverImage(for: book) {
                    Image(nsImage: cover)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 224)
                        .frame(maxWidth: .infinity)
                        .clipped()
                } else {
                    // Handsome E-Ink Typographic Book Cover
                    ZStack {
                        store.theme.surface
                        VStack(alignment: .leading, spacing: 10) {
                            Rectangle()
                                .fill(store.theme.ink.opacity(0.18))
                                .frame(width: 28, height: 2)
                            Text(book.title)
                                .font(store.font.swiftUIFont(size: 16, weight: .bold))
                                .foregroundStyle(store.theme.ink)
                                .lineLimit(4)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Text(book.author)
                                .font(.caption)
                                .foregroundStyle(store.theme.inkMuted)
                                .lineLimit(2)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }
                    .frame(height: 224)
                }

                // Subtle book spine crease on left edge
                LinearGradient(
                    colors: [Color.black.opacity(0.14), Color.clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 10)
                .frame(maxHeight: .infinity)

                if store.missingLinkedBookIDs.contains(book.id) {
                    Text("Missing")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(store.theme.paper.opacity(0.92))
                        .foregroundStyle(store.theme.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(store.theme.border, lineWidth: 1))
                        .padding(8)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isHovering ? store.theme.accent : store.theme.border, lineWidth: isHovering ? 1.5 : 1)
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(book.title)
                    .font(store.font.swiftUIFont(size: 14, weight: .semibold))
                    .foregroundStyle(store.theme.ink)
                    .lineLimit(2)

                Text(book.author)
                    .font(.caption)
                    .foregroundStyle(store.theme.inkMuted)
                    .lineLimit(1)

                // Minimal e-ink progress hairline
                HStack(spacing: 6) {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(store.theme.border.opacity(0.6))
                            Capsule()
                                .fill(store.theme.ink.opacity(0.75))
                                .frame(width: max(2, g.size.width * CGFloat(book.progressPercent) / 100.0))
                        }
                    }
                    .frame(height: 2.5)

                    Text("\(book.progressPercent)%")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(store.theme.inkMuted)
                }
                .padding(.top, 2)
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
    }
}
