import SwiftUI

/// Laid out like the system's own menu bar modules (Wi‑Fi, Focus): round chips that fill
/// with color when on, section headers, full-width rows.
struct MenuBarView: View {
    @Bindable var model: AppModel
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss
    /// For Recent's "2 hours ago". The panel stays alive between openings, so it's set as it opens:
    /// nothing ticks while it's closed.
    @State private var now = Date.now

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Reprise")
                .font(.headline)
                .padding(.horizontal, 10)
                .padding(.top, 6)
                .padding(.bottom, 6)

            RecordRow(model: model)
            // While recording, this recording's: whether it records the screen is set when it starts.
            Toggle("Record the Screen", isOn: model.session.map { .constant($0.screen != nil) } ?? $model.recordScreen)
                .toggleStyle(ChipToggleStyle(icon: "rectangle.inset.filled.badge.record"))
                .disabled(model.session != nil)
            if model.session != nil {
                Button(action: model.mark) {
                    HStack(spacing: 10) {
                        Chip(icon: "flag")
                        Text("Mark This Moment")
                    }
                }
            }
            if model.session != nil, model.pillHidden {
                Button(action: model.showPill) {
                    HStack(spacing: 10) {
                        Chip(icon: "capsule")
                        Text("Show the Floating Pill")
                    }
                }
            }

            let recent = model.store.recordings.prefix(3)
            if !recent.isEmpty {
                MenuDivider()
                Text("Recent")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 2)
                ForEach(recent) { recording in
                    Button { open(recording) } label: { RecentRow(recording: recording, isLive: model.isLive(recording), now: now) }
                }
            }

            MenuDivider()
            UpdateMenuRow(updater: .shared, recording: model.session != nil)
            Button("Open Library") { open(nil) }
            SettingsLink { Text("Settings…") }
                .keyboardShortcut(",")
            Button("Quit Reprise", action: quit)
                .keyboardShortcut("q")
        }
        .buttonStyle(RowHighlightButtonStyle())
        .padding(5)
        .frame(width: 300)
        .onAppear { now = .now }
    }

    private func open(_ recording: Recording?) {
        if let recording { model.selection = recording.id }
        openWindow(id: "library")
        NSApp.activate()
        dismiss() // as a menu closes once an item is chosen
    }
}

private struct RecordRow: View {
    let model: AppModel

    var body: some View {
        Button(action: model.toggleRecording) {
            HStack(spacing: 10) {
                Chip(icon: model.session == nil ? "record.circle" : "stop.fill", tint: model.session == nil ? nil : .red)
                VStack(alignment: .leading, spacing: 0) {
                    Text(model.session == nil ? "Start Recording" : "Stop Recording")
                    Text(status).font(.caption).foregroundStyle(.secondary)
                    if let participants = model.session?.recording.participants {
                        ParticipantsLabel(names: participants).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if let session = model.session {
                    ElapsedTime(since: session.recording.startedAt).foregroundStyle(.secondary)
                }
            }
        }
        .animation(.smooth, value: model.session == nil)
    }

    private var status: String {
        if let session = model.session { return session.recording.app.map { String(localized: "\($0.name) call") } ?? String(localized: "Without a call") }
        if let app = model.detector.active.first { return String(localized: "Call in \(app.name)") }
        return String(localized: "Waiting for calls")
    }
}

/// Shown once an update is found, until it's installed.
private struct UpdateMenuRow: View {
    let updater: Updater
    let recording: Bool

    var body: some View {
        let (release, status): (Updater.Release?, String) = switch updater.state {
        case .available(let release): (release, recording ? String(localized: "After the recording") : String(localized: "Installs and relaunches"))
        case .failed(let message, let release?): (release, message)
        case .installing: (nil, String(localized: "Reprise relaunches when it's done"))
        default: (nil, "")
        }
        if release != nil || updater.state == .installing {
            Button { if let release { updater.install(release) } } label: {
                HStack(spacing: 10) {
                    Chip(icon: "arrow.down", tint: .accentColor)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(release.map { "Update to Reprise \($0.version)" } ?? "Installing the Update…")
                        Text(status).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }
            .disabled(release == nil || recording)
        }
    }
}

/// The round icon of Control Center rows: gray when off, filled with color when on.
private struct Chip: View {
    let icon: String
    var tint: Color?

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(tint == nil ? AnyShapeStyle(.primary) : AnyShapeStyle(.white))
            .frame(width: 26, height: 26)
            .background(tint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.quaternary), in: .circle)
    }
}

private struct ChipToggleStyle: ToggleStyle {
    let icon: String

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 10) {
                Chip(icon: icon, tint: configuration.isOn ? .accentColor : nil)
                configuration.label
            }
        }
        .accessibilityValue(configuration.isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
        .animation(.smooth(duration: 0.2), value: configuration.isOn)
    }
}

private struct MenuDivider: View {
    var body: some View {
        Divider().padding(.horizontal, 10).padding(.vertical, 5)
    }
}

private struct RecentRow: View {
    let recording: Recording
    let isLive: Bool
    let now: Date

    var body: some View {
        HStack(spacing: 10) {
            AppIcon(app: recording.app, size: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text(recording.title).lineLimit(1)
                // Its length is only known once it's saved. One started since the panel opened reads "now", not "in 5 seconds".
                Text("\(max(now, recording.startedAt).formatted(Date.AnchoredRelativeFormatStyle(anchor: recording.startedAt, presentation: .named))) · \(isLive ? Text("Recording").foregroundStyle(.red) : Text(recording.duration.clock))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if recording.hasVideo {
                Image(systemName: "display").font(.caption).foregroundStyle(.tertiary)
                    .help("Includes a screen recording")
                    .accessibilityLabel("Includes a screen recording") // not "display"
            }
        }
    }
}

/// Menu-like rows: flat until hovered.
private struct RowHighlightButtonStyle: ButtonStyle {
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled // a style of our own isn't dimmed by itself

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .contentShape(.rect)
            .background(.quaternary.opacity(hovering && isEnabled ? 1 : 0), in: .rect(cornerRadius: 8))
            .opacity(configuration.isPressed ? 0.6 : isEnabled ? 1 : 0.5)
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.12), value: hovering)
    }
}
