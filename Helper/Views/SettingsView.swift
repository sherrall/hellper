import SwiftUI
import SwiftData

/// 设置页：复评提醒（开关 + 周期 + 时间）、导出 PDF、类别管理入口、关于页。
struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var appState
    @Query(sort: \Category.sortIndex) private var categories: [Category]
    @Query(sort: \Assessment.date, order: .reverse) private var assessments: [Assessment]
    @Query(sort: \ActionStep.createdAt, order: .reverse) private var steps: [ActionStep]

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

    @State private var pdfURL: URL?
    @State private var showShareSheet = false
    @State private var pdfError: String?
    @State private var isExportingPDF = false

    private var frequency: ReminderService.Frequency {
        ReminderService.Frequency(rawValue: reminderFrequencyRaw) ?? .weekly
    }

    var body: some View {
        NavigationStack {
            Form {
                remindersSection
                dataSection
                aboutSection
            }
            .scrollContentBackground(.hidden)
            .background(Color.helperBg)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .sheet(isPresented: $showShareSheet) {
                if let pdfURL {
                    ShareLinkView(pdfURL: pdfURL)
                }
            }
        }
    }

    // MARK: - Reminders

    private var remindersSection: some View {
        Section("Reassessment reminders") {
            Toggle("Enable reminders", isOn: $remindersEnabled)
                .onChange(of: remindersEnabled) { _, enabled in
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
                Picker("Frequency", selection: $reminderFrequencyRaw) {
                    ForEach(ReminderService.Frequency.allCases) { value in
                        Text(value.label).tag(value.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: reminderFrequencyRaw) { _, _ in
                    reschedule()
                }

                DatePicker(
                    "Time",
                    selection: $reminderTime,
                    displayedComponents: .hourAndMinute
                )
                .onChange(of: reminderTime) { _, newValue in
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
            return "Reminds every Monday at \(AppDateFormatter.time.string(from: reminderTime))."
        case .monthly:
            return "Reminds on the 1st of each month at \(AppDateFormatter.time.string(from: reminderTime))."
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
        Section("Data") {
            NavigationLink {
                CategoryManageView()
            } label: {
                Label("Category management", systemImage: "square.grid.3x3")
            }

            Button {
                Task { await exportPDF() }
            } label: {
                if isExportingPDF {
                    HStack(spacing: AppSpacing.s) {
                        ProgressView()
                        Text("Generating report…")
                    }
                } else {
                    Label("Export PDF report", systemImage: "doc.richtext")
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

    private var aboutSection: some View {
        Section("About") {
            NavigationLink {
                AboutView()
            } label: {
                Label("About Helper", systemImage: "info.circle")
            }
        }
    }

    // MARK: - PDF Export

    private func exportPDF() async {
        pdfError = nil
        isExportingPDF = true
        defer { isExportingPDF = false }

        let activeCategories = categories.filter { !$0.isArchived }
        let latest = assessments.first
        let sectors = activeCategories.map { category in
            WheelSector(
                id: category.id.uuidString,
                name: category.name,
                colorHex: category.colorHex,
                score: latest?.score(for: category.id) ?? 0
            )
        }
        let trend = assessments.reversed().map { assessment in
            PDFReportService.TrendPoint(date: assessment.date, balance: assessment.balanceScore)
        }
        let today = Date()
        let done = steps.filter { step in
            switch step.stepType {
            case .goal: return step.isCompleted
            case .habit: return step.isDone(on: today)
            }
        }.count

        guard let url = await PDFReportService.generate(
            sectors: sectors,
            trend: trend,
            stepsTotal: steps.count,
            stepsDone: done
        ) else {
            pdfError = "Could not generate the PDF report."
            return
        }
        pdfURL = url
        showShareSheet = true
    }
}

/// PDF 分享容器视图。
private struct ShareLinkView: View {
    let pdfURL: URL

    var body: some View {
        VStack(spacing: AppSpacing.l) {
            Image(systemName: "doc.richtext.fill")
                .font(.system(size: 44))
                .foregroundStyle(Color.helperPrimary)
            Text("Your report is ready")
                .font(AppFont.heading())
                .foregroundStyle(Color.helperTextPrimary)
            ShareLink(item: pdfURL) {
                Label("Share PDF", systemImage: "square.and.arrow.up")
                    .font(AppFont.heading())
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, AppSpacing.xl)
                    .frame(height: 48)
                    .background(Color.helperPrimary)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.helperBg)
        .presentationDetents([.medium])
    }
}
