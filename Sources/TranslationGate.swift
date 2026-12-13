import Foundation

/// 把「請求是否仍是最新」與「選取是否仍在」分開。
/// 失去選取只影響顯示，不影響結果落地；只有選到新文字才遞增 generation。
struct TranslationGate {
    private(set) var generation = 0
    private(set) var selectionActive = false

    mutating func beginRequest() -> Int {
        generation += 1
        selectionActive = true
        return generation
    }

    mutating func loseSelection() {
        selectionActive = false
    }

    func canStore(_ generation: Int) -> Bool {
        generation == self.generation
    }

    func canDisplay(_ generation: Int) -> Bool {
        generation == self.generation && selectionActive
    }
}
