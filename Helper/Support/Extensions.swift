import SwiftUI
import StoreKit
import UIKit

/// 数组安全下标。
extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

/// 日期格式器（缓存单例，分组与展示共用）。
enum AppDateFormatter {
    static let monthYear: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter
    }()

    static let keyMonth: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    static let day: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter
    }()

    static let weekdayDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter
    }()

    static let keyDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static let full: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}

/// 类别显示名（数据层存英文原名，显示层经 L10n 按语言翻译）。
/// name 命中默认英文原名才翻译；用户改名后显示用户名。
extension Category {
    @MainActor var displayName: String {
        L10n.shared.displayName(forCategoryNamed: name)
    }
}

/// 评分请求（第 3 次保存评估后调用一次）。
enum ReviewPrompter {
    private static let saveCountKey = "helper.assessmentSaveCount"

    /// 记一次评估保存；恰好第 3 次时触发系统评分弹窗（仅一次）。
    static func recordSaveAndPromptIfNeeded() {
        let defaults = UserDefaults.standard
        let count = defaults.integer(forKey: saveCountKey) + 1
        defaults.set(count, forKey: saveCountKey)
        guard count == 3 else { return }
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else { return }
        SKStoreReviewController.requestReview(in: scene)
    }
}
