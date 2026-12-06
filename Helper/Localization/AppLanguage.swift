import Foundation
import SwiftUI

// MARK: - AppLanguage

/// 应用内语言选择（v2 手册 language_selection_dialog：English / 简体中文 / Português (Brasil)）。
/// system = 跟随系统语言（首次启动默认值），其余为显式覆盖。
/// 持久化在 UserDefaults（key: helper.appLanguage），供 L10n 在启动时恢复。
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case en
    case zhHans
    case ptBR

    var id: String { rawValue }

    /// 语言选择对话框的三个固定选项（手册实证只有三个；system 不出现在对话框里，
    /// 但作为未选择时的默认值仍可解析显示）。
    static let selectable: [AppLanguage] = [.en, .zhHans, .ptBR]

    /// 选项显示名：三种语言始终以自身母语展示（不翻译）；「跟随系统」随当前语言翻译。
    /// @MainActor：读取 L10n.shared（MainActor 隔离），调用方均为 SwiftUI 视图（MainActor）。
    @MainActor
    var displayName: String {
        switch self {
        case .system: return L10n.shared.t("System")
        case .en: return "English"
        case .zhHans: return "简体中文"
        case .ptBR: return "Português (Brasil)"
        }
    }

    static let storageKey = "helper.appLanguage"

    /// 当前持久化的选择（App 启动时由 L10n 读取）。
    static var stored: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: storageKey) ?? "") ?? .system
    }

    /// 系统首选语言映射到的具体语言（供 .system 分支解析）。
    static var systemLanguage: AppLanguage {
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
        if preferred.hasPrefix("zh") { return .zhHans }
        if preferred.hasPrefix("pt") { return .ptBR }
        return .en
    }
}

// MARK: - L10n

/// 应用内字符串本地化中心（纯 Swift 翻译字典方案，编译期确定，无 .strings / String Catalog 依赖）。
/// - key 约定：key 即英文原文；en 分支直接回退 key，因此无需英文字典。
/// - 作为 ObservableObject 注入环境：切换语言后 objectWillChange 触发，
///   所有经 `l10n.t(...)` 取文本的视图立即刷新（无需重启 App）。
/// - Widget 是独立进程，不使用本类；Widget 侧文案见 HelperWidget/WidgetL10n.swift。
/// - 非视图上下文（通知、PDF、Widget 快照）直接访问 `L10n.shared`。
@MainActor
final class L10n: ObservableObject {
    static let shared = L10n()

    /// 当前生效语言。@Published 驱动全量视图刷新。
    @Published private(set) var language: AppLanguage

    private init() {
        language = AppLanguage.stored
    }

    /// 切换语言并持久化；重复设置同一语言时静默返回。
    func set(_ new: AppLanguage) {
        guard new != language else { return }
        language = new
        UserDefaults.standard.set(new.rawValue, forKey: AppLanguage.storageKey)
    }

    /// 取翻译文本；缺失 key 时回退英文原文（key 本身），保证永不返回空串。
    func t(_ key: String) -> String {
        table[key] ?? key
    }

