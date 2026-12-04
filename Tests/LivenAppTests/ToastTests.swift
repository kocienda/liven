import XCTest
@testable import LivenAppCore

/// A window's toasts: each kind's icon, face and lifetime, a partial done, and every rule of the stack, what a post,
/// a keyed post, a repeated refusal, a close, a withdrawal, the clocks and the cap of four do.
final class ToastTests: XCTestCase {
    // MARK: The kinds

    func testOnlyAFailureIsRedAndMonospacedAndWrapsWhole() {
        for kind in Toast.Kind.allCases {
            let toast = Toast(kind, "words")
            XCTAssertEqual(toast.tint == .red, kind == .failure, "\(kind)")
            XCTAssertEqual(toast.monospaced, kind == .failure, "\(kind)")
            XCTAssertEqual(toast.lineLimit, kind == .failure ? nil : 3, "\(kind)")
        }
    }

    func testEachKindHasItsTintIconAndLifetime() {
        XCTAssertEqual(Toast.failure("x").symbol, "xmark.octagon.fill")
        XCTAssertEqual(Toast.failure("x").lifetime, .whileItHolds)
        XCTAssertEqual(Toast.progress("x").tint, .gray)
        XCTAssertNil(Toast.progress("x").symbol, "progress turns a spinner")
        XCTAssertEqual(Toast.progress("x").lifetime, .whileItHolds)
        XCTAssertEqual(Toast.note("x").tint, .gray)
        XCTAssertEqual(Toast.note("x").symbol, "info.circle.fill")
        XCTAssertEqual(Toast.note("x").lifetime, .whileItHolds)
        XCTAssertEqual(Toast.refusal("x").tint, .amber)
        XCTAssertEqual(Toast.refusal("x").symbol, "hand.raised.fill")
        XCTAssertEqual(Toast.refusal("x").lifetime, .timed(seconds: 6))
        XCTAssertEqual(Toast.guide("x").tint, .accent)
        XCTAssertEqual(Toast.guide("x").symbol, "pencil.tip")
        XCTAssertEqual(Toast.guide("x").lifetime, .whileItHolds)
        XCTAssertEqual(Toast.done("x").tint, .green)
        XCTAssertEqual(Toast.done("x").symbol, "checkmark.circle.fill")
        XCTAssertEqual(Toast.done("x").lifetime, .timed(seconds: 4))
    }

    func testOnlyADoneAndARefusalAreEvents() {
        for kind in Toast.Kind.allCases {
            XCTAssertEqual(Toast(kind, "words").isCondition, kind != .done && kind != .refusal, "\(kind)")
        }
    }

    func testAPartialDoneIsAmberWithAWarningAndStaysTheSame() {
        let partial = Toast.done("Added `x`, without: y", partial: true)
        XCTAssertEqual(partial.tint, .amber)
        XCTAssertEqual(partial.symbol, "exclamationmark.triangle.fill")
        XCTAssertEqual(partial.lifetime, .timed(seconds: 4))
    }

    func testOnlyADoneCanBePartial() {
        XCTAssertFalse(Toast(.refusal, "x", partial: true).partial)
        XCTAssertEqual(Toast(.refusal, "x", partial: true).tint, .amber)
        XCTAssertFalse(Toast(.failure, "x", partial: true).partial)
    }

    // MARK: Posting

    func testEveryMessageShowsNewestFirst() {
        var stack = ToastStack()
        stack.post(.failure("broke", key: .scene))
        stack.post(.progress("baking", key: .bake))
        stack.post(.done("saved"))
        XCTAssertEqual(stack.toasts, [.done("saved"), .progress("baking", key: .bake), .failure("broke", key: .scene)])
    }

    func testAKeyedMessageReplacesItsCardInPlace() {
        var stack = ToastStack()
        guard case let .added(bake) = stack.post(.progress("Baking 10%", key: .bake)) else { return XCTFail() }
        stack.post(.done("saved"))
        XCTAssertEqual(stack.post(.progress("Baking 50%", key: .bake)), .replaced(bake))
        XCTAssertEqual(stack.toasts, [.done("saved"), .progress("Baking 50%", key: .bake)])
        XCTAssertEqual(stack.cards[1].id, bake)
    }

