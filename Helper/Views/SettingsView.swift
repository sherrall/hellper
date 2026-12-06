import SwiftUI

/// 设置页（v2 手册）：Language 行（选择对话框：English / 简体中文 / Português (Brasil)）
/// + 复评提醒（周/月）+ PDF 导出 + 关于页。切换语言即时生效，@AppStorage 持久化。
struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var l10n: L10n
    /// v2.3.2：设置页现在以 fullScreenCover/sheet 弹出（非 push），需自带关闭入口
    @Environment(\.dismiss) private var dismiss

    @AppStorage("helper.remindersEnabled") private var remindersEnabled = false
    @AppStorage("helper.reminderFrequency") private var reminderFrequencyRaw = ReminderService.Frequency.weekly.rawValue
    @AppStorage("helper.reminderHour") private var reminderHour = 9
    @AppStorage("helper.reminderMinute") private var reminderMinute = 0

    @State private var reminderTime: Date = {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = 9
        components.minute = 0
        return Calendar.current.date(from: components) ?? Date()
    }()

    @State private var showLanguageDialog = false
    @State private var pdfURL: URL?
    @State private var showShareSheet = false
    @State private var pdfError: String?
    @State private var isExportingPDF = false

    private var frequency: ReminderService.Frequency {
        ReminderService.Frequency(rawValue: reminderFrequencyRaw) ?? .weekly
    }

    var body: some View {
        Form {
            languageSection
            remindersSection
            dataSection
            aboutSection
        }
        .scrollContentBackground(.hidden)
        .background(Color.helperBg)
        .navigationTitle(l10n.t("Settings"))
        .navigationBarTitleDisplayMode(.large)
        // v2.3.2：左上角关闭按钮（fullScreenCover 无下滑手势，必须有显式出口）
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Text(l10n.t("Close"))
                        .font(AppFont.heading())
                        .foregroundStyle(Color.helperPrimary)
                }
                .accessibilityLabel(l10n.t("Close"))
            }
        }
        .sheet(isPresented: $showShareSheet) {
            if let pdfURL {
                ShareLinkView(pdfURL: pdfURL)
            }
        }
        .confirmationDialog(
            l10n.t("Language"),
            isPresented: $showLanguageDialog,
            titleVisibility: .visible
        ) {
            ForEach(AppLanguage.selectable) { option in
                Button(option.displayName) {
                    setLanguage(option)
                }
            }
            Button(l10n.t("Cancel"), role: .cancel) {}
        } message: {
            Text(l10n.t("Choose the app display language."))
        }
    }

    // MARK: - Language

    private var languageSection: some View {
        Section {
            Button {
                showLanguageDialog = true
            } label: {
                HStack {
                    Text(l10n.t("Language"))
                        .foregroundStyle(Color.helperTextPrimary)
                    Spacer()
                    Text(l10n.language.displayName)
                        .foregroundStyle(Color.helperTextSecondary)
                    Image(systemName: "chevron.right")
                        .font(AppFont.micro())
                        .foregroundStyle(Color.helperTextTertiary)
                }
            }
        }
    }

    /// 切换语言：L10n 持久化并触发全量视图刷新；Widget 快照按新语言重写类别名。
    private func setLanguage(_ option: AppLanguage) {
        l10n.set(option)
        appState.refreshWidgetSnapshot()
    }

    // MARK: - Reminders

    private var remindersSection: some View {
        Section(l10n.t("Reassessment reminders")) {
            Toggle(l10n.t("Enable reminders"), isOn: $remindersEnabled)
                .onChange(of: remindersEnabled) { enabled in
                    if enabled {
                        Task {
                            let granted = await ReminderService.requestAuthorization()
                            if granted {
                                reschedule()
                            } else {
                                remindersEnabled = false
                            }
                        }
                    } else {
                        ReminderService.cancelAll()
                    }
                }

            if remindersEnabled {
                Picker(l10n.t("Frequency"), selection: $reminderFrequencyRaw) {
                    ForEach(ReminderService.Frequency.allCases) { value in
                        Text(value.label(l10n)).tag(value.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: reminderFrequencyRaw) { _ in
                    reschedule()
                }

                DatePicker(
                    l10n.t("Time"),
                    selection: $reminderTime,
                    displayedComponents: .hourAndMinute
                )
                .onChange(of: reminderTime) { newValue in
                    let components = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                    reminderHour = components.hour ?? 9
                    reminderMinute = components.minute ?? 0
                    reschedule()
                }

                Text(subtitle)
                    .font(AppFont.caption())
                    .foregroundStyle(Color.helperTextSecondary)
            }
        }
    }

    private var subtitle: String {
        switch frequency {
        case .weekly:
            return l10n.tf("Reminds every Monday at %@.", AppDateFormatter.time.string(from: reminderTime))
        case .monthly:
            return l10n.tf("Reminds on the 1st of each month at %@.", AppDateFormatter.time.string(from: reminderTime))
        }
    }

    private func reschedule() {
        ReminderService.schedule(
            frequency: frequency,
            hour: reminderHour,
            minute: reminderMinute
        )
    }

    // MARK: - Data

    private var dataSection: some View {
        Section(l10n.t("Data")) {
            Button {
                Task { await exportPDF() }
            } label: {
                if isExportingPDF {
                    HStack(spacing: AppSpacing.s) {
                        ProgressView()
                        Text(l10n.t("Generating report…"))
                    }
                } else {
                    Label(l10n.t("Export PDF report"), systemImage: "doc.richtext")
                }
            }
            .disabled(isExportingPDF)
            if let pdfError {
                Text(pdfError)
                    .font(AppFont.caption())
                    .foregroundStyle(Color.helperDanger)
            }
        }
    }

    private func exportPDF() async {
        pdfError = nil
        isExportingPDF = true
        defer { isExportingPDF = false }

        let latest = appState.assessments.first
        let sectors = appState.categories.map { category in
            WheelSector(
                id: category.id.uuidString,
                name: category.displayName,
                colorHex: category.colorHex,
                score: latest?.score(for: category.id) ?? 0
            )
        }
        let trend = appState.assessments.reversed().map { assessment in
            PDFReportService.TrendPoint(date: assessment.date, balance: assessment.balanceScore)
        }
        let stepsTotal = appState.actionSteps.count
        let stepsDone = appState.actionSteps.filter(\.isDone).count

        guard let url = await PDFReportService.generate(
            sectors: sectors,
            trend: trend,
            stepsTotal: stepsTotal,
            stepsDone: stepsDone,
            reflection: latest?.note ?? ""
        ) else {
            pdfError = l10n.t("Could not generate the PDF report.")
            return
        }
        pdfURL = url
        showShareSheet = true
    }

    // MARK: - About

    private var aboutSection: some View {
        Section(l10n.t("About")) {
            NavigationLink(value: HomeDestination.about) {
                Label(l10n.t("About whelper"), systemImage: "info.circle")
            }
        }
    }
}
