import CoreLocation
import SwiftUI
import UserNotifications
import WebKit

final class Seen: ObservableObject {
    static let shared = Seen()
    @Published var push = "push idle"
    @Published var location = "location idle"
    @Published var noise = 0
}

final class PushDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        await MainActor.run { Seen.shared.push = "push \(notification.request.content.body)" }
        return [.banner]
    }
}

final class Locator: NSObject, CLLocationManagerDelegate {
    let manager = CLLocationManager()

    func start() {
        manager.delegate = self
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let place = locations.last else { return }
        Seen.shared.location = String(format: "location %.1f", place.coordinate.latitude)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways { manager.startUpdatingLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Seen.shared.location = "location error \(error)"
    }
}

struct WebPage: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.loadHTMLString("<p id=p>web idle</p><script>document.getElementById('p').textContent='web ok'</script>", baseURL: nil)
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}
}

struct ServicesView: View {
    @ObservedObject private var seen = Seen.shared
    @State private var asked = "ask idle"
    @State private var locator = Locator()

    var body: some View {
        VStack(spacing: 20) {
            Text(seen.push).accessibilityIdentifier("push")
            Text(seen.location).accessibilityIdentifier("location")
            Text(asked).accessibilityIdentifier("asked")
            Text("noise \(seen.noise)")
            Button("Ask push") {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { granted, _ in
                    DispatchQueue.main.async { asked = "ask \(granted)" }
                }
            }
            Button("Start location") { locator.start() }
            Button("Warn") { DispatchQueue.global().async { Seen.shared.noise += 1 } }
            WebPage().frame(height: 120)
        }
        .padding()
    }
}
