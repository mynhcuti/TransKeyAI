import XCTest
@testable import TransKeyCore

final class SharedSettingsStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "com.transkeyai.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testSaveLoadAndResetSettings() {
        let store = SharedSettingsStore(userDefaults: defaults)

        let initial = store.load()
        XCTAssertEqual(initial.targetLanguage, .simplifiedChinese)
        XCTAssertTrue(initial.telexEnabled)

        var updated = initial
        updated.targetLanguage = .traditionalChinese
        updated.tone = .gaming
        updated.telexEnabled = false
        updated.backendBaseURL = "https://custom.transkey.dev"
        store.save(updated)

        let reloaded = store.load()
        XCTAssertEqual(reloaded, updated)

        store.reset()
        XCTAssertEqual(store.load(), TransKeySettings())
    }
}
