import SwiftUI

@main struct ClockworkCalcApp: App {
    init() {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--ui-testing-reset") {
            if let bundle = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: bundle) }
            for name in ["history.json", "history.json.variables.json"] {
                try? FileManager.default.removeItem(at: URL.documentsDirectory.appending(path: name))
            }
        }
        #endif
    }
    @AppStorage("appearance") private var appearance = "dark"
    @StateObject private var model = CalculatorModel()
    var body: some Scene {
        WindowGroup { CalculatorView().environmentObject(model).tint(.calculatorAccent)
            .preferredColorScheme(appearance == "system" ? nil : (appearance == "dark" ? .dark : .light)) }
    }
}
