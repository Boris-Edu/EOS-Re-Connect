// EOS Re-Connect - clears whatever is holding a Canon camera's USB connection
// on macOS, then starts EOS Utility 3. Build with ./build.sh

import SwiftUI
import AppKit

// MARK: - Settings

let eosAppName = "EOS Utility 3"
let canonVendorMarker = "\"idVendor\" = 1193"          // 0x04A9
let eosLauncherID = "com.canon.EOS-Utility"
let eosUtility3ID = "com.canon.EOS-Utility-3"
let eosUtilityIDs: Set<String> = [eosLauncherID, "com.canon.EOS-Utility-2", eosUtility3ID]
let cameraDaemons = ["ptpcamerad", "mscamerad-xpc"]
let grabberApps: Set<String> = [
    "EOS Utility 3", "EOS Utility 2", "EOS Utility",
    "EOS Webcam Utility", "EOS Webcam Utility Pro",
    "Photos", "Image Capture", "AutoImporter", "Preview",
    "Adobe Lightroom Classic", "Adobe Lightroom", "Capture One",
]
let syncApps = ["Dropbox", "Google Drive"]

// MARK: - Helpers

enum StepState { case pending, active, done, failed }

struct AppRow: Identifiable {
    let id = UUID()
    let name: String
    var state: StepState
}

struct ToolResult {
    let status: Int32
    let output: String
}

func runTool(_ path: String, _ args: [String]) async -> ToolResult {
    await withCheckedContinuation { (cont: CheckedContinuation<ToolResult, Never>) in
        DispatchQueue.global().async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = args
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            do {
                try process.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                cont.resume(returning: ToolResult(status: process.terminationStatus,
                                                  output: String(decoding: data, as: UTF8.self)))
            } catch {
                cont.resume(returning: ToolResult(status: -1, output: ""))
            }
        }
    }
}

func nap(_ seconds: Double) async {
    try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
}

func appNames(_ app: NSRunningApplication) -> [String] {
    var names: [String] = []
    if let name = app.localizedName { names.append(name) }
    if let url = app.bundleURL { names.append(url.deletingPathExtension().lastPathComponent) }
    return names
}

func isAppRunning(_ name: String) -> Bool {
    for app in NSWorkspace.shared.runningApplications where appNames(app).contains(name) {
        return true
    }
    return false
}

func cameraPresent() async -> Bool {
    let result = await runTool("/usr/sbin/ioreg", ["-p", "IOUSB", "-l"])
    return result.output.contains(canonVendorMarker)
}

func killDaemons() async {
    for daemon in cameraDaemons {
        _ = await runTool("/usr/bin/killall", ["-9", daemon])
    }
}

// MARK: - The fix sequence

final class Fixer: ObservableObject {
    @Published var s1: StepState = .pending
    @Published var s2: StepState = .pending
    @Published var s3: StepState = .pending
    @Published var s4: StepState = .pending
    @Published var apps: [AppRow] = []
    @Published var notes: [String] = []
    @Published var daemonsReset = false
    @Published var offState: StepState = .pending
    @Published var onState: StepState = .pending
    @Published var offMessage = " "
    @Published var onMessage = " "
    @Published var footer = ""
    @Published var footerIsError = false
    @Published var showCableHints = false
    @Published var running = false

    @MainActor
    func start(hold: Bool) {
        if running { return }
        running = true
        s1 = .pending; s2 = .pending; s3 = .pending; s4 = .pending
        apps = []; notes = []; daemonsReset = false
        offState = .pending; onState = .pending
        offMessage = " "; onMessage = " "
        footer = ""; footerIsError = false; showCableHints = false
        Task { @MainActor in
            await self.run(hold: hold)
            self.running = false
        }
    }

