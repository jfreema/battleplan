import DeviceCheck
import FirebaseAppCheck
import FirebaseAuth
import FirebaseCore
import FirebaseFunctions
import Flutter
import UIKit
import UserNotifications

/// Answering a reminder from the notification itself, and the number on
/// BattlePlan's icon (#228, SPEC NOTIF-2 and NOTIF-12, ARCH §6.15).
///
/// Holding a reminder shows Going, Maybe and Can't go. A tap on one starts
/// the app in the background, where Flutter may be slow to start or not
/// start at all, so the answer goes to the server from here. Whatever comes
/// of it, an answer that wasn't saved says so in a notification of its own:
/// iOS takes the reminder away at the tap, which would otherwise look like
/// it worked.
final class NotificationAnswers {
  static let shared = NotificationAnswers()

  private static let channelName = "app.getbattleplan/notification_answers"
  private static let optionsKey = "notificationAnswers.firebaseOptions"
  private static let emulatorHostKey = "notificationAnswers.emulatorHost"

  /// How long the server gets before the answer counts as unknown. iOS
  /// gives the app about 30 seconds.
  private static let answerWithin: TimeInterval = 20

  /// When the notice below shows by itself: after [answerWithin], and only
  /// if iOS ended the app before the answer came back.
  private static let noticeAfter: TimeInterval = 28

  private let center = UNUserNotificationCenter.current()

  // MARK: Starting up

  /// The buttons the server's `aps.category` names. Registered at every
  /// launch; iOS keeps them while the app isn't running.
  func registerButtons() {
    center.setNotificationCategories(
      Set(
        ReminderButtons.allCases.map { buttons in
          UNNotificationCategory(
            identifier: buttons.rawValue,
            actions: buttons.answers.map {
              UNNotificationAction(
                identifier: $0.actionIdentifier,
                title: $0.title,
                options: [],
                icon: UNNotificationActionIcon(systemImageName: $0.symbol)
              )
            },
            intentIdentifiers: []
          )
        }))
  }

  /// Dart's side: `start` once Firebase is up, and `setNumber`.
  func listen(on messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
      .setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "start":
          self?.keepOptions(emulatorHost: call.arguments as? String)
          result(nil)
        case "setNumber":
          self?.show(number: call.arguments as? Int ?? 0)
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  func show(number: Int) {
    if #available(iOS 16.0, *) {
      center.setBadgeCount(max(0, number))
    } else {
      UIApplication.shared.applicationIconBadgeNumber = max(0, number)
    }
  }

  // MARK: A tap on Going, Maybe or Can't go

