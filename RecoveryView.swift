import SwiftUI
import AppKit

private enum Finish {
    static let background = Color(white: 0.075)
    static let panel = Color(white: 0.112)
    static let rule = Color.white.opacity(0.10)
    static let secondary = Color(white: 0.72)
    static let amber = Color(red: 1.0, green: 0.73, blue: 0.40)
    static let green = Color(red: 0.54, green: 0.84, blue: 0.66)
    static let red = Color(red: 1.0, green: 0.58, blue: 0.54)
}

private extension StepState {
    var color: Color {
        switch self {
        case .pending: return Finish.secondary
        case .active: return Finish.amber
        case .done: return Finish.green
        case .failed: return Finish.red
        }
    }

    var label: String {
        switch self {
        case .pending: return "Queued"
        case .active: return "In progress"
        case .done: return "Done"
        case .failed: return "Failed"
        }
    }

    var symbol: String {
        switch self {
        case .pending: return "circle.dotted"
        case .active: return "circle.dashed"
        case .done: return "checkmark.circle"
        case .failed: return "exclamationmark.circle"
        }
    }
}

private struct Masthead: View {
    static let photo = Bundle.main.url(forResource: "camera", withExtension: "jpg")
        .flatMap { NSImage(contentsOf: $0) }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "camera.aperture")
                Text("USB RECOVERY").tracking(1.6)
            }
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(Finish.amber)
            Text("EOS Re-Connect")
                .font(.system(size: 42, weight: .bold)).tracking(-1.8)
            Text("Restore the USB connection to EOS Utility 3.")
                .font(.system(size: 13))
                .foregroundStyle(Color(white: 0.82))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 28)
        .frame(height: 150)
        .background {
            GeometryReader { geometry in
                if let photo = Self.photo {
                    Image(nsImage: photo).resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .clipped().accessibilityHidden(true)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(Color.black)
    }
}

private struct RecoveryRow<Details: View>: View {
    let symbol: String
    let title: String
    let subtitle: String
    let state: StepState
    @ViewBuilder var details: Details

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(state == .active ? Finish.amber : Color(white: 0.85))
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    Text(subtitle).font(.system(size: 12)).foregroundStyle(Finish.secondary)
                }
                Spacer(minLength: 8)
                Label(state.label, systemImage: state.symbol)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(state.color)
                    .fixedSize()
            }
            details.padding(.leading, 46)
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 14)
        .background(state == .active ? Finish.amber.opacity(0.055) : .clear)
        .overlay(alignment: .leading) {
            if state == .active { Rectangle().fill(Finish.amber).frame(width: 2) }
        }
    }
}

private struct PowerPrompt: View {
    let title: String
    let state: StepState
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: state == .done ? "checkmark" : "power")
                .font(.system(size: 12, weight: .semibold))
            Text(state == .pending ? "Up next" : message)
                .font(.system(size: 11, design: .monospaced)).monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .foregroundStyle(state.color)
        .background(state.color.opacity(0.065), in: RoundedRectangle(cornerRadius: 6))
    }
}

struct ContentView: View {
    @ObservedObject var fixer: Fixer
    @AppStorage("holdConnection") private var hold = false

    private var states: [StepState] { [fixer.s1, fixer.s2, fixer.s3, fixer.s4] }