    @MainActor
    private func run(hold: Bool) async {
        // 1. Close apps that claim the camera
        s1 = .active
        // Close the launcher first so it cannot reopen the tethering app during shutdown.
        let found = NSWorkspace.shared.runningApplications.filter { app in
            app.processIdentifier != NSRunningApplication.current.processIdentifier &&
                (eosUtilityIDs.contains(app.bundleIdentifier ?? "") ||
                 appNames(app).contains(where: grabberApps.contains))
        }.sorted { lhs, rhs in
            lhs.bundleIdentifier == eosLauncherID && rhs.bundleIdentifier != eosLauncherID
        }
        apps = found.map { AppRow(name: $0.localizedName ?? "App", state: .pending) }

        for (index, app) in found.enumerated() {
            apps[index].state = .active
            if !app.isTerminated {
                _ = app.terminate()
                for _ in 0..<25 where !app.isTerminated { await nap(0.2) }
            }
            if !app.isTerminated {
                _ = app.forceTerminate()
                for _ in 0..<10 where !app.isTerminated { await nap(0.2) }
            }
            apps[index].state = app.isTerminated ? .done : .failed
        }
        let stillOpen = apps.filter { $0.state == .failed }.map(\.name)
        if !stillOpen.isEmpty {
            s1 = .failed
            footer = "Quit " + stillOpen.joined(separator: ", ") + " and try again."
            footerIsError = true
            return
        }
        for name in syncApps where isAppRunning(name) {
            notes.append("\(name) is running. If this fails, turn off its camera uploads.")
        }
        s1 = .done

        // 2. Reset the macOS camera daemons
        s2 = .active
        await nap(0.4)
        await killDaemons()
        daemonsReset = true
        s2 = .done

        // 3. Power-cycle the camera
        s3 = .active
        if await cameraPresent() {
            offState = .active
            offMessage = "Waiting…"
            while await cameraPresent() {
                await nap(0.5)
            }
            offState = .done
            offMessage = "Disconnected"
        } else {
            offState = .done
            offMessage = "Already off"
        }

        onState = .active
        let deadline = Date().addingTimeInterval(60)
        while !(await cameraPresent()) {
            let left = Int(deadline.timeIntervalSinceNow.rounded(.up))
            if left <= 0 {
                onState = .failed
                onMessage = "Not detected"
                s3 = .failed
                footer = "No Canon camera seen on USB after 60 seconds."
                footerIsError = true
                showCableHints = true
                return
            }
            onMessage = "Waiting… \(left)s"
            await nap(0.5)
        }
        onState = .done
        onMessage = "Connected"
        s3 = .done

        // macOS grabs the camera the moment it appears; knock that claim loose.
        await nap(1.0)
        await killDaemons()

        // 4. Launch EOS Utility
        s4 = .active
        let opened = await runTool("/usr/bin/open", ["-a", eosAppName])
        if opened.status != 0 {
            s4 = .failed
            footer = "Could not find \u{201C}\(eosAppName)\u{201D} in Applications."
            footerIsError = true
            return
        }
        s4 = .done
        footer = "All set. \(eosAppName) is starting."

        if hold {
            await nap(5.0)
            footer = "Holding the connection. Quit \(eosAppName) to finish."
            while isAppRunning(eosAppName) {
                await killDaemons()
                await nap(0.5)
            }
            footer = "Done. \(eosAppName) closed."
        }
    }
}

// MARK: - App

@main
struct EOSConnectApp: App {
    @StateObject private var fixer = Fixer()

    var body: some Scene {
        MenuBarExtra {
            ContentView(fixer: fixer)
                .frame(width: 580, height: min(600, (NSScreen.main?.visibleFrame.height ?? 680) - 28))
        } label: {
            HStack(spacing: 3) {
                Image(systemName: fixer.footerIsError ? "exclamationmark.triangle" : "camera.fill")
                if fixer.running {
                    let states = [fixer.s1, fixer.s2, fixer.s3, fixer.s4]
                    let step = (states.firstIndex(of: .active) ?? 3) + 1
                    Text("\(step)/4").monospacedDigit()
                }
            }
            .accessibilityLabel("EOS Re-Connect")
        }
        .menuBarExtraStyle(.window)
    }
}
