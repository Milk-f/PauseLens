import Foundation

enum SettingsTab: Int {
    case general = 0
    case ai = 1
    case permission = 2
}

protocol AppWindowActions: AnyObject {
    func requestAccessibility()
    func openAccessibilitySettings()
    func translateCurrentSelection()
    func openLogs()
    func runDiagnostics()
    func settingsChanged()
    func showSettings(tab: SettingsTab)
}
