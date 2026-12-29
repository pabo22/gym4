// Gym – iPhone-App
//
// Zeigt die Gym-Web-App (index.html, liegt mit in der App) in einem WKWebView an und gibt ihr
// über die Brücke "gym" Zugriff auf das iPhone:
//   schedule   Mitteilung "⏱ Pause vorbei" in n Sekunden planen (lokal, ohne Server)
//   cancel     geplante Mitteilung löschen
//   permission Erlaubnis für Mitteilungen prüfen bzw. anfragen
//   haptic     kurzes Tippen (Knöpfe)
//   vibrate    Vibration (Ende der Pause, falls keine Mitteilung geplant war)
//   awake      Bildschirm anlassen, solange der Timer läuft
//   share      CSV-Sicherung über das Teilen-Menü speichern
//
// Die Daten der Web-App (Pläne, Journal) bleiben im Speicher des WebViews erhalten.

import SwiftUI
import WebKit
import UserNotifications
import AudioToolbox

@main
struct GymApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            WebAppView()
                .ignoresSafeArea()
                .background(Color(uiColor: .gymBackground))
        }
    }
}

extension UIColor {
    /// Hintergrund wie in der Web-App, hell und dunkel
    static let gymBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 14 / 255, green: 15 / 255, blue: 17 / 255, alpha: 1)
            : UIColor(red: 244 / 255, green: 243 / 255, blue: 241 / 255, alpha: 1)
    }
}

// MARK: - Mitteilungen

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        // Beim ersten Start einmal um Erlaubnis fragen
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        return true
    }

    /// Banner und Ton auch zeigen, wenn die App gerade offen ist
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}

// MARK: - WebView

struct WebAppView: UIViewRepresentable {
    func makeCoordinator() -> Bridge { Bridge() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Eigene Adresse gymapp://localhost/ statt file://, damit der Speicher der Web-App dauerhaft bleibt
        config.setURLSchemeHandler(BundleFileHandler(), forURLScheme: "gymapp")
        config.userContentController.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: "gym")
        config.websiteDataStore = .default()

        let web = WKWebView(frame: .zero, configuration: config)
        context.coordinator.webView = web
        web.isOpaque = false
        web.backgroundColor = .gymBackground
        web.scrollView.backgroundColor = .gymBackground
        web.scrollView.contentInsetAdjustmentBehavior = .never   // die Seite kümmert sich selbst um die Ränder
        web.scrollView.bounces = false
        web.allowsLinkPreview = false
        web.load(URLRequest(url: URL(string: "gymapp://localhost/index.html")!))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

/// Liefert Dateien aus dem App-Paket (index.html) unter gymapp://localhost/…
final class BundleFileHandler: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let name = url.lastPathComponent.isEmpty || url.path == "/" ? "index.html" : url.lastPathComponent
        guard let file = Bundle.main.url(forResource: name, withExtension: nil),
              let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let type: String
        switch file.pathExtension.lowercased() {
        case "html": type = "text/html; charset=utf-8"
        case "png": type = "image/png"
        case "js": type = "text/javascript; charset=utf-8"
        case "css": type = "text/css; charset=utf-8"
        default: type = "application/octet-stream"
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": type, "Content-Length": "\(data.count)"])!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

// MARK: - Brücke zur Web-App

@MainActor
final class Bridge: NSObject, WKScriptMessageHandlerWithReply {
    weak var webView: WKWebView?

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else {
            replyHandler(["ok": false, "error": "bad"], nil)
            return
        }
        let ok: [String: Any] = ["ok": true]

        switch type {
        case "haptic":
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            replyHandler(ok, nil)

        case "vibrate":
            // Dreimal kurz, damit man es auch in der Tasche merkt
            for i in 0..<3 {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.6) {
                    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                }
            }
            replyHandler(ok, nil)

        case "awake":
            UIApplication.shared.isIdleTimerDisabled = (body["on"] as? Bool) ?? false
            replyHandler(ok, nil)

        case "permission":
            Task { @MainActor in
                let granted = await Self.ensurePermission()
                replyHandler(granted ? ok : ["ok": false, "error": "denied"], nil)
            }

        case "schedule":
            guard let id = body["id"] as? String else { replyHandler(["ok": false, "error": "id"], nil); return }
            let seconds = max(1, (body["seconds"] as? NSNumber)?.doubleValue ?? 1)
            Task { @MainActor in
                guard await Self.ensurePermission() else {
                    replyHandler(["ok": false, "error": "denied"], nil)
                    return
                }
                let planned = await Self.schedule(id: id, seconds: seconds)
                replyHandler(planned ? ok : ["ok": false, "error": "failed"], nil)
            }

        case "cancel":
            if let id = body["id"] as? String {
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
            }
            replyHandler(ok, nil)

        case "share":
            share(body: body, replyHandler: replyHandler)

        default:
            replyHandler(["ok": false, "error": "unknown"], nil)
        }
    }

    /// Erlaubnis prüfen, beim ersten Mal anfragen
    nonisolated static func ensurePermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        switch status {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        default:
            return false
        }
    }

    /// Mitteilung "⏱ Pause vorbei" in `seconds` Sekunden planen
    nonisolated static func schedule(id: String, seconds: Double) async -> Bool {
        let content = UNMutableNotificationContent()
        content.title = "⏱ Pause vorbei"
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    /// CSV als Datei über das Teilen-Menü anbieten (dort "In Dateien sichern")
    private func share(body: [String: Any], replyHandler: @escaping (Any?, String?) -> Void) {
        guard let text = body["text"] as? String else { replyHandler(["ok": false, "error": "text"], nil); return }
        let raw = (body["filename"] as? String) ?? "gym-sicherung.csv"
        let name = (raw as NSString).lastPathComponent.isEmpty ? "gym-sicherung.csv" : (raw as NSString).lastPathComponent
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            replyHandler(["ok": false, "error": "write"], nil)
            return
        }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, completed, _, _ in
            replyHandler(completed ? ["ok": true] : ["ok": false, "error": "declined"], nil)
        }
        sheet.popoverPresentationController?.sourceView = webView
        guard var top = webView?.window?.rootViewController else {
            replyHandler(["ok": false, "error": "window"], nil)
            return
        }
        while let presented = top.presentedViewController { top = presented }
        top.present(sheet, animated: true)
    }
}