    /// 格式化翻译文本（String(format:) 薄封装，翻译串内可含 %@ / %d 占位符）。
    func tf(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), locale: nil, arguments: arguments)
    }

    /// 当前语言的翻译表。system 分支按系统首选语言解析。
    private var table: [String: String] {
        switch language {
        case .system: return Self.table(for: AppLanguage.systemLanguage)
        case .en: return Self.en
        case .zhHans: return Self.zhHans
        case .ptBR: return Self.ptBR
        }
    }

    private static func table(for language: AppLanguage) -> [String: String] {
        switch language {
        case .system, .en: return en
        case .zhHans: return zhHans
        case .ptBR: return ptBR
        }
    }

    // MARK: - 12 默认类别名（显示层映射）

    /// 默认类别在数据层始终存英文原名（SeedData 不变）；本映射仅在显示层生效，
    /// 用户手动改名后 name 不再命中英文默认名，自然显示用户名。
    func displayName(for category: Category) -> String {
        displayName(forCategoryNamed: category.name)
    }

    func displayName(forCategoryNamed name: String) -> String {
        switch language {
        case .en:
            return name
        case .system:
            switch AppLanguage.systemLanguage {
            case .zhHans: return Self.zhHansCategoryNames[name] ?? name
            case .ptBR: return Self.ptBRCategoryNames[name] ?? name
            case .system, .en: return name
            }
        case .zhHans: return Self.zhHansCategoryNames[name] ?? name
        case .ptBR: return Self.ptBRCategoryNames[name] ?? name
        }
    }

    // MARK: - UI 字符串字典（key = 英文原文）

    /// en：key 即英文原文，直接回退，无需查表。
    private static let en: [String: String] = [:]

    private static let zhHans: [String: String] = [
        // 通用 / 导航
        "System": "跟随系统",
        "Settings": "设置",
        "About": "关于",
        "Save": "保存",
        "Cancel": "取消",
        "Delete": "删除",
        "Other": "其他",

        // HomeView
        "Export PDF report": "导出 PDF 报告",
        "Balance: %.1f / 10": "平衡度：%.1f / 10",
        "Balance": "平衡度",
        "What small step can you take today?": "今天你能迈出哪一小步？",
        "No tasks yet — add one to get started.": "还没有任务——加一个开始吧。",
        "Add Task": "添加任务",
        "Mark as done": "标记为完成",
        "Mark as not done": "标记为未完成",
        "Any thoughts or reflections?": "有什么想法或感悟吗？",
        "Notes, feelings, or anything you want to remember...": "笔记、感受，或任何你想记住的东西……",
        // v2.3.0 任务树 / 编辑历史
        "Update": "更新",
        "Add Subtask": "添加子任务",
        "Move Up": "上移",
        "Move Down": "下移",
        "Task options": "任务选项",
        "Could not generate the PDF report.": "无法生成 PDF 报告。",
        "Your report is ready": "报告已生成",
        "Share PDF": "分享 PDF",

        // ReflectionInputField
        "Stop recording": "停止录音",
        "Start dictation": "开始语音输入",

        // AssessmentView
        "How are you feeling today?": "你今天感觉如何？",
        "What is your satisfaction level regarding %@ today?": "今天你对「%@」的满意程度如何？",
        "Not satisfied": "不满意",
        "Very satisfied": "非常满意",
        // v2.1.0 TabBar / 生活之轮预览页
        "New": "新增",
        "Recent": "最近",
        "Stats": "统计",
        "Create your wheel of life": "创建生活之轮",
        "Your wheel of life": "你的生活之轮",
        "Close": "关闭",
        "Error": "错误",
        "OK": "好",
        "Assessment": "评估",

        // HistoryView / CategoryDetailView 统计
        "Last record": "最近记录",
        "Maximum": "最高",
        "Minimum": "最低",
        "Average": "平均",
        "No assessments yet.": "还没有评估记录。",
        "Not enough assessments yet — complete at least two to see a trend.": "评估次数还不够——至少完成两次才能看到趋势。",

        // CategoriesView / AddCategorySheet
        "Add category": "新增类别",
        "Add Category": "新增类别",
        "Name": "名称",
        "Category name": "类别名称",
        "Category": "类别",
        "No categories available.": "暂无可用类别。",
        "Color": "颜色",
        "Color %@": "颜色 %@",

        // CategoryDetailView / CategoryTaskSheet
        "Tasks": "任务",
        "Add task": "新增任务",
        "Task": "任务",
        "What do you want to do?": "你想做点什么？",
        "Delete \"%@\"?": "删除「%@」？",
        "Delete Category": "删除类别",
        "Tasks in this category will be removed. Your past assessments are kept.": "该类别下的任务会被删除，过往评估记录会保留。",

        // SettingsView
        "Language": "语言",
        "Choose the app display language.": "选择 App 的显示语言。",
        "Reassessment reminders": "复评提醒",
        "Enable reminders": "开启提醒",
        "Frequency": "频率",
        "Weekly": "每周",
        "Monthly": "每月",
        "Time": "时间",
        "Reminds every Monday at %@.": "每周一 %@ 提醒你。",
        "Reminds on the 1st of each month at %@.": "每月 1 号 %@ 提醒你。",
        "Data": "数据",
        "Generating report…": "正在生成报告…",
        "About whelper": "关于 whelper",

        // AboutView
        "Version %@ (Build %@)": "版本 %@（Build %@）",
        "All features are free. No subscriptions, no in-app purchases.": "所有功能全部免费，没有订阅，也没有内购。",
        "Your scores and reflections stay on your device.": "你的分数和感悟只保存在你的设备上。",

        // OnboardingView（手册 4 步）
        "Skip": "跳过",
        "Next": "下一步",
        "Get Started": "开始使用",
        "Define the most important categories of your life": "定义你人生中最重要的类别",
        "Give a score of 0 to 10 to each category": "为每个类别打 0 到 10 分",
        "Discover which areas need attention": "发现需要关注的领域",
        "Define the next steps to go further": "定义下一步，走得更远",

        // SpeechService
        "Speech recognition is unavailable right now.": "语音识别当前不可用。",
        "Microphone access was denied. Type your entry instead.": "麦克风权限被拒绝，请改用键盘输入。",
        "Speech recognition permission was denied. Type your entry instead.": "语音识别权限被拒绝，请改用键盘输入。",

        // ReminderService
        "Time to reassess": "该复评啦",
        "Take a few minutes to rate your wheel of life and see how things have shifted.": "花几分钟给人生之轮打打分，看看最近有什么变化。",

        // PDFReportService
        "Wheel of Life Report": "whelper 报告",
        "Category scores": "类别得分",
        "Balance trend": "平衡度趋势",
        "Action steps": "行动步骤",
        "%1$d of %2$d action steps completed (%3$d%%).": "已完成 %1$d / %2$d 个行动步骤（%3$d%%）。",
        "Reflection": "感悟",
        "Generated by whelper · All features are free. Data stays on your device.": "由 whelper 生成 · 所有功能免费 · 数据仅保存在设备上。",

        // WheelChartView 无障碍
        "Wheel of Life": "人生之轮",
        "No assessment yet": "还没有评估记录"
    ]

    private static let ptBR: [String: String] = [
        // 通用 / 导航
        "System": "Sistema",
        "Settings": "Configurações",
        "About": "Sobre",
        "Save": "Salvar",
        "Cancel": "Cancelar",
        "Delete": "Excluir",
        "Other": "Outros",

        // HomeView
        "Export PDF report": "Exportar relatório PDF",
        "Balance: %.1f / 10": "Equilíbrio: %.1f / 10",
        "Balance": "Equilíbrio",
        "What small step can you take today?": "Que pequeno passo você pode dar hoje?",
        "No tasks yet — add one to get started.": "Nenhuma tarefa ainda — adicione uma para começar.",
        "Add Task": "Adicionar tarefa",
        "Mark as done": "Marcar como concluído",
        "Mark as not done": "Marcar como não concluído",
        "Any thoughts or reflections?": "Algum pensamento ou reflexão?",
        "Notes, feelings, or anything you want to remember...": "Notas, sentimentos ou qualquer coisa que queira lembrar...",
        // v2.3.0 任务树 / 编辑历史
        "Update": "Atualizar",
        "Add Subtask": "Adicionar subtarefa",
        "Move Up": "Mover para cima",
        "Move Down": "Mover para baixo",
        "Task options": "Opções da tarefa",
        "Could not generate the PDF report.": "Não foi possível gerar o relatório PDF.",
        "Your report is ready": "Seu relatório está pronto",
        "Share PDF": "Compartilhar PDF",

        // ReflectionInputField
        "Stop recording": "Parar a gravação",
        "Start dictation": "Iniciar o ditado",

        // AssessmentView
        "How are you feeling today?": "Como você está se sentindo hoje?",
        "What is your satisfaction level regarding %@ today?": "Qual é o seu nível de satisfação em relação a %@ hoje?",
        "Not satisfied": "Nada satisfeito",
        "Very satisfied": "Muito satisfeito",
        // v2.1.0 TabBar / 生活之轮预览页
        "New": "Novo",
        "Recent": "Recente",
        "Stats": "Estatísticas",
        "Create your wheel of life": "Criar sua roda da vida",
        "Your wheel of life": "Sua roda da vida",
        "Close": "Fechar",
        "Error": "Erro",
        "OK": "OK",
        "Assessment": "Avaliação",

        // HistoryView / CategoryDetailView 统计
        "Last record": "Último registro",
        "Maximum": "Máximo",
        "Minimum": "Mínimo",
        "Average": "Média",
        "No assessments yet.": "Ainda não há avaliações.",
        "Not enough assessments yet — complete at least two to see a trend.": "Ainda não há avaliações suficientes — complete pelo menos duas para ver uma tendência.",

        // CategoriesView / AddCategorySheet
        "Add category": "Adicionar categoria",
        "Add Category": "Adicionar categoria",
        "Name": "Nome",
        "Category name": "Nome da categoria",
        "Category": "Categoria",
        "No categories available.": "Não há categorias disponíveis.",
        "Color": "Cor",
        "Color %@": "Cor %@",

        // CategoryDetailView / CategoryTaskSheet
        "Tasks": "Tarefas",
        "Add task": "Adicionar tarefa",
        "Task": "Tarefa",
        "What do you want to do?": "O que você quer fazer?",
        "Delete \"%@\"?": "Excluir \"%@\"?",
        "Delete Category": "Excluir categoria",
        "Tasks in this category will be removed. Your past assessments are kept.": "As tarefas desta categoria serão removidas. Suas avaliações anteriores são mantidas.",

        // SettingsView
        "Language": "Idioma",
        "Choose the app display language.": "Escolha o idioma de exibição do app.",
        "Reassessment reminders": "Lembretes de reavaliação",
        "Enable reminders": "Ativar lembretes",
        "Frequency": "Frequência",
        "Weekly": "Semanal",
        "Monthly": "Mensal",
        "Time": "Horário",
        "Reminds every Monday at %@.": "Lembra todas as segundas-feiras às %@.",
        "Reminds on the 1st of each month at %@.": "Lembra no dia 1 de cada mês às %@.",
        "Data": "Dados",
        "Generating report…": "Gerando o relatório…",
        "About whelper": "Sobre o whelper",

        // AboutView
        "Version %@ (Build %@)": "Versão %@ (build %@)",
        "All features are free. No subscriptions, no in-app purchases.": "Todos os recursos são gratuitos. Sem assinaturas, sem compras no app.",
        "Your scores and reflections stay on your device.": "Suas pontuações e reflexões ficam no seu dispositivo.",

        // OnboardingView（手册巴葡原文）
        "Skip": "Pular",
        "Next": "Avançar",
        "Get Started": "Começar",
        "Define the most important categories of your life": "Defina categorias importantes da sua vida",
        "Give a score of 0 to 10 to each category": "Dê uma nota de 0 - 10 para cada categoria",
        "Discover which areas need attention": "Descubra quais áreas precisam de atenção",
        "Define the next steps to go further": "Defina os próximos passos para ir mais longe",

        // SpeechService
        "Speech recognition is unavailable right now.": "O reconhecimento de voz não está disponível neste momento.",
        "Microphone access was denied. Type your entry instead.": "O acesso ao microfone foi negado. Digite sua entrada.",
        "Speech recognition permission was denied. Type your entry instead.": "A permissão de reconhecimento de voz foi negada. Digite sua entrada.",

        // ReminderService
        "Time to reassess": "Hora de reavaliar",
        "Take a few minutes to rate your wheel of life and see how things have shifted.": "Dedique alguns minutos para avaliar sua roda da vida e veja o que mudou.",

        // PDFReportService
        "Wheel of Life Report": "Relatório do whelper",
        "Category scores": "Pontuações por categoria",
        "Balance trend": "Tendência de equilíbrio",
        "Action steps": "Passos de ação",
        "%1$d of %2$d action steps completed (%3$d%%).": "%1$d de %2$d passos de ação concluídos (%3$d%%).",
        "Reflection": "Reflexão",
        "Generated by whelper · All features are free. Data stays on your device.": "Gerado pelo whelper · Todos os recursos são gratuitos. Os dados ficam no seu dispositivo.",

        // WheelChartView 无障碍
        "Wheel of Life": "Roda da Vida",
        "No assessment yet": "Ainda sem avaliações"
    ]

    // MARK: - 12 默认类别名映射（key = SeedData 英文原名）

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

    /// 巴西葡萄牙语类别名（手册原文，非 pt-PT）。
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