  /// Takes a tap on one of our buttons, and returns false for anything else
  /// (a tap that opens the app).
  func handle(
    _ response: UNNotificationResponse, completionHandler: @escaping () -> Void
  ) -> Bool {
    guard let answer = ReminderAnswer(actionIdentifier: response.actionIdentifier) else {
      return false
    }
    let reminder = response.notification.request.content
    guard let question = ReminderQuestion(reminder.userInfo) else {
      completionHandler()
      return true
    }
    // First, in case iOS ends the app before the answer is back.
    let backup = post(.unknown, for: question, from: reminder, after: Self.noticeAfter)

    // Once, but a late answer still puts right what the notice says.
    var done = false
    let finish = { (outcome: AnswerOutcome) in
      let end = {
        if !done {
          done = true
          completionHandler()
        }
      }
      if case .saved(let waiting) = outcome {
        self.show(number: waiting)
        self.clear(backup: backup, about: question, then: end)
      } else {
        var notice = ""
        notice = self.post(outcome, for: question, from: reminder) {
          self.clear(backup: backup, about: question, except: notice, then: end)
        }
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.answerWithin + 2) {
      if !done { finish(.unknown) }
    }
    send(answer, to: question, then: finish)
    return true
  }

  private func send(
    _ answer: ReminderAnswer, to question: ReminderQuestion,
    then finish: @escaping (AnswerOutcome) -> Void
  ) {
    guard startFirebase() else { return finish(.notSetUp) }
    guard let uid = Auth.auth().currentUser?.uid else { return finish(.signedOut) }
    // A phone two parents share: the answer would go in as the wrong one.
    guard uid == question.uid else { return finish(.someoneElse) }

    let functions = Functions.functions(region: "us-central1")
    if let host = UserDefaults.standard.string(forKey: Self.emulatorHostKey) {
      functions.useEmulator(withHost: host, port: 5001)
    }
    let call = functions.httpsCallable("answerFromNotification")
    call.timeoutInterval = Self.answerWithin
    call.call([
      "eventId": question.eventId,
      "participantId": question.participantId,
      "status": answer.rawValue,
    ]) { result, error in
      finish(error.map(AnswerOutcome.init(error:)) ?? AnswerOutcome(reply: result?.data))
    }
  }

  // MARK: Notices

  /// Says what came of an answer that wasn't saved, in the reminder's
  /// place, and returns the notice's identifier. It carries what the
  /// reminder did, so a tap opens the event, and its buttons again when
  /// another try could work.
  ///
  /// Each notice has an identifier of its own. iOS takes the notification
  /// that was tapped away a moment after the tap, by identifier, so a notice
  /// answered from a notice would go with it.
  @discardableResult
  private func post(
    _ outcome: AnswerOutcome, for question: ReminderQuestion, from reminder: UNNotificationContent,
    after delay: TimeInterval? = nil, then done: (() -> Void)? = nil
  ) -> String {
    let content = UNMutableNotificationContent()
    // What the reminder asked, not what an earlier notice added to it.
    let asked = reminder.userInfo[ReminderQuestion.bodyKey] as? String ?? reminder.body
    content.title = reminder.title
    content.body = outcome.notice(asked: asked)
    content.sound = .default
    content.threadIdentifier = reminder.threadIdentifier
    content.userInfo = reminder.userInfo.merging([ReminderQuestion.bodyKey: asked]) { $1 }
    if outcome.canTryAgain { content.categoryIdentifier = reminder.categoryIdentifier }
    let identifier = "rsvp_\(UUID().uuidString)"
    let trigger = delay.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }
    center.add(
      UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    ) { _ in DispatchQueue.main.async { done?() } }
    return identifier
  }

  /// Takes away the backup notice and what's on the lock screen about
  /// [question]: everything once it's answered, or, with the new notice as
  /// [except], only the notices from earlier tries.
  private func clear(
    backup: String, about question: ReminderQuestion, except notice: String? = nil,
    then done: @escaping () -> Void
  ) {
    center.removePendingNotificationRequests(withIdentifiers: [backup])
    center.getDeliveredNotifications { [center] delivered in
      let old = delivered.map(\.request).filter {
        let info = $0.content.userInfo
        return $0.identifier != notice && ReminderQuestion(info) == question
          && (notice == nil || info[ReminderQuestion.bodyKey] != nil)
      }
      center.removeDeliveredNotifications(withIdentifiers: [backup] + old.map(\.identifier))
      DispatchQueue.main.async(execute: done)
    }
  }

  // MARK: Firebase without Flutter

  /// Keeps the settings Dart started Firebase with (lib/firebase_options_*),
  /// for a tap that starts the app without Flutter. [emulatorHost] is nil
  /// with the real Firebase, always so on prod.
  private func keepOptions(emulatorHost: String?) {
    UserDefaults.standard.set(emulatorHost, forKey: Self.emulatorHostKey)
    guard let options = FirebaseApp.app()?.options else { return }
    let kept = [
      "googleAppID": options.googleAppID,
      "gcmSenderID": options.gcmSenderID,
      "apiKey": options.apiKey,
      "projectID": options.projectID,
      "storageBucket": options.storageBucket,
      "clientID": options.clientID,
    ]
    UserDefaults.standard.set(kept.compactMapValues { $0 }, forKey: Self.optionsKey)
  }

