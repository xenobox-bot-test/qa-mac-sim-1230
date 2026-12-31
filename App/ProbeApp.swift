import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct ProbeApp: App {
    @UIApplicationDelegateAdaptor(PushDelegate.self) private var push
    var body: some Scene {
        WindowGroup {
            if CommandLine.arguments.contains("-services") { ServicesView() } else { ProbeView() }
        }
    }
}

struct ProbeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CountIntent(),
            phrases: ["Count once in \(.applicationName)"],
            shortTitle: "Count Once",
            systemImageName: "plus"
        )
    }
}

struct ProbeView: View {
    @State private var text = ""
    @State private var activity = "activity idle"
    @State private var widgets = "widgets idle"
    @AppStorage("count") private var count = 0

    var body: some View {
        VStack(spacing: 20) {
            TextField("Type here", text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("field")
            Button("Start activity", action: startActivity)
            Text(activity).accessibilityIdentifier("activity")
            Button("Read widgets", action: readWidgets)
            Text(widgets).accessibilityIdentifier("widgets")
            Button("Run intent", intent: CountIntent())
            Text("count \(count)").accessibilityIdentifier("count")
        }
        .padding()
    }

    private func startActivity() {
        do {
            let started = try Activity.request(
                attributes: ProbeAttributes(),
                content: .init(state: .init(step: 1), staleDate: nil)
            )
            activity = "activity \(started.activityState)"
        } catch {
            activity = "activity error \(error)"
        }
    }

    private func readWidgets() {
        WidgetCenter.shared.getCurrentConfigurations { result in
            Task { @MainActor in
                switch result {
                case .success(let found): widgets = "widgets ok \(found.count)"
                case .failure(let error): widgets = "widgets error \(error)"
                }
            }
        }
    }
}
