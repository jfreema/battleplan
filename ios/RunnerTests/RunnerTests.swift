import FirebaseAuth
import FirebaseFunctions
import UserNotifications
import XCTest

@testable import Runner

/// What a tap on Going, Maybe or Can't go on a reminder comes to (#228,
/// NotificationAnswers.swift). Run from Xcode, or with
/// `xcodebuild test -workspace ios/Runner.xcworkspace -scheme dev`.
class NotificationAnswersTests: XCTestCase {
  private let reminder: [AnyHashable: Any] = [
    "rsvpEventId": "e1", "rsvpParticipantId": "emma", "rsvpUid": "maria", "route": "/g/g1/e/e1",
  ]

  func testTheButtonsAreTheServersCategories() {
    XCTAssertEqual(ReminderButtons(rawValue: "RSVP")?.answers, [.going, .maybe, .notGoing])
    XCTAssertEqual(ReminderButtons(rawValue: "RSVP_NO_MAYBE")?.answers, [.going, .notGoing])
    XCTAssertEqual(ReminderAnswer.allCases.map(\.rawValue), ["going", "maybe", "not_going"])
    XCTAssertEqual(ReminderAnswer.allCases.map(\.title), ["Going", "Maybe", "Can't go"])
  }

  func testAnswersOnlyItsOwnButtons() {
    for answer in ReminderAnswer.allCases {
      XCTAssertEqual(ReminderAnswer(actionIdentifier: answer.actionIdentifier), answer)
    }
    for other in [
      UNNotificationDefaultActionIdentifier, UNNotificationDismissActionIdentifier, "going", "RSVP_yes", "",
    ] {
      XCTAssertNil(ReminderAnswer(actionIdentifier: other), other)
    }
  }

  func testReadsWhoWasAskedAboutWhom() {
    let question = ReminderQuestion(reminder)
    XCTAssertEqual(question?.eventId, "e1")
    XCTAssertEqual(question?.participantId, "emma")
    XCTAssertEqual(question?.uid, "maria")
    for key in ["rsvpEventId", "rsvpParticipantId", "rsvpUid"] {
      XCTAssertNil(ReminderQuestion(reminder.filter { $0.key as? String != key }), key)
    }
  }

  func testReadsTheServersReply() {
    XCTAssertEqual(AnswerOutcome(reply: ["saved": true, "waiting": 2]), .saved(waiting: 2))
    XCTAssertEqual(
      AnswerOutcome(reply: ["saved": false, "why": "Not saved: Practice was canceled."]),
      .refused(why: "Not saved: Practice was canceled."))
    // Never taken for saved.
    XCTAssertEqual(AnswerOutcome(reply: nil), .unknown)
    XCTAssertEqual(AnswerOutcome(reply: "ok"), .unknown)
    XCTAssertEqual(AnswerOutcome(reply: ["waiting": 2]), .unknown)
  }

  func testSaysWhatWentWrong() {
    func outcome(_ domain: String, _ code: Int) -> AnswerOutcome {
      AnswerOutcome(error: NSError(domain: domain, code: code))
    }
    for code in [NSURLErrorNotConnectedToInternet, NSURLErrorCannotFindHost, NSURLErrorDataNotAllowed] {
      XCTAssertEqual(outcome(NSURLErrorDomain, code), .offline)
    }
    XCTAssertEqual(outcome(AuthErrorDomain, AuthErrorCode.networkError.rawValue), .offline)
    XCTAssertEqual(outcome(AuthErrorDomain, AuthErrorCode.userTokenExpired.rawValue), .signedOut)
    XCTAssertEqual(outcome(AuthErrorDomain, AuthErrorCode.userDisabled.rawValue), .signedOut)
    // Still signed in: Wi-Fi with a page to log in to answers with nonsense.
    XCTAssertEqual(outcome(AuthErrorDomain, AuthErrorCode.internalError.rawValue), .notSetUp)

    func refusal(_ code: FunctionsErrorCode) -> AnswerOutcome {
      outcome(FunctionsErrorDomain, code.rawValue)
    }
    XCTAssertEqual(refusal(.unauthenticated), .signedOut)
    XCTAssertEqual(refusal(.resourceExhausted), .tooMany)
    // The app is out before the server's part of this.
    XCTAssertEqual(refusal(.notFound), .notSetUp)
    // It may have been saved before the connection went.
    XCTAssertEqual(refusal(.deadlineExceeded), .unknown)
    XCTAssertEqual(refusal(.internal), .unknown)
    XCTAssertEqual(outcome(NSURLErrorDomain, NSURLErrorNetworkConnectionLost), .unknown)
  }

  func testEveryNoticeSaysItWasNotSaved() {
    let asked = "Practice tomorrow at 6:00 PM. Is Emma going?"
    let lost: [AnswerOutcome] = [
      .refused(why: "Not saved: Practice was canceled."), .offline, .signedOut, .someoneElse, .notSetUp, .tooMany,
    ]
    for outcome in lost {
      XCTAssertTrue(outcome.notice(asked: asked).hasPrefix("Not saved: "), "\(outcome)")
    }
    XCTAssertEqual(AnswerOutcome.unknown.notice(asked: asked), "Your answer may not be saved. \(asked)")
    // Its buttons are there again only where the same tap could work.
    XCTAssertEqual((lost + [.unknown]).filter(\.canTryAgain), [.offline, .unknown])
    XCTAssertEqual(AnswerOutcome.offline.notice(asked: asked), "Not saved: no connection. \(asked)")
  }
}