  /// Whether Firebase is running, starting it the way Dart would if Flutter
  /// hasn't. Dart finds it running if the app is opened next.
  private func startFirebase() -> Bool {
    if FirebaseApp.app() != nil { return true }
    guard let kept = UserDefaults.standard.dictionary(forKey: Self.optionsKey) as? [String: String],
      let appID = kept["googleAppID"], let senderID = kept["gcmSenderID"]
    else { return false }
    let options = FirebaseOptions(googleAppID: appID, gcmSenderID: senderID)
    options.apiKey = kept["apiKey"]
    options.projectID = kept["projectID"]
    options.storageBucket = kept["storageBucket"]
    options.clientID = kept["clientID"]
    options.bundleID = Bundle.main.bundleIdentifier ?? options.bundleID
    let emulatorHost = UserDefaults.standard.string(forKey: Self.emulatorHostKey)
    // The emulators have no App Check to ask.
    AppCheck.setAppCheckProviderFactory(emulatorHost == nil ? AnswersAppCheckFactory() : nil)
    FirebaseApp.configure(options: options)
    if let emulatorHost { Auth.auth().useEmulator(withHost: emulatorHost, port: 9099) }
    return true
  }
}

/// App Check as lib/app/app_check.dart sets it up: App Attest, or
/// DeviceCheck where there is none, on prod, and the debug provider on dev.
private final class AnswersAppCheckFactory: NSObject, AppCheckProviderFactory {
  func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
    if Bundle.main.bundleIdentifier != "app.getbattleplan" { return AppCheckDebugProvider(app: app) }
    return DCAppAttestService.shared.isSupported
      ? AppAttestProvider(app: app) : DeviceCheckProvider(app: app)
  }
}

/// The two sets of buttons, by the category the server sends
/// (functions/src/notify/service.ts, ASK_CATEGORY).
enum ReminderButtons: String, CaseIterable {
  case all = "RSVP"
  /// For a team that doesn't take Maybe.
  case noMaybe = "RSVP_NO_MAYBE"

  var answers: [ReminderAnswer] {
    self == .all ? [.going, .maybe, .notGoing] : [.going, .notGoing]
  }
}

/// An answer, by the name it's stored under.
enum ReminderAnswer: String, CaseIterable {
  case going
  case maybe
  case notGoing = "not_going"

  /// Dart leaves these alone too (fcm_push_repository.dart).
  private static let prefix = "RSVP_"

  init?(actionIdentifier: String) {
    guard actionIdentifier.hasPrefix(Self.prefix) else { return nil }
    self.init(rawValue: String(actionIdentifier.dropFirst(Self.prefix.count)))
  }

  var actionIdentifier: String { Self.prefix + rawValue }

  var title: String {
    switch self {
    case .going: return "Going"
    case .maybe: return "Maybe"
    case .notGoing: return "Can't go"
    }
  }

  var symbol: String {
    switch self {
    case .going: return "checkmark.circle"
    case .maybe: return "questionmark.circle"
    case .notGoing: return "xmark.circle"
    }
  }
}

/// Who a reminder asked, about whom and what: the keys the server puts
/// beside `aps`.
struct ReminderQuestion: Equatable {
  let eventId: String
  let participantId: String
  /// Whose answer it is to give, by account.
  let uid: String

  /// What the reminder said, kept on a notice that replaced it.
  static let bodyKey = "rsvpAsked"

  init?(_ userInfo: [AnyHashable: Any]) {
    guard let eventId = userInfo["rsvpEventId"] as? String,
      let participantId = userInfo["rsvpParticipantId"] as? String,
      let uid = userInfo["rsvpUid"] as? String
    else { return nil }
    self.eventId = eventId
    self.participantId = participantId
    self.uid = uid
  }
}

