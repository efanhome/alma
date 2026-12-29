// Several files picked in Files, fetched from the Mac into a fresh temporary
// folder under their own names, so they can go on the pasteboard or out
// through the share sheet (WeChat, DingTalk, Save to Files…) as files.

import SwiftUI
import UIKit
import UniformTypeIdentifiers

@MainActor
enum FileExport {
    /// Downloads `paths` (relative to the source's root) one by one.
    static func download(_ ws: any FileSource, _ paths: [String]) async throws -> [URL] {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("export", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var used = Set<String>()
        var urls: [URL] = []
        for path in paths {
            let data = try await ws.fileBytes(path)
            let name = uniqueName((path as NSString).lastPathComponent, used: &used)
            let url = dir.appendingPathComponent(name)
            try data.write(to: url, options: .atomic)
            urls.append(url)
        }
        return urls
    }

    /// Two picked files can share a name when they sit in different folders.
    static func uniqueName(_ name: String, used: inout Set<String>) -> String {
        var candidate = name
        var n = 2
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        while used.contains(candidate) {
            candidate = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
            n += 1
        }
        used.insert(candidate)
        return candidate
    }

    /// Creates a fresh UUID directory under `tmp/share/` and prunes entries
    /// older than 24 hours so repeated previews don't grow unboundedly while
    /// keeping any in-flight share sheet's file intact.
    nonisolated static func makeShareDirectory() throws -> URL {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("share", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let cutoff = Date().addingTimeInterval(-24 * 3600)
        if let entries = try? fm.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: .skipsHiddenFiles
        ) {
            for entry in entries {
                if let modified = try? entry.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
                   modified < cutoff {
                    try? fm.removeItem(at: entry)
                }
            }
        }
        let dir = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Puts the files on the general pasteboard as files, each typed by its
    /// extension, so an app that takes pasted files gets them, not text.
    static func copy(_ urls: [URL]) {
        UIPasteboard.general.itemProviders = urls.map { url in
            let p = NSItemProvider(contentsOf: url) ?? NSItemProvider()
            p.suggestedName = url.lastPathComponent
            return p
        }
    }
}

/// The share sheet for files already on disk.
struct ActivitySheet: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: urls, applicationActivities: nil)
    }

    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct ExportedFiles: Identifiable {
    let id = UUID()
    let urls: [URL]
}

@MainActor
private func compatTopViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let active = scenes.filter { $0.activationState == .foregroundActive }
    var window: UIWindow? = active.compactMap(\.keyWindow).first
    if window == nil { window = active.flatMap(\.windows).first(where: \.isKeyWindow) }
    if window == nil { window = active.first?.windows.first }
    if window == nil { window = scenes.compactMap(\.keyWindow).first }
    if window == nil { window = scenes.first?.windows.first }
    guard var top = window?.rootViewController else { return nil }
    while let p = top.presentedViewController, !p.isBeingDismissed { top = p }
    return top
}

@MainActor
private func compatCanPresentShareSheet(on top: UIViewController) -> Bool {
    top.presentedViewController == nil
        && !top.isBeingDismissed
        && !top.isBeingPresented
        && top.transitionCoordinator == nil
        && top.viewIfLoaded?.window != nil
}

/// Presents `UIActivityViewController` directly over the active key window's topmost
/// view controller. Used on `< iOS 17` where SwiftUI `ShareLink` inside a `ToolbarItem`
/// (especially inside a `.sheet`'s `NavigationStack`) silently fails to present on tap.
@MainActor
func compatPresentShareSheet(_ items: [any Sendable], afterMenuDismiss: Bool = false) {
    guard !items.isEmpty else { return }

    @MainActor func presentNow(on top: UIViewController) {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let popover = vc.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(
                x: top.view.bounds.midX,
                y: top.view.bounds.midY,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = []
        }
        top.present(vc, animated: true)
    }

    if !afterMenuDismiss, let top = compatTopViewController() {
        // Already showing (or presenting) a share sheet: drop double-taps instead
        // of queuing a second sheet over or right after it.
        if top is UIActivityViewController { return }
        if compatCanPresentShareSheet(on: top) {
            presentNow(on: top)
            return
        }
    }

    Task { @MainActor in
        if afterMenuDismiss {
            try? await Task.sleep(for: .milliseconds(50))
        }
        for _ in 0..<24 {
            guard let top = compatTopViewController() else {
                try? await Task.sleep(for: .milliseconds(50))
                continue
            }
            if top is UIActivityViewController { return }
            if compatCanPresentShareSheet(on: top) {
                presentNow(on: top)
                return
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
}