    func testTheSameConditionPostedAgainChangesNothing() {
        var stack = ToastStack()
        guard case let .added(id) = stack.post(.failure("broke", key: .scene)) else { return XCTFail() }
        XCTAssertEqual(stack.post(.failure("broke", key: .scene)), .unchanged(id))
        XCTAssertEqual(stack.cards.count, 1)
    }

    func testARepeatedRefusalRestartsItsCardsClockRatherThanAddingOne() {
        var stack = ToastStack()
        guard case let .added(id) = stack.post(.refusal("Not here.")) else { return XCTFail() }
        stack.advance(by: 5)
        XCTAssertEqual(stack.post(.refusal("Not here.")), .restarted(id))
        XCTAssertEqual(stack.cards.count, 1)
        XCTAssertEqual(stack.cards[0].remaining, 6)
        stack.post(.refusal("Not there."))
        XCTAssertEqual(stack.cards.count, 2, "a refusal with other words is a card of its own")
    }

    func testARepeatedKeyedRefusalRestartsItsClock() {
        var stack = ToastStack()
        guard case let .added(id) = stack.post(.refusal("Not here.", key: .drag)) else { return XCTFail() }
        stack.advance(by: 3)
        XCTAssertEqual(stack.post(.refusal("Not here.", key: .drag)), .restarted(id))
        XCTAssertEqual(stack.cards[0].remaining, 6)
    }

    // MARK: Withdrawing and closing

    func testAWithdrawnKeyTakesItsCardOff() {
        var stack = ToastStack()
        stack.post(.refusal("Cannot drop here.", key: .drag))
        stack.post(.failure("broke", key: .scene))
        stack.withdraw(.drag)
        XCTAssertEqual(stack.toasts, [.failure("broke", key: .scene)])
        stack.withdraw(.scene)
        XCTAssertTrue(stack.toasts.isEmpty)
    }

    func testEveryCardCanBeClosed() {
        for kind in Toast.Kind.allCases {
            var stack = ToastStack()
            guard case let .added(id) = stack.post(Toast(kind, "words")) else { return XCTFail() }
            stack.close(id)
            XCTAssertTrue(stack.cards.isEmpty, "\(kind)")
        }
    }

    func testAConditionClosedByHandStaysClosedUntilItsTextChanges() {
        var stack = ToastStack()
        guard case let .added(id) = stack.post(.note("No style.", key: .style)) else { return XCTFail() }
        stack.close(id)
        XCTAssertEqual(stack.post(.note("No style.", key: .style)), .suppressed)
        XCTAssertTrue(stack.cards.isEmpty)
        guard case .added = stack.post(.note("Another style.", key: .style)) else { return XCTFail() }
        XCTAssertEqual(stack.toasts, [.note("Another style.", key: .style)])
    }

    func testAClosedConditionShowsAgainOnceItHasEndedAndHoldsAgain() {
        var stack = ToastStack()
        guard case let .added(id) = stack.post(.failure("broke", key: .scene)) else { return XCTFail() }
        stack.close(id)
        stack.withdraw(.scene)
        guard case .added = stack.post(.failure("broke", key: .scene)) else { return XCTFail() }
    }

    // MARK: The clocks

    func testADoneGoesAfterFourSecondsAndARefusalAfterSix() {
        var stack = ToastStack()
        guard case let .added(done) = stack.post(.done("saved")),
              case let .added(refusal) = stack.post(.refusal("no")) else { return XCTFail() }
        XCTAssertEqual(stack.advance(by: 3.5), [])
        XCTAssertEqual(stack.advance(by: 0.5), [done])
        XCTAssertEqual(stack.advance(by: 1.5), [])
        XCTAssertEqual(stack.advance(by: 0.5), [refusal])
        XCTAssertTrue(stack.cards.isEmpty)
    }

    func testAConditionNeverExpires() {
        var stack = ToastStack()
        stack.post(.failure("broke", key: .scene))
        stack.post(.guide("Click to add a point.", key: .guide))
        XCTAssertEqual(stack.advance(by: 1000), [])
        XCTAssertEqual(stack.cards.count, 2)
        XCTAssertNil(stack.nextExpiry)
    }

    func testTheClocksStopWhileTheWindowIsInTheBackground() {
        var stack = ToastStack()
        stack.windowIsKey = false
        stack.post(.done("saved"))
        XCTAssertEqual(stack.advance(by: 60), [])
        XCTAssertNil(stack.nextExpiry)
        stack.windowIsKey = true
        XCTAssertEqual(stack.nextExpiry, 4)
        XCTAssertEqual(stack.advance(by: 4).count, 1)
    }

