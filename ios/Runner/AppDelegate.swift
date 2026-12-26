import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Before launch ends, or iOS drops the tap that launched the app.
    // Firebase Messaging then gets its calls through FlutterAppDelegate.
    UNUserNotificationCenter.current().delegate = self
    NotificationAnswers.shared.registerButtons()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    NotificationAnswers.shared.listen(on: engineBridge.applicationRegistrar.messenger())
  }

  /// A tap on a notification, or on one of its buttons.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if NotificationAnswers.shared.handle(response, completionHandler: completionHandler) { return }
    super.userNotificationCenter(
      center, didReceive: response, withCompletionHandler: completionHandler)
  }

  /// A push that arrives while the app is open, when iOS leaves the icon's
  /// number to the app.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let content = notification.request.content
    if let number = content.badge { NotificationAnswers.shared.show(number: number.intValue) }
    // The number alone is no news for the app's own banner.
    if content.userInfo["kind"] as? String == "iconNumber" { return completionHandler([]) }
    super.userNotificationCenter(
      center, willPresent: notification, withCompletionHandler: completionHandler)
  }
}
