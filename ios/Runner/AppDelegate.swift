import AppTrackingTransparency
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AdTracking") else {
      return
    }
    // Called from lib/services/ad_consent.dart.
    FlutterMethodChannel(name: "programmable/tracking", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { [weak self] call, result in
        guard let self, call.method == "request" else {
          return result(FlutterMethodNotImplemented)
        }
        self.requestTracking(result)
      }
  }

  private var activeObserver: NSObjectProtocol?

  /// Shows the App Tracking Transparency dialog. iOS drops the request
  /// unless the app is active, so at launch it waits for that.
  private func requestTracking(_ result: @escaping FlutterResult) {
    guard UIApplication.shared.applicationState == .active else {
      activeObserver = NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
      ) { [weak self] _ in
        guard let self else { return }
        self.activeObserver.map(NotificationCenter.default.removeObserver)
        self.activeObserver = nil
        self.requestTracking(result)
      }
      return
    }
    ATTrackingManager.requestTrackingAuthorization { _ in
      DispatchQueue.main.async { result(nil) }
    }
  }
}
