import Testing
import Foundation
@testable import NnCredentialKit

struct PendingEmailChangeStoreTests {
    @Test
    func `Returns saved email within the max age`() throws {
        let email = "new@gmail.com"
        let savedDate = makeDate()
        let sut = makeSUT(maxAge: 60).sut

        sut.save(email, date: savedDate)

        let consumed = try #require(sut.consume(now: savedDate.addingTimeInterval(30)))
        #expect(consumed == email)
    }

    @Test
    func `Returns nil after the pending email has been consumed once`() {
        let savedDate = makeDate()
        let sut = makeSUT().sut

        sut.save("new@gmail.com", date: savedDate)
        _ = sut.consume(now: savedDate)

        #expect(sut.consume(now: savedDate) == nil)
    }

    @Test
    func `Returns nil when the pending email is older than the max age`() {
        let savedDate = makeDate()
        let sut = makeSUT(maxAge: 60).sut

        sut.save("new@gmail.com", date: savedDate)

        #expect(sut.consume(now: savedDate.addingTimeInterval(61)) == nil)
    }

    @Test
    func `Clears an expired pending email`() {
        let savedDate = makeDate()
        let (sut, defaults) = makeSUT(maxAge: 60)

        sut.save("new@gmail.com", date: savedDate)
        _ = sut.consume(now: savedDate.addingTimeInterval(61))

        #expect(defaults.string(forKey: makeEmailKey()) == nil)
    }

    @Test
    func `Returns nil when the saved date is missing`() {
        let (sut, defaults) = makeSUT()

        defaults.set("new@gmail.com", forKey: makeEmailKey())

        #expect(sut.consume() == nil)
    }

    @Test
    func `Returns nil when nothing was saved`() {
        let sut = makeSUT().sut

        #expect(sut.consume() == nil)
    }

    @Test
    func `Returns the most recently saved email`() throws {
        let latestEmail = "latest@gmail.com"
        let savedDate = makeDate()
        let sut = makeSUT().sut

        sut.save("first@gmail.com", date: savedDate)
        sut.save(latestEmail, date: savedDate)

        let consumed = try #require(sut.consume(now: savedDate))
        #expect(consumed == latestEmail)
    }

    @Test
    func `Stores the pending email under the configured key prefix`() throws {
        let email = "new@gmail.com"
        let prefix = "CustomPrefix"
        let (sut, defaults) = makeSUT(keyPrefix: prefix)

        sut.save(email)

        let stored = try #require(defaults.string(forKey: makeEmailKey(prefix: prefix)))
        #expect(stored == email)
    }
}


// MARK: - Helpers
private extension PendingEmailChangeStoreTests {
    func makeDate() -> Date {
        return Date(timeIntervalSinceReferenceDate: 0)
    }

    func makeEmailKey(prefix: String = "NnCredentialKit") -> String {
        return "\(prefix).pendingEmailChange"
    }
}


// MARK: - SUT
private extension PendingEmailChangeStoreTests {
    func makeSUT(maxAge: TimeInterval = 60 * 60 * 72, keyPrefix: String = "NnCredentialKit") -> (sut: PendingEmailChangeStore, defaults: UserDefaults) {
        let defaults = UserDefaults(suiteName: "PendingEmailChangeStoreTests-\(UUID().uuidString)")!
        let sut = PendingEmailChangeStore(defaults: defaults, maxAge: maxAge, keyPrefix: keyPrefix)

        return (sut, defaults)
    }
}
