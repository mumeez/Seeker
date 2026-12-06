import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct LibraryView: View {
    @Bindable var store: SeekerStore
    @State private var isDropTargeted = false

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
                        Text("\(store.books.count) \(store.books.count == 1 ? "book" : "books")")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(store.theme.inkMuted)
                    }

                    Spacer()

                    if !store.books.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption)
                                .foregroundStyle(store.theme.inkMuted)
                            TextField("Search books…", text: $store.librarySearchQuery)
                                .textFieldStyle(.plain)
                                .font(.callout)
                                .foregroundStyle(store.theme.ink)
                                .frame(width: 170)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(store.theme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(store.theme.border, lineWidth: 1))
                    }

                    Button {
                        store.promptAddBooks()
                    } label: {
                        Label("Add Books", systemImage: "plus")
                            .font(.callout.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(store.theme.accent)
                            .foregroundStyle(store.theme.accentForeground)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 56)
                .padding(.horizontal, 44)
                .padding(.bottom, 22)

                Rectangle()
                    .fill(store.theme.border.opacity(0.8))
                    .frame(height: 1)
                    .padding(.horizontal, 44)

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
                                    .contextMenu {
                                        Button("Read") { store.openBook(book) }
                                        Button("Reveal File in Finder") {
                                            let url = store.libraryDirectoryURL.appendingPathComponent(book.epubFileName)
                                            NSWorkspace.shared.activateFileViewerSelecting([url])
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
                            Text("Drop EPUB files to add to Seeker")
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
    }

    private var emptyLibraryView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "books.vertical")
                .font(.system(size: 38, weight: .ultraLight))
                .foregroundStyle(store.theme.inkMuted)

            Text(store.books.isEmpty ? "Your shelf is quiet." : "No matching books.")
                .font(store.font.swiftUIFont(size: 21, weight: .semibold))
                .foregroundStyle(store.theme.ink)

            Text(store.books.isEmpty
                 ? "Add EPUB files or drag them anywhere onto this page."
                 : "Try a different title or author.")
                .font(.callout)
                .foregroundStyle(store.theme.inkMuted)

            if store.books.isEmpty {
                Button {
                    store.promptAddBooks()
                } label: {
                    Label("Add EPUB Files", systemImage: "plus")
                        .font(.callout.weight(.semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(store.theme.accent)
                        .foregroundStyle(store.theme.accentForeground)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var collected: [URL] = []
        let group = DispatchGroup()

        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    collected.append(url)
                } else if let url = item as? URL {
                    collected.append(url)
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
                        // Subtle e-ink desaturation so glossy covers harmonize with matte paper
                        .saturation(0.72)
                        .contrast(0.95)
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
