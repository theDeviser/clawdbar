import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// "New Mascot…": collects a name, a square reference image and a
/// description, and saves them as a brief in ~/.clawdbar/mascots/<id>/.
/// Claude does the drawing: running `/clawdbar-mascot <id>` in any Claude
/// Code chat (the installer adds that skill) writes sprite.json next to the
/// brief. Clawdbar itself never talks to the network.
final class MascotStudio: ObservableObject {
    @Published var name = ""
    @Published var details = ""
    @Published var image: NSImage?
    @Published var imageNote = ""
    /// Set once the brief is saved: the command to paste into Claude.
    @Published var command: String?
    @Published var error: String?

    var id: String {
        let allowed = name.lowercased().map { $0.isLetter || $0.isNumber ? $0 : "-" }
        return String(String(allowed).split(separator: "-").joined(separator: "-").prefix(32))
    }

    var canCreate: Bool { !id.isEmpty && image != nil }

    func reset() { name = ""; details = ""; image = nil; imageNote = ""; command = nil; error = nil }

    func chooseImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .heic, .tiff, .gif]
        panel.allowsMultipleSelection = false
        panel.message = "Choose a square (1:1) picture of your mascot"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        useImage(at: url)
    }

    func useImage(at url: URL) {
        guard let img = NSImage(contentsOf: url), let rep = img.representations.first else {
            error = "That file isn't an image Clawdbar can read."
            return
        }
        image = Self.squared(img)
        let w = rep.pixelsWide, h = rep.pixelsHigh
        imageNote = w == h ? "\(w) × \(h)" : "\(w) × \(h) — centre-cropped to a square"
        error = nil
    }

    func createBrief() {
        guard canCreate, let image = image else { return }
        let dir = CustomSprite.directory.appendingPathComponent(id, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            guard let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
            else { throw CocoaError(.fileWriteUnknown) }
            try png.write(to: dir.appendingPathComponent("reference.png"))
            let brief = """
            # Mascot brief: \(name)

            id: \(id)
            reference: reference.png (square)

            ## What it should look like and do
            \(details.isEmpty ? "(no description — follow the picture)" : details)
            """
            try brief.write(to: dir.appendingPathComponent("brief.md"), atomically: true, encoding: .utf8)
            let cmd = "/clawdbar-mascot \(id)"
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(cmd, forType: .string)
            command = cmd
            error = nil
        } catch {
            self.error = "Couldn't save the brief: \(error.localizedDescription)"
        }
    }

    /// Centre crop to a square, 512 px.
    private static func squared(_ img: NSImage) -> NSImage {
        let side: CGFloat = 512
        let s = min(img.size.width, img.size.height)
        let crop = NSRect(x: (img.size.width - s) / 2, y: (img.size.height - s) / 2, width: s, height: s)
        return NSImage(size: NSSize(width: side, height: side), flipped: false) { r in
            img.draw(in: r, from: crop, operation: .copy, fraction: 1)
            return true
        }
    }
}

struct MascotStudioView: View {
    @ObservedObject var studio: MascotStudio
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New Mascot").font(.title2.bold())
            if let cmd = studio.command {
                done(cmd)
            } else {
                form
            }
        }
        .padding(20)
        .frame(width: 520)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                VStack(spacing: 6) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                            .foregroundColor(.secondary)
                        if let img = studio.image {
                            Image(nsImage: img).resizable().interpolation(.high).cornerRadius(8).padding(4)
                        } else {
                            VStack(spacing: 4) {
                                Image(systemName: "photo").font(.title)
                                Text("Drop a square image").font(.caption)
                            }
                            .foregroundColor(.secondary)
                        }
                    }
                    .frame(width: 140, height: 140)
                    .onDrop(of: [UTType.fileURL.identifier], isTargeted: nil) { providers in
                        providers.first?.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                            guard let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                            DispatchQueue.main.async { studio.useImage(at: url) }
                        }
                        return true
                    }
                    Button("Choose Image…", action: studio.chooseImage)
                    Text(studio.imageNote).font(.caption).foregroundColor(.secondary)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Name").font(.headline)
                    TextField("e.g. Sunny", text: $studio.name)
                    Text("Describe it").font(.headline).padding(.top, 4)
                    TextEditor(text: $studio.details)
                        .font(.body)
                        .frame(height: 84)
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.secondary.opacity(0.4)))
                    Text("Colours, accessories, how it should act when Claude is thinking, working, needs you or is done.")
                        .font(.caption).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("Claude draws a pixel version (up to 22 × 12) from your picture, using your Claude plan. Clawdbar only saves the brief on this Mac.")
                .font(.callout).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let e = studio.error { Text(e).foregroundColor(.red).font(.callout) }
            HStack {
                Spacer()
                Button("Cancel", action: onDone).keyboardShortcut(.cancelAction)
                Button("Save Brief", action: studio.createBrief)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!studio.canCreate)
            }
        }
    }

    private func done(_ cmd: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Brief saved for “\(studio.name)”", systemImage: "checkmark.circle.fill").foregroundColor(.green)
            Text("Paste this into any Claude Code chat (Cursor, VS Code, terminal or the Claude app). It's on your clipboard:")
                .fixedSize(horizontal: false, vertical: true)
            Text(cmd)
                .font(.system(.body, design: .monospaced))
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.15)))
            Text("When Claude saves the sprite, click Reload under the mascot and pick “\(studio.name)”.")
                .font(.callout).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Copy Again") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(cmd, forType: .string)
                }
                Spacer()
                Button("Done", action: onDone).keyboardShortcut(.defaultAction)
            }
        }
    }
}