    private var steps: some View {
        VStack(spacing: 0) {
            RecoveryRow(symbol: "macwindow.on.rectangle", title: "Close EOS Utility and camera apps",
                        subtitle: fixer.s1 == .done && fixer.apps.isEmpty ? "No camera apps were open." : "Quit the Canon launcher and apps using the camera.", state: fixer.s1) {
                if !fixer.apps.isEmpty || !fixer.notes.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(fixer.apps) { app in
                            let status = switch app.state {
                            case .pending: "Queued"
                            case .active: "Closing…"
                            case .done: "Closed"
                            case .failed: "Still open"
                            }
                            Label(app.name + " · " + status, systemImage: app.state.symbol)
                                .foregroundStyle(app.state.color)
                        }
                        ForEach(fixer.notes, id: \.self) { Text($0) }
                    }
                    .font(.caption).foregroundStyle(Finish.secondary).padding(.top, 8)
                }
            }
            Divider()
            RecoveryRow(symbol: "arrow.triangle.2.circlepath", title: "Reset camera services",
                        subtitle: fixer.daemonsReset ? cameraDaemons.joined(separator: "  ·  ") : "Release the macOS USB camera connection.", state: fixer.s2) {}
            Divider()
            RecoveryRow(symbol: "power", title: "Power-cycle the camera",
                        subtitle: "Keep the USB cable connected.", state: fixer.s3) {
                if fixer.offState != .pending || fixer.onState != .pending {
                    HStack(spacing: 6) {
                        PowerPrompt(title: "Turn camera off", state: fixer.offState, message: fixer.offMessage)
                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(Finish.secondary)
                        PowerPrompt(title: "Turn camera on", state: fixer.onState, message: fixer.onMessage)
                    }
                    .padding(.top, 9)
                }
                if fixer.showCableHints {
                    Text("Use a USB data cable directly into your Mac. Turn off Wi-Fi and Bluetooth on the camera, then try again.")
                        .font(.caption).foregroundStyle(Finish.secondary).padding(.top, 8)
                }
            }
            Divider()
            RecoveryRow(symbol: "arrow.up.forward.app", title: "Launch EOS Utility 3",
                        subtitle: "Open Canon’s tethering app.", state: fixer.s4) {}
        }
        .background(Finish.panel, in: RoundedRectangle(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Finish.rule))
    }

    var body: some View {
        VStack(spacing: 0) {
            Masthead()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Recovery sequence").font(.system(size: 19, weight: .semibold)).tracking(-0.5)
                        Spacer()
                        HStack(spacing: 5) {
                            ForEach(states.indices, id: \.self) { i in
                                Capsule().fill(states[i] == .pending ? Finish.rule : states[i].color)
                                    .frame(width: 13, height: 3)
                            }
                        }.accessibilityHidden(true)
                        Text("\(states.filter { $0 == .done }.count)/4 complete")
                            .font(.system(size: 10, design: .monospaced)).foregroundStyle(Finish.secondary)
                    }
                    steps
                    Toggle(isOn: $hold) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Hold connection").font(.system(size: 13, weight: .semibold))
                            Text("Keep camera services paused until EOS Utility quits.")
                                .font(.system(size: 12)).foregroundStyle(Finish.secondary)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .toggleStyle(.switch).controlSize(.small).tint(Finish.amber)
                    .disabled(fixer.running).padding(.horizontal, 2).padding(.top, 3)
                }
                .padding(.horizontal, 24).padding(.vertical, 17)
            }
            Divider()
            HStack(spacing: 12) {
                Image(systemName: fixer.footerIsError ? "exclamationmark.triangle" : (fixer.s4 == .done ? "checkmark.circle" : "cable.connector"))
                    .foregroundStyle(fixer.footerIsError ? Finish.red : (fixer.s4 == .done ? Finish.green : Finish.amber))
                Text(statusText).font(.system(size: 12, weight: .medium))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Button("Quit") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
                Button { fixer.start(hold: hold) } label: { Label(fixer.s1 == .pending ? "Reconnect" : (fixer.running ? "Reconnecting…" : "Run again"), systemImage: "arrow.clockwise") }
                    .buttonStyle(.borderedProminent).tint(Finish.amber)
                    .disabled(fixer.running)
                    .keyboardShortcut("r", modifiers: .command)
            }
            .controlSize(.regular).padding(.horizontal, 24).frame(minHeight: 53)
        }
        .frame(minWidth: 540, minHeight: 480)
        .background(Finish.background)
        .preferredColorScheme(.dark)
    }

    private var statusText: String {
        if !fixer.footer.isEmpty { return fixer.footer }
        if fixer.offState == .active { return "Waiting for you to turn the camera off." }
        if fixer.onState == .active { return "Waiting for the camera on USB." }
        return fixer.running ? "Recovering the connection…" : "Ready to reconnect."
    }
}
