import Foundation

/// Widget 侧字符串本地化（纯 Swift 字典，独立进程，不依赖主 App 的 L10n / AppStorage）。
/// Widget 语言跟随**系统语言**（Locale.preferredLanguages 首语言），不跟随主 App 内选定的语言；
/// 快照里的类别名 / 步骤标题由主 App 写入时已按所选语言翻译好，Widget 直接显示。
/// v2.0.0：巴西方言 pt-BR（非 pt-PT），Helper 字样统一为 whelper，步骤类型标签已删除。
enum WidgetL10n {
    enum Language {
        case en
        case zhHans
        case ptBR
    }

    /// 当前系统首选语言。
    private static var systemLanguage: Language {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
        if preferred.hasPrefix("zh") { return .zhHans }
        if preferred.hasPrefix("pt") { return .ptBR }
        return .en
    }

    /// 取 Widget 文案；缺失 key 时回退英文原文。
    static func t(_ key: String) -> String {
        switch systemLanguage {
        case .en: return key
        case .zhHans: return zhHans[key] ?? key
        case .ptBR: return ptBR[key] ?? key
        }
    }

    /// 默认类别显示名映射（placeholder 快照为英文原名；真实快照由主 App 写入时已翻译）。
    /// 命中英文默认名则翻译，否则原样返回（用户自定义名 / 已翻译名）。
    static func displayName(for categoryName: String) -> String {
        switch systemLanguage {
        case .en: return categoryName
        case .zhHans: return zhHansCategoryNames[categoryName] ?? categoryName
        case .ptBR: return ptBRCategoryNames[categoryName] ?? categoryName
        }
    }

    /// 格式化翻译文本。
    static func tf(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), locale: nil, arguments: arguments)
    }

    private static let zhHans: [String: String] = [
        // Widget 配置
        "Wheel of Life": "人生之轮",
        "Your balance wheel and today's tasks.": "你的平衡轮盘和今日任务。",

        // 小尺寸
        "Balance": "平衡度",
        "Open whelper to rate your wheel": "打开 whelper 给轮盘打分",

        // 中尺寸
        "%.1f balance": "平衡度 %.1f",
        "No data yet": "暂无数据",
        "Today's tasks": "今日任务",
        "Nothing pending. Great job!": "暂无待办，干得漂亮！",
        "Open whelper to add tasks.": "打开 whelper 添加任务。"
    ]

    private static let ptBR: [String: String] = [
        // Widget 配置
        "Wheel of Life": "Roda da Vida",
        "Your balance wheel and today's tasks.": "Sua roda de equilíbrio e as tarefas de hoje.",

        // 小尺寸
        "Balance": "Equilíbrio",
        "Open whelper to rate your wheel": "Abra o whelper para avaliar sua roda",

        // 中尺寸
        "%.1f balance": "Equilíbrio %.1f",
        "No data yet": "Ainda sem dados",
        "Today's tasks": "Tarefas de hoje",
        "Nothing pending. Great job!": "Nada pendente. Bom trabalho!",
        "Open whelper to add tasks.": "Abra o whelper para adicionar tarefas."
    ]

    private static let zhHansCategoryNames: [String: String] = [
        "Health and well-being": "健康与幸福",
        "Knowledge": "知识",
        "Emotional balance": "情绪平衡",
        "Career and work": "事业与工作",
        "Social contribution": "社会贡献",
        "Finances": "财务",
        "Friendship and family": "友谊与家人",
        "Affection and love": "爱与情感",
        "Social life": "社交生活",
        "Hobbies and fun": "爱好与乐趣",
        "Achievement and happiness": "成就与快乐",
        "Spirituality": "心灵"
    ]

    /// 巴西葡萄牙语类别名（手册原文）。
    private static let ptBRCategoryNames: [String: String] = [
        "Health and well-being": "Saúde e bem-estar",
        "Knowledge": "Conhecimento",
        "Emotional balance": "Equilíbrio emocional",
        "Career and work": "Carreira e trabalho",
        "Social contribution": "Contribuição social",
        "Finances": "Finanças",
        "Friendship and family": "Amizade e família",
        "Affection and love": "Afeto e amor",
        "Social life": "Vida social",
        "Hobbies and fun": "Hobbies e diversão",
        "Achievement and happiness": "Conquista e felicidade",
        "Spirituality": "Espiritualidade"
    ]
}