/// What came of an answer.
enum AnswerOutcome: Equatable {
  /// Saved, with how many are still waiting, for the icon.
  case saved(waiting: Int)
  /// The server said no, in its own words: too late, canceled, read-only...
  case refused(why: String)
  case offline
  case signedOut
  /// Signed in as someone other than the reminder was for.
  case someoneElse
  /// Nothing was sent, for a reason only the app can show: this phone hasn't
  /// opened it since it was installed, or the server doesn't know this call
  /// yet.
  case notSetUp
  case tooMany
  /// Sent, or perhaps not, with nothing back.
  case unknown

  /// The server's reply (functions/src/answers/notification.ts).
  init(reply: Any?) {
    let reply = reply as? [String: Any]
    switch reply?["saved"] as? Bool {
    case true?: self = .saved(waiting: reply?["waiting"] as? Int ?? 0)
    case false?: self = .refused(why: reply?["why"] as? String ?? "Not saved: open BattlePlan to answer.")
    case nil: self = .unknown
    }
  }

  init(error: Error) {
    let error = error as NSError
    switch (error.domain, error.code) {
    case (NSURLErrorDomain, NSURLErrorNotConnectedToInternet),
      (NSURLErrorDomain, NSURLErrorDataNotAllowed),
      (NSURLErrorDomain, NSURLErrorInternationalRoamingOff),
      (NSURLErrorDomain, NSURLErrorCallIsActive),
      (NSURLErrorDomain, NSURLErrorCannotFindHost),
      (NSURLErrorDomain, NSURLErrorDNSLookupFailed),
      (NSURLErrorDomain, NSURLErrorCannotConnectToHost),
      // Refreshing the sign-in comes first, so nothing was sent.
      (AuthErrorDomain, AuthErrorCode.networkError.rawValue):
      self = .offline
    case (AuthErrorDomain, AuthErrorCode.userTokenExpired.rawValue),
      (AuthErrorDomain, AuthErrorCode.invalidUserToken.rawValue),
      (AuthErrorDomain, AuthErrorCode.userDisabled.rawValue),
      (AuthErrorDomain, AuthErrorCode.userNotFound.rawValue),
      (FunctionsErrorDomain, FunctionsErrorCode.unauthenticated.rawValue):
      self = .signedOut
    case (FunctionsErrorDomain, FunctionsErrorCode.resourceExhausted.rawValue):
      self = .tooMany
    // The sign-in couldn't be refreshed for another reason, such as Wi-Fi
    // with a page to log in to. Nothing was sent then either.
    case (AuthErrorDomain, _),
      (FunctionsErrorDomain, FunctionsErrorCode.notFound.rawValue),
      (FunctionsErrorDomain, FunctionsErrorCode.unimplemented.rawValue),
      (FunctionsErrorDomain, FunctionsErrorCode.invalidArgument.rawValue),
      (FunctionsErrorDomain, FunctionsErrorCode.permissionDenied.rawValue),
      (FunctionsErrorDomain, FunctionsErrorCode.failedPrecondition.rawValue):
      self = .notSetUp
    default:
      self = .unknown
    }
  }

  /// Whether the same tap could work a moment later. Answering twice does
  /// no harm.
  var canTryAgain: Bool { self == .offline || self == .unknown }

  /// What the notice says, with [asked], the reminder's own words, where
  /// its buttons are there to use again.
  func notice(asked: String) -> String {
    switch self {
    case .saved: return ""
    case .refused(let why): return why
    case .offline: return "Not saved: no connection. \(asked)"
    case .unknown: return "Your answer may not be saved. \(asked)"
    case .signedOut: return "Not saved: you're signed out. Open BattlePlan to sign in and answer."
    case .someoneElse:
      return "Not saved: this reminder was for someone else's account. Open BattlePlan to answer."
    case .notSetUp: return "Not saved: open BattlePlan to answer."
    case .tooMany: return "Not saved: that's a lot of answers at once. Open BattlePlan to answer."
    }
  }
}