    func testTheClockStopsForTheCardUnderThePointerAlone() {
        var stack = ToastStack()
        guard case let .added(held) = stack.post(.done("one")),
              case let .added(running) = stack.post(.done("two")) else { return XCTFail() }
        stack.hovered = held
        XCTAssertTrue(stack.isHeld(held))
        XCTAssertFalse(stack.isHeld(running))
        XCTAssertEqual(stack.advance(by: 4), [running])
        XCTAssertEqual(stack.toasts, [.done("one")])
        stack.hovered = nil
        XCTAssertEqual(stack.advance(by: 4), [held])
    }

    func testNextExpiryIsTheSoonestRunningClock() {
        var stack = ToastStack()
        stack.post(.refusal("no"))
        stack.post(.done("saved"))
        XCTAssertEqual(stack.nextExpiry, 4)
        stack.advance(by: 1)
        XCTAssertEqual(stack.nextExpiry, 3)
    }

    // MARK: The cap

    func testAFifthCardPushesOutTheOldestTimedCard() {
        var stack = ToastStack()
        stack.post(.done("one"))
        stack.post(.done("two"))
        stack.post(.done("three"))
        stack.post(.done("four"))
        stack.post(.done("five"))
        XCTAssertEqual(stack.toasts.map(\.text), ["five", "four", "three", "two"])
        XCTAssertEqual(ToastStack.cap, 4)
    }

    func testAConditionIsNeverPushedOut() {
        var stack = ToastStack()
        stack.post(.failure("broke", key: .scene))
        for n in 1...6 { stack.post(.done("done \(n)")) }
        XCTAssertEqual(stack.toasts.count, 4)
        XCTAssertEqual(stack.toasts.last, .failure("broke", key: .scene))
        XCTAssertEqual(stack.toasts.prefix(3).map(\.text), ["done 6", "done 5", "done 4"])
    }

    func testANewEventIsNotLostWhenOnlyConditionsStand() {
        var stack = ToastStack()
        stack.post(.failure("broke", key: .scene))
        stack.post(.progress("baking", key: .bake))
        stack.post(.note("No style.", key: .style))
        stack.post(.guide("pen", key: .guide))
        stack.post(.done("saved"))
        XCTAssertEqual(stack.toasts.count, 5, "four conditions stand and the event shows above them")
        XCTAssertEqual(stack.toasts.first, .done("saved"))
    }

    // MARK: Unkeyed conditions

    func testAnUnkeyedConditionSentAgainIsOneCard() {
        var stack = ToastStack()
        guard case let .added(id) = stack.post(.note("Pasted at the playhead.")) else { return XCTFail() }
        XCTAssertEqual(stack.post(.note("Pasted at the playhead.")), .unchanged(id))
        XCTAssertEqual(stack.post(.failure("disk full")), .added(id + 1))
        XCTAssertEqual(stack.post(.failure("disk full")), .unchanged(id + 1))
        XCTAssertEqual(stack.cards.count, 2)
    }

    func testARepeatedUnkeyedDoneRestartsItsClock() {
        var stack = ToastStack()
        guard case let .added(id) = stack.post(.done("saved")) else { return XCTFail() }
        stack.advance(by: 3)
        XCTAssertEqual(stack.post(.done("saved")), .restarted(id))
        XCTAssertEqual(stack.cards[0].remaining, 4)
    }

    func testUnkeyedConditionsArePushedOutPastTheCapButKeyedOnesNever() {
        var stack = ToastStack()
        stack.post(.failure("broke", key: .scene))
        for n in 1...6 { stack.post(.failure("not saved \(n)")) }
        XCTAssertEqual(stack.toasts.count, 4, "a failure no sender can withdraw does not grow the stack without end")
        XCTAssertEqual(stack.toasts.last, .failure("broke", key: .scene))
        XCTAssertEqual(stack.toasts.prefix(3).map(\.text), ["not saved 6", "not saved 5", "not saved 4"])
    }

    func testTimedCardsGoBeforeUnkeyedConditions() {
        var stack = ToastStack()
        stack.post(.note("a note"))
        stack.post(.done("one"))
        stack.post(.done("two"))
        stack.post(.done("three"))
        stack.post(.done("four"))
        XCTAssertEqual(stack.toasts.map(\.text), ["four", "three", "two", "a note"])
    }
}
