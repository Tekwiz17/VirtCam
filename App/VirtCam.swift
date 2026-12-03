import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
@main struct VirtCamApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject var studio = Studio()
    var body: some Scene {
        Window("VirtCam", id: "studio") {
            StudioView(studio: studio)
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in studio.stop() }
        }.windowResizability(.contentSize)
    }
}

struct StudioView: View {
    @ObservedObject var studio: Studio
    private var running: Bool { studio.phase == .live || studio.phase == .paused }
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(.black)
                if let preview = studio.preview {
                    Image(decorative: preview, scale: 1).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 12))
                } else if studio.phase == .idle || studio.phase == .choosing {
                    Image(systemName: "video").font(.system(size: 38, weight: .light)).foregroundStyle(.gray)
                } else if studio.phase == .preparing {
                    ProgressView().controlSize(.small).colorScheme(.dark)
                }
            }.frame(width: 384, height: 216)
                .accessibilityLabel(studio.phase == .paused ? "Black camera output" : "Camera preview")
            if studio.phase == .choosing {
                Text("What would you like to share?").font(.headline)
                HStack {
                    source("Photo", "photo") { studio.chooseFile(video: false) }
                    source("Video", "film") { studio.chooseFile(video: true) }
                    source("Screen", "macwindow") { studio.chooseScreen() }
                }
                Button("Cancel", role: .cancel) { studio.stop() }.keyboardShortcut(.cancelAction)
            } else if running {
                HStack {
                    Circle().fill(studio.phase == .live ? Color.green : Color.orange).frame(width: 8, height: 8)
                    Text(studio.phase == .paused ? "Paused" : (studio.localPreview ? "Preview" : "Live")).font(.headline)
                    Text(studio.phase == .paused ? (studio.localPreview ? "Black preview" : "Sending black video") : studio.label).foregroundStyle(.secondary).lineLimit(1)
                }
                Text(studio.localPreview ? "Local preview only. Sharing to other apps requires the signed edition." : "Choose “VirtCam” in your video app.").font(.callout).foregroundStyle(.secondary)
                HStack {
                    Button(studio.phase == .live ? "Pause" : "Resume") { studio.togglePause() }.keyboardShortcut(.space, modifiers: [])
                    Button("Stop") { studio.stop() }
                    Spacer()
                }.controlSize(.large)
            } else if studio.phase == .preparing {
                Text(studio.setup).font(.headline)
                Button("Cancel") { studio.stop() }
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(studio.localPreview ? "Local preview" : "Camera off").font(.headline)
                        Text(studio.localPreview ? "Preview on this Mac only." : "Share a photo, video, or screen.").font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Start") { studio.phase = .choosing }.buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
                }
            }
        }.padding(20)
        .alert("VirtCam", isPresented: Binding(get: { studio.message != nil }, set: { if !$0 { studio.message = nil } })) {
            Button("OK") { studio.message = nil }
        } message: { Text(studio.message ?? "") }
    }
    private func source(_ name: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(name, systemImage: icon).frame(maxWidth: .infinity) }.controlSize(.large)
    }
}
