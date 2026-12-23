import Foundation
import Testing

@Suite("Whose leftovers they are")
struct AppLeftoversTests {
    let chrome: Set<String> = ["com.google.chrome"], canary: Set<String> = ["com.google.chrome.canary"]

    @Test("Another installed app with a longer id keeps its data",
          arguments: ["com.google.Chrome.canary", "com.google.Chrome.canary.plist", "com.google.Chrome.canary.savedState",
                      "EQHXZ8M8AV.com.google.Chrome.canary"])
    func siblings(entry: String) {
        #expect(AppLeftovers.belongsToOther(entry, mine: chrome, others: canary))
        #expect(!AppLeftovers.belongsToOther(entry, mine: canary, others: chrome))
    }

    @Test("The app's own data is still found",
          arguments: ["com.google.Chrome", "com.google.Chrome.plist", "com.google.Chrome.helper"])
    func own(entry: String) {
        #expect(!AppLeftovers.belongsToOther(entry, mine: chrome, others: canary))
    }
}
