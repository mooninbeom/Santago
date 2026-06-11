import MessageUI
import SwiftUI
import UIKit

struct MyPageView: View {
    @Environment(\.openURL) private var openURL
    let model: HikeLibraryModel
    @State private var viewModel: MyPageViewModel
    @State private var supportMailDraft: SupportMailDraft?

    init(model: HikeLibraryModel) {
        self.model = model
        _viewModel = State(initialValue: MyPageViewModel(appViewModel: model))
    }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 20) {
                        MyHikeCalendarCard(model: model, records: viewModel.records)
                        MyAnalysisSummaryCard(summary: viewModel.analysisSummary)
                        DeletedAlbumsSummaryCard(model: model, viewModel: viewModel)
                        MySupportMailButton(action: composeSupportMail)
                        MyPrivacyCard()
                    }
                    .padding(20)
                    .padding(.bottom, 34)
                    .frame(width: proxy.size.width, alignment: .topLeading)
                }
                .scrollIndicators(.hidden)
                .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            }
            .navigationTitle("내 정보")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(item: $supportMailDraft) { draft in
            SupportMailComposeView(draft: draft)
        }
        .onAppear {
            viewModel.refreshHiddenAlbums()
        }
    }

    private func composeSupportMail() {
        let draft = SupportMailDraft.current()

        if MFMailComposeViewController.canSendMail() {
            supportMailDraft = draft
        } else if let mailtoURL = draft.mailtoURL {
            openURL(mailtoURL)
        }
    }
}

private struct MyHikeCalendarCard: View {
    let model: HikeLibraryModel
    let records: [HikeRecord]
    @State private var visibleMonthStart: Date?
    @State private var isShowingMonthPicker = false
    @State private var selectedDate: Date?
    @AppStorage("SantagoDidShowMonthlyHikeCoachMark") private var didShowMonthlyHikeCoachMark = false
    @State private var isShowingMonthlyHikeCoachMark = false
    private let alwaysShowsMonthlyHikeCoachMarkForTesting = false
    private let calendar = HikeCalendarLayout.calendar

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            calendarHeader

            if isShowingMonthPicker {
                HikeMonthWheelPicker(
                    yearSelection: yearSelection,
                    monthSelection: monthSelection,
                    years: pickerYears,
                    maxSelectableMonth: maxSelectablePickerMonth
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            VStack(spacing: 8) {
                HStack(spacing: 0) {
                    ForEach(weekdaySymbols, id: \.self) { symbol in
                        Text(symbol)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(SantagoTheme.mutedText)
                            .frame(maxWidth: .infinity)
                    }
                }

                VStack(spacing: 6) {
                    ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                        HikeCalendarWeekRow(
                            week: week,
                            spans: spans,
                            calendar: calendar,
                            selectedDate: selectedDate,
                            onSelectDate: selectDate
                        )
                    }
                }
            }
            .transaction { transaction in
                transaction.animation = nil
            }

            if spans.isEmpty {
                Text("이번 달 산행 기록이 없어요")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(SantagoTheme.mutedText)
            } else if let selectedDate, !selectedRecords.isEmpty {
                SelectedHikeDatePanel(
                    model: model,
                    date: selectedDate,
                    records: selectedRecords
                )
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.72)
        .popover(
            isPresented: $isShowingMonthlyHikeCoachMark,
            attachmentAnchor: .point(.bottom),
            arrowEdge: .top
        ) {
            MonthlyHikeCoachMarkView(
                onDismiss: dismissMonthlyHikeCoachMark
            )
            .presentationCompactAdaptation(.popover)
        }
        .task {
            await presentMonthlyHikeCoachMarkIfNeeded()
        }
        .onChange(of: isShowingMonthlyHikeCoachMark) { _, isShowing in
            if !isShowing, !didShowMonthlyHikeCoachMark, !alwaysShowsMonthlyHikeCoachMarkForTesting {
                didShowMonthlyHikeCoachMark = true
            }
        }
    }

    private var calendarHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                calendarTitleAndControls
                Spacer(minLength: 8)
                hikeCountBadge
            }

            VStack(alignment: .leading, spacing: 12) {
                calendarTitleAndControls
                hikeCountBadge
            }
        }
    }

    private var calendarTitleAndControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("월별 산행")
                .font(.headline)
                .foregroundStyle(SantagoTheme.ink)

            HStack(spacing: 8) {
                monthMoveButton(systemImage: "chevron.left", value: -1)

                Button {
                    dismissMonthlyHikeCoachMark()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        isShowingMonthPicker.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(monthTitle)
                            .lineLimit(1)

                        Image(systemName: isShowingMonthPicker ? "chevron.up" : "chevron.down")
                            .font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(SantagoTheme.mist.opacity(0.78))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("월 선택")

                monthMoveButton(systemImage: "chevron.right", value: 1)
            }
        }
    }

    private var hikeCountBadge: some View {
        Text("\(spans.count)개 산행")
            .font(.caption.weight(.bold))
            .foregroundStyle(SantagoTheme.deepGreen)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(SantagoTheme.mist.opacity(0.9))
            .clipShape(Capsule())
    }

    @ViewBuilder
    private func monthMoveButton(systemImage: String, value: Int) -> some View {
        let isDisabled = value > 0 && !canMoveToNextMonth

        Button {
            dismissMonthlyHikeCoachMark()
            moveMonth(by: value)
        } label: {
            Image(systemName: systemImage)
                .font(.caption.weight(.bold))
                .foregroundStyle(isDisabled ? SantagoTheme.mutedText.opacity(0.45) : SantagoTheme.deepGreen)
                .frame(width: 30, height: 30)
                .background(SantagoTheme.softWhite.opacity(0.82))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityLabel(value < 0 ? "이전 달" : "다음 달")
    }

    private var monthDate: Date {
        if let visibleMonthStart {
            return visibleMonthStart
        }

        guard let latestRecord = records.max(by: { $0.endDate < $1.endDate }) else {
            return .now
        }

        return latestRecord.endDate
    }

    private var monthStart: Date {
        clampedMonthStart(for: monthDate)
    }

    private var monthEnd: Date {
        calendar.endOfMonth(containing: monthDate)
    }

    private var currentMonthStart: Date {
        calendar.startOfMonth(containing: .now)
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy년 M월"
        return formatter.string(from: monthStart)
    }

    private var spans: [HikeCalendarSpan] {
        records
            .compactMap { HikeCalendarSpan(record: $0, calendar: calendar, monthStart: monthStart, monthEnd: monthEnd) }
            .sorted { $0.startDay < $1.startDay }
    }

    private var weeks: [[HikeCalendarDay]] {
        let days = monthDays
        return stride(from: 0, to: days.count, by: 7).map {
            Array(days[$0..<min($0 + 7, days.count)])
        }
    }

    private var monthDays: [HikeCalendarDay] {
        let dayRange = calendar.range(of: .day, in: .month, for: monthStart) ?? 1..<1
        let leadingBlankCount = calendar.leadingBlankCount(for: monthStart)
        var days: [HikeCalendarDay] = (0..<leadingBlankCount).map {
            HikeCalendarDay(id: "leading-\($0)", date: nil)
        }

        days += dayRange.compactMap { day -> HikeCalendarDay? in
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) else {
                return nil
            }
            return HikeCalendarDay(id: "day-\(day)", date: date)
        }

        let trailingBlankCount = (7 - days.count % 7) % 7
        days += (0..<trailingBlankCount).map {
            HikeCalendarDay(id: "trailing-\($0)", date: nil)
        }

        return days
    }

    private var weekdaySymbols: [String] {
        HikeCalendarLayout.weekdaySymbols
    }

    private var yearSelection: Binding<Int> {
        Binding(
            get: {
                calendar.component(.year, from: monthStart)
            },
            set: { year in
                setVisibleMonth(year: year, month: calendar.component(.month, from: monthStart))
            }
        )
    }

    private var monthSelection: Binding<Int> {
        Binding(
            get: {
                calendar.component(.month, from: monthStart)
            },
            set: { month in
                setVisibleMonth(year: calendar.component(.year, from: monthStart), month: month)
            }
        )
    }

    private var pickerYears: [Int] {
        let currentYear = calendar.component(.year, from: .now)
        let selectedYear = calendar.component(.year, from: monthStart)
        let recordYears = records.flatMap {
            [
                calendar.component(.year, from: $0.startDate),
                calendar.component(.year, from: $0.endDate)
            ]
        }
        let lowerBound = min(recordYears.min() ?? currentYear, selectedYear, currentYear) - 1
        let upperBound = min(max(recordYears.max() ?? currentYear, selectedYear, currentYear), currentYear)
        return Array(lowerBound...upperBound)
    }

    private var maxSelectablePickerMonth: Int {
        let currentYear = calendar.component(.year, from: currentMonthStart)
        let selectedYear = calendar.component(.year, from: monthStart)

        guard selectedYear >= currentYear else {
            return 12
        }

        return calendar.component(.month, from: currentMonthStart)
    }

    private var canMoveToNextMonth: Bool {
        monthStart < currentMonthStart
    }

    private func moveMonth(by value: Int) {
        guard let nextMonth = calendar.date(byAdding: .month, value: value, to: monthStart) else {
            return
        }

        let nextMonthStart = clampedMonthStart(for: nextMonth)
        guard nextMonthStart != monthStart else {
            return
        }

        withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
            visibleMonthStart = nextMonthStart
            selectedDate = nil
        }
    }

    private func setVisibleMonth(year: Int, month: Int) {
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: 1)) else {
            return
        }

        withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
            visibleMonthStart = clampedMonthStart(for: date)
            selectedDate = nil
        }
    }

    private func clampedMonthStart(for date: Date) -> Date {
        min(calendar.startOfMonth(containing: date), currentMonthStart)
    }

    private var selectedRecords: [HikeRecord] {
        guard let selectedDate else {
            return []
        }

        return records
            .filter { record in
                let selectedDay = calendar.startOfDay(for: selectedDate)
                let startDay = calendar.startOfDay(for: min(record.startDate, record.endDate))
                let endDay = calendar.startOfDay(for: max(record.startDate, record.endDate))
                return selectedDay >= startDay && selectedDay <= endDay
            }
            .sorted { $0.startDate > $1.startDate }
    }

    private func selectDate(_ date: Date) {
        guard spans.contains(where: { $0.contains(date, calendar: calendar) }) else {
            return
        }

        dismissMonthlyHikeCoachMark()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
            selectedDate = calendar.startOfDay(for: date)
            isShowingMonthPicker = false
        }
    }

    private func dismissMonthlyHikeCoachMark() {
        if !alwaysShowsMonthlyHikeCoachMarkForTesting {
            didShowMonthlyHikeCoachMark = true
        }
        isShowingMonthlyHikeCoachMark = false
    }

    private func presentMonthlyHikeCoachMarkIfNeeded() async {
        guard alwaysShowsMonthlyHikeCoachMarkForTesting || !didShowMonthlyHikeCoachMark else {
            return
        }

        try? await Task.sleep(nanoseconds: 850_000_000)

        guard !Task.isCancelled,
              alwaysShowsMonthlyHikeCoachMarkForTesting || !didShowMonthlyHikeCoachMark else {
            return
        }

        isShowingMonthlyHikeCoachMark = true
    }
}

private struct MonthlyHikeCoachMarkView: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(SantagoTheme.mist.opacity(0.95))

                    Image(systemName: "calendar")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                }
                .frame(width: 46, height: 46)

                VStack(alignment: .leading, spacing: 4) {
                    Text("월별 산행")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(SantagoTheme.ink)

                    Text("산행한 날을 한눈에")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SantagoTheme.sage)
                }
            }

            Text("표시된 날짜를 누르면 그날의 산행을 볼 수 있어요.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Button("알겠어요") {
                onDismiss()
            }
            .buttonStyle(SantagoCoachMarkButtonStyle())
        }
        .padding(18)
        .frame(width: 290, alignment: .leading)
        .background(SantagoTheme.softWhite.opacity(0.98))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.78), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct HikeMonthWheelPicker: View {
    @Binding var yearSelection: Int
    @Binding var monthSelection: Int
    let years: [Int]
    let maxSelectableMonth: Int

    var body: some View {
        HStack(spacing: 8) {
            Picker("연도", selection: $yearSelection) {
                ForEach(years, id: \.self) { year in
                    Text(verbatim: "\(year)년")
                        .tag(year)
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .clipped()

            Picker("월", selection: $monthSelection) {
                ForEach(1...maxSelectableMonth, id: \.self) { month in
                    Text("\(month)월")
                        .tag(month)
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .clipped()
        }
        .frame(height: 112)
        .padding(.horizontal, 6)
        .background(SantagoTheme.softWhite.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct HikeCalendarWeekRow: View {
    let week: [HikeCalendarDay]
    let spans: [HikeCalendarSpan]
    let calendar: Calendar
    let selectedDate: Date?
    let onSelectDate: (Date) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { proxy in
                let cellWidth = proxy.size.width / 7

                ForEach(segments) { segment in
                    HikeCalendarWeekCapsule(segment: segment, cellWidth: cellWidth)
                }
            }
            .allowsHitTesting(false)

            HStack(spacing: 0) {
                ForEach(week) { day in
                    HikeCalendarDayCell(
                        day: day,
                        spans: spans,
                        calendar: calendar,
                        selectedDate: selectedDate,
                        onSelectDate: onSelectDate
                    )
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(height: 34)
    }

    private var segments: [HikeCalendarWeekSegment] {
        spans
            .filter(\.isMultiDay)
            .compactMap { span in
                let markedColumns = week.enumerated().compactMap { column, day -> Int? in
                    guard let date = day.date, span.contains(date, calendar: calendar) else {
                        return nil
                    }

                    return column
                }

                guard let startColumn = markedColumns.first,
                      let endColumn = markedColumns.last,
                      let startDate = week[startColumn].date,
                      let endDate = week[endColumn].date else {
                    return nil
                }

                return HikeCalendarWeekSegment(
                    id: "\(span.id)-\(startColumn)-\(endColumn)",
                    startColumn: startColumn,
                    endColumn: endColumn,
                    startsHere: calendar.isDate(startDate, inSameDayAs: span.startDay),
                    endsHere: calendar.isDate(endDate, inSameDayAs: span.endDay)
                )
            }
    }
}

private struct HikeCalendarWeekCapsule: View {
    let segment: HikeCalendarWeekSegment
    let cellWidth: CGFloat

    var body: some View {
        let startX = segment.startsHere
            ? (CGFloat(segment.startColumn) + 0.5) * cellWidth
            : CGFloat(segment.startColumn) * cellWidth
        let endX = segment.endsHere
            ? (CGFloat(segment.endColumn) + 0.5) * cellWidth
            : CGFloat(segment.endColumn + 1) * cellWidth

        Capsule()
            .fill(SantagoTheme.deepGreen.opacity(0.82))
            .frame(width: max(6, endX - startX), height: 6)
            .offset(x: startX, y: 24)
    }
}

private struct HikeCalendarWeekSegment: Identifiable {
    let id: String
    let startColumn: Int
    let endColumn: Int
    let startsHere: Bool
    let endsHere: Bool
}

private struct HikeCalendarDayCell: View {
    let day: HikeCalendarDay
    let spans: [HikeCalendarSpan]
    let calendar: Calendar
    let selectedDate: Date?
    let onSelectDate: (Date) -> Void

    var body: some View {
        VStack(spacing: 5) {
            if let date = day.date {
                Text("\(calendar.component(.day, from: date))")
                    .font(.caption.weight(isMarked ? .bold : .semibold))
                    .foregroundStyle(dayTextColor)
                    .frame(height: 18)
            } else {
                Text("")
                    .frame(height: 18)
            }

            ZStack {
                if hasSingleDayRecord {
                    Circle()
                        .fill(isToday ? .red : SantagoTheme.deepGreen)
                        .frame(width: 6, height: 6)
                }
            }
            .frame(height: 8)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 34)
        .background(selectionBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            guard let date = day.date, isMarked else {
                return
            }

            onSelectDate(date)
        }
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isMarked ? .isButton : [])
    }

    private var isMarked: Bool {
        guard let date = day.date else {
            return false
        }

        return spans.contains { $0.contains(date, calendar: calendar) }
    }

    private var isToday: Bool {
        guard let date = day.date else {
            return false
        }

        return calendar.isDateInToday(date)
    }

    private var dayTextColor: Color {
        if isToday {
            return .red
        }

        return isMarked ? SantagoTheme.deepGreen : SantagoTheme.mutedText
    }

    private var hasSingleDayRecord: Bool {
        guard let date = day.date else {
            return false
        }

        return spans.contains { !$0.isMultiDay && $0.contains(date, calendar: calendar) }
    }

    private var isSelected: Bool {
        guard let date = day.date, let selectedDate else {
            return false
        }

        return calendar.isDate(date, inSameDayAs: selectedDate)
    }

    @ViewBuilder
    private var selectionBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(SantagoTheme.mist.opacity(0.9))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(SantagoTheme.deepGreen.opacity(0.34), lineWidth: 1)
                }
        }
    }

    private var accessibilityText: String {
        guard let date = day.date else {
            return "빈 날짜"
        }

        let dayNumber = calendar.component(.day, from: date)
        if isToday {
            if isSelected {
                return "오늘, \(dayNumber)일 선택됨"
            }

            return isMarked ? "오늘, \(dayNumber)일 산행 기록 있음" : "오늘, \(dayNumber)일"
        }

        if isSelected {
            return "\(dayNumber)일 선택됨"
        }

        return isMarked ? "\(dayNumber)일 산행 기록 있음" : "\(dayNumber)일"
    }
}

private struct SelectedHikeDatePanel: View {
    let model: HikeLibraryModel
    let date: Date
    let records: [HikeRecord]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(dateTitle)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)

                Spacer()

                Text("\(records.count)개")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(SantagoTheme.mist.opacity(0.86))
                    .clipShape(Capsule())
            }

            VStack(spacing: 8) {
                ForEach(records) { record in
                    NavigationLink {
                        HikeRecordDetailView(model: model, record: record)
                    } label: {
                        SelectedHikeDateRow(record: record)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(SantagoTheme.softWhite.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var dateTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일 산행"
        return formatter.string(from: date)
    }
}

private struct SelectedHikeDateRow: View {
    let record: HikeRecord

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "mountain.2.fill")
                .font(.headline.weight(.bold))
                .foregroundStyle(SantagoTheme.deepGreen)
                .frame(width: 38, height: 38)
                .background(SantagoTheme.mist.opacity(0.88))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(record.mountain.albumDisplayName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(SantagoTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Text("\(record.dateRangeText) · 사진 \(record.photoCount)장")
                    .font(.caption)
                    .foregroundStyle(SantagoTheme.mutedText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .padding(12)
        .background(.white.opacity(0.62))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityLabel("\(record.mountain.albumDisplayName), \(record.dateRangeText), 사진 \(record.photoCount)장 앨범 보기")
    }
}

private struct HikeCalendarSpan: Identifiable {
    let id: UUID
    let startDay: Date
    let endDay: Date

    init?(record: HikeRecord, calendar: Calendar, monthStart: Date, monthEnd: Date) {
        let rawStart = calendar.startOfDay(for: min(record.startDate, record.endDate))
        let rawEnd = calendar.startOfDay(for: max(record.startDate, record.endDate))

        guard rawEnd >= monthStart, rawStart <= monthEnd else {
            return nil
        }

        id = record.id
        startDay = max(rawStart, monthStart)
        endDay = min(rawEnd, monthEnd)
    }

    var isMultiDay: Bool {
        startDay < endDay
    }

    func contains(_ date: Date, calendar: Calendar) -> Bool {
        let day = calendar.startOfDay(for: date)
        return day >= startDay && day <= endDay
    }
}

private struct HikeCalendarDay: Identifiable {
    let id: String
    let date: Date?
}

private enum HikeCalendarLayout {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ko_KR")
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = 1
        return calendar
    }

    static let weekdaySymbols = ["일", "월", "화", "수", "목", "금", "토"]
}

private extension Calendar {
    func startOfMonth(containing date: Date) -> Date {
        dateInterval(of: .month, for: date)?.start ?? startOfDay(for: date)
    }

    func endOfMonth(containing date: Date) -> Date {
        let start = startOfMonth(containing: date)
        guard let nextMonth = self.date(byAdding: .month, value: 1, to: start),
              let lastDay = self.date(byAdding: .day, value: -1, to: nextMonth) else {
            return start
        }

        return lastDay
    }

    func leadingBlankCount(for monthStart: Date) -> Int {
        let weekday = component(.weekday, from: monthStart)
        return (weekday - firstWeekday + 7) % 7
    }
}

private struct MyAnalysisSummaryCard: View {
    let summary: AnalysisSummary?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("최근 정리 기록")
                .font(.headline)
                .foregroundStyle(SantagoTheme.ink)

            if let summary {
                VStack(spacing: 10) {
                    MySummaryRow(title: "업데이트", value: summary.lastUpdatedText)
                    MySummaryRow(title: "전체 사진", value: "\(summary.totalPhotoCount.formatted())장")
                    MySummaryRow(title: "산 근처 사진", value: "\(summary.matchedPhotoCount.formatted())장")
                    MySummaryRow(title: "위치 없는 사진", value: "\(summary.photosWithoutLocationCount.formatted())장")
                }
            } else {
                Text("아직 앨범 업데이트 기록이 없어요.")
                    .font(.subheadline)
                    .foregroundStyle(SantagoTheme.mutedText)
            }
        }
        .padding(20)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.72)
    }
}

private struct MySummaryRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(SantagoTheme.ink)
        }
    }
}

private struct DeletedAlbumsSummaryCard: View {
    let model: HikeLibraryModel
    let viewModel: MyPageViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                Label("보관한 앨범", systemImage: "archivebox.fill")
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)

                Spacer()

                Text("\(viewModel.hiddenAlbums.count)개")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(SantagoTheme.mist.opacity(0.9))
                    .clipShape(Capsule())
            }

            Text("앨범에서 제외한 산행을 모아둬요. 사진 원본은 그대로 유지돼요.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            if let statusMessage = viewModel.hiddenAlbumStatusMessage {
                Text(statusMessage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if viewModel.hiddenAlbums.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(SantagoTheme.sage)
                        .frame(width: 38, height: 38)
                        .background(SantagoTheme.mist.opacity(0.82))
                        .clipShape(Circle())

                    Text("보관한 앨범이 없어요.")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(SantagoTheme.mutedText)
                }
                .padding(.top, 2)
            } else {
                NavigationLink {
                    DeletedAlbumsManagementView(model: model, viewModel: viewModel)
                } label: {
                    Text("보관한 앨범 보기")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SantagoSecondaryButtonStyle())
                .disabled(viewModel.isRestoringHiddenAlbum)
            }
        }
        .padding(20)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.68)
    }
}

private struct DeletedAlbumsManagementView: View {
    let model: HikeLibraryModel
    let viewModel: MyPageViewModel
    @State private var selectedPhoto: ArchivedAlbumPhotoSelection?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("보관한 앨범")
                            .font(.headline)
                            .foregroundStyle(SantagoTheme.ink)

                        Text("직접 제외한 산행을 다시 복원할 수 있어요.")
                            .font(.subheadline)
                            .foregroundStyle(SantagoTheme.mutedText)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()

                    Text("\(viewModel.hiddenAlbums.count)개")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(SantagoTheme.mist.opacity(0.9))
                        .clipShape(Capsule())
                }

                if let statusMessage = viewModel.hiddenAlbumStatusMessage {
                    Text(statusMessage)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if viewModel.hiddenAlbums.isEmpty {
                    DeletedAlbumsEmptyState()
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.hiddenAlbums) { record in
                            DeletedAlbumRow(
                                model: model,
                                record: record,
                                isRestoring: viewModel.isRestoringHiddenAlbum,
                                onSelectPhoto: { identifier in
                                    selectedPhoto = ArchivedAlbumPhotoSelection(
                                        record: record,
                                        localIdentifier: identifier
                                    )
                                },
                                onRestore: {
                                    Task {
                                        await viewModel.restoreHiddenAlbum(record)
                                    }
                                }
                            )
                        }
                    }
                }

            }
            .padding(20)
            .padding(.bottom, 34)
        }
        .scrollIndicators(.hidden)
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("보관한 앨범")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            viewModel.refreshHiddenAlbums()
        }
        .fullScreenCover(item: $selectedPhoto) { photo in
            AlbumPhotoViewer(
                model: model,
                localIdentifier: photo.localIdentifier,
                photoLocalIdentifiers: photo.record.photoLocalIdentifiers,
                albumTitle: photo.record.mountainName
            ) {
                selectedPhoto = nil
            }
        }
    }
}

private struct DeletedAlbumsEmptyState: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3.weight(.bold))
                .foregroundStyle(SantagoTheme.sage)
                .frame(width: 38, height: 38)
                .background(SantagoTheme.mist.opacity(0.82))
                .clipShape(Circle())

            Text("보관한 앨범이 없어요.")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(SantagoTheme.mutedText)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct DeletedAlbumRow: View {
    let model: HikeLibraryModel
    let record: TrashedHikeRecord
    let isRestoring: Bool
    let onSelectPhoto: (String) -> Void
    let onRestore: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            NavigationLink {
                ArchivedAlbumDetailView(
                    model: model,
                    record: record,
                    isRestoring: isRestoring,
                    onSelectPhoto: onSelectPhoto,
                    onRestore: onRestore
                )
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "mountain.2.fill")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(SantagoTheme.deepGreen)
                        .frame(width: 42, height: 42)
                        .background(SantagoTheme.mist.opacity(0.86))
                        .clipShape(Circle())

                    VStack(alignment: .leading, spacing: 5) {
                        Text(record.mountainName)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(SantagoTheme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)

                        Text("\(record.dateRangeText) · 사진 \(record.photoCount)장")
                            .font(.caption)
                            .foregroundStyle(SantagoTheme.mutedText)
                            .lineLimit(1)

                        Text("보관한 날짜 \(record.deletedAtText)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(SantagoTheme.mutedText.opacity(0.82))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(SantagoTheme.mutedText)
                }
                .contentShape(Rectangle())
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            Button(action: onRestore) {
                if isRestoring {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text("복원")
                        .font(.caption.weight(.bold))
                }
            }
            .frame(width: 58, height: 34)
            .foregroundStyle(SantagoTheme.deepGreen)
            .background(SantagoTheme.mist.opacity(0.86))
            .clipShape(Capsule())
            .disabled(isRestoring)
            .accessibilityLabel("\(record.mountainName) 앨범 복원")
        }
        .padding(14)
        .background(.white.opacity(0.58))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct ArchivedAlbumDetailView: View {
    let model: HikeLibraryModel
    let record: TrashedHikeRecord
    let isRestoring: Bool
    let onSelectPhoto: (String) -> Void
    let onRestore: () -> Void
    @Environment(\.dismiss) private var dismiss

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ArchivedAlbumSummaryCard(record: record)

                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(
                        title: "보관한 사진",
                        subtitle: "\(record.photoCount)장의 사진을 촬영 순서로 모았어요"
                    )

                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(record.photoLocalIdentifiers, id: \.self) { identifier in
                            Button {
                                onSelectPhoto(identifier)
                            } label: {
                                PhotoThumbnailView(
                                    model: model,
                                    localIdentifier: identifier,
                                    targetSize: CGSize(width: 320, height: 320)
                                )
                                .aspectRatio(1, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(.white.opacity(0.65), lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("보관한 앨범 사진 보기")
                        }
                    }
                }

                Button(action: restoreAlbum) {
                    if isRestoring {
                        ProgressView()
                            .controlSize(.small)
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("앨범으로 복원")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(SantagoSecondaryButtonStyle())
                .disabled(isRestoring)
            }
            .padding(20)
            .padding(.bottom, 34)
        }
        .scrollIndicators(.hidden)
        .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
        .navigationTitle(record.mountainName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func restoreAlbum() {
        onRestore()
        dismiss()
    }
}

private struct ArchivedAlbumSummaryCard: View {
    let record: TrashedHikeRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "archivebox.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 42, height: 42)
                    .background(SantagoTheme.mist.opacity(0.86))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 6) {
                    Text(record.mountainName)
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(SantagoTheme.ink)

                    Text("\(record.dateRangeText) · 사진 \(record.photoCount)장")
                        .font(.subheadline)
                        .foregroundStyle(SantagoTheme.mutedText)

                    Text("보관한 날짜 \(record.deletedAtText)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(SantagoTheme.mutedText.opacity(0.86))
                }
            }

            Text("사진 원본은 그대로 유지돼요. 필요한 앨범이면 다시 복원할 수 있어요.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.68)
    }
}

private struct ArchivedAlbumPhotoSelection: Identifiable {
    let record: TrashedHikeRecord
    let localIdentifier: String

    var id: String {
        "\(record.id.uuidString)-\(localIdentifier)"
    }
}

private extension TrashedHikeRecord {
    var dateRangeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy.MM.dd"

        if Calendar.current.isDate(startDate, inSameDayAs: endDate) {
            return formatter.string(from: startDate)
        }

        let shortFormatter = DateFormatter()
        shortFormatter.locale = Locale(identifier: "ko_KR")
        shortFormatter.dateFormat = "MM.dd"

        return "\(formatter.string(from: startDate)) - \(shortFormatter.string(from: endDate))"
    }

    var deletedAtText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일 HH:mm"
        return formatter.string(from: deletedAt)
    }
}

private struct MySupportMailButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: "envelope.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(SantagoTheme.deepGreen)
                    .frame(width: 38, height: 38)
                    .background(SantagoTheme.mist.opacity(0.88))
                    .clipShape(Circle())

                Text("문의 메일")
                    .font(.headline)
                    .foregroundStyle(SantagoTheme.ink)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(SantagoTheme.mutedText)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .santagoCard(cornerRadius: 28, shadowOpacity: 0.65)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("문의 메일 작성")
    }
}

private struct SupportMailDraft: Identifiable {
    private static let supportEmailAddress = "dlsqja567@naver.com"

    let id = UUID()
    let recipients: [String]
    let subject: String
    let body: String

    var mailtoURL: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = recipients.joined(separator: ",")
        components.queryItems = [
            URLQueryItem(name: "subject", value: subject),
            URLQueryItem(name: "body", value: body)
        ]
        return components.url
    }

    static func current() -> SupportMailDraft {
        SupportMailDraft(
            recipients: [supportEmailAddress],
            subject: "산타고 문의",
            body: """
            문의 내용을 입력해 주세요.

            ---
            기기: \(deviceDescription)
            OS버전: \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)
            빌드넘버: \(bundleValue(for: "CFBundleVersion"))
            """
        )
    }

    private static var deviceDescription: String {
        let modelIdentifier = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? hardwareModelIdentifier

        if let modelName = AppleDeviceModel(rawValue: modelIdentifier)?.displayName {
            return modelName
        }

        if let simulatorName = ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"], !simulatorName.isEmpty {
            return simulatorName
        }

        let deviceModel = UIDevice.current.localizedModel
        guard !modelIdentifier.isEmpty else {
            return deviceModel
        }

        return "\(deviceModel) (\(modelIdentifier))"
    }

    private static var hardwareModelIdentifier: String {
        var systemInfo = utsname()
        uname(&systemInfo)

        return Mirror(reflecting: systemInfo.machine).children.reduce(into: "") { identifier, child in
            guard let value = child.value as? Int8, value != 0 else {
                return
            }

            identifier.append(String(UnicodeScalar(UInt8(value))))
        }
    }

    private static func bundleValue(for key: String) -> String {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else {
            return "알 수 없음"
        }

        return value
    }
}

private enum AppleDeviceModel: String {
    case iPhoneXS = "iPhone11,2"
    case iPhoneXSMaxChina = "iPhone11,4"
    case iPhoneXSMax = "iPhone11,6"
    case iPhoneXR = "iPhone11,8"
    case iPhone11 = "iPhone12,1"
    case iPhone11Pro = "iPhone12,3"
    case iPhone11ProMax = "iPhone12,5"
    case iPhoneSE2 = "iPhone12,8"
    case iPhone12Mini = "iPhone13,1"
    case iPhone12 = "iPhone13,2"
    case iPhone12Pro = "iPhone13,3"
    case iPhone12ProMax = "iPhone13,4"
    case iPhone13Pro = "iPhone14,2"
    case iPhone13ProMax = "iPhone14,3"
    case iPhone13Mini = "iPhone14,4"
    case iPhone13 = "iPhone14,5"
    case iPhoneSE3 = "iPhone14,6"
    case iPhone14 = "iPhone14,7"
    case iPhone14Plus = "iPhone14,8"
    case iPhone14Pro = "iPhone15,2"
    case iPhone14ProMax = "iPhone15,3"
    case iPhone15 = "iPhone15,4"
    case iPhone15Plus = "iPhone15,5"
    case iPhone15Pro = "iPhone16,1"
    case iPhone15ProMax = "iPhone16,2"
    case iPhone16Pro = "iPhone17,1"
    case iPhone16ProMax = "iPhone17,2"
    case iPhone16 = "iPhone17,3"
    case iPhone16Plus = "iPhone17,4"
    case iPhone16e = "iPhone17,5"
    case iPhone17Pro = "iPhone18,1"
    case iPhone17 = "iPhone18,3"

    var displayName: String {
        switch self {
        case .iPhoneXS:
            return "iPhone XS"
        case .iPhoneXSMaxChina, .iPhoneXSMax:
            return "iPhone XS Max"
        case .iPhoneXR:
            return "iPhone XR"
        case .iPhone11:
            return "iPhone 11"
        case .iPhone11Pro:
            return "iPhone 11 Pro"
        case .iPhone11ProMax:
            return "iPhone 11 Pro Max"
        case .iPhoneSE2:
            return "iPhone SE (2nd generation)"
        case .iPhone12Mini:
            return "iPhone 12 mini"
        case .iPhone12:
            return "iPhone 12"
        case .iPhone12Pro:
            return "iPhone 12 Pro"
        case .iPhone12ProMax:
            return "iPhone 12 Pro Max"
        case .iPhone13Pro:
            return "iPhone 13 Pro"
        case .iPhone13ProMax:
            return "iPhone 13 Pro Max"
        case .iPhone13Mini:
            return "iPhone 13 mini"
        case .iPhone13:
            return "iPhone 13"
        case .iPhoneSE3:
            return "iPhone SE (3rd generation)"
        case .iPhone14:
            return "iPhone 14"
        case .iPhone14Plus:
            return "iPhone 14 Plus"
        case .iPhone14Pro:
            return "iPhone 14 Pro"
        case .iPhone14ProMax:
            return "iPhone 14 Pro Max"
        case .iPhone15:
            return "iPhone 15"
        case .iPhone15Plus:
            return "iPhone 15 Plus"
        case .iPhone15Pro:
            return "iPhone 15 Pro"
        case .iPhone15ProMax:
            return "iPhone 15 Pro Max"
        case .iPhone16Pro:
            return "iPhone 16 Pro"
        case .iPhone16ProMax:
            return "iPhone 16 Pro Max"
        case .iPhone16:
            return "iPhone 16"
        case .iPhone16Plus:
            return "iPhone 16 Plus"
        case .iPhone16e:
            return "iPhone 16e"
        case .iPhone17Pro:
            return "iPhone 17 Pro"
        case .iPhone17:
            return "iPhone 17"
        }
    }
}

private struct SupportMailComposeView: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let draft: SupportMailDraft

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients(draft.recipients)
        controller.setSubject(draft.subject)
        controller.setMessageBody(draft.body, isHTML: false)
        return controller
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(dismiss: dismiss)
    }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        private let dismiss: DismissAction

        init(dismiss: DismissAction) {
            self.dismiss = dismiss
        }

        func mailComposeController(
            _ controller: MFMailComposeViewController,
            didFinishWith result: MFMailComposeResult,
            error: Error?
        ) {
            dismiss()
        }
    }
}

private struct MyPrivacyCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("개인정보 보호", systemImage: "lock.shield.fill")
                .font(.headline)
                .foregroundStyle(SantagoTheme.deepGreen)

            Text("사진 원본은 서버로 보내지 않고, 촬영 날짜와 위치 메타데이터만 기기 안에서 읽어 산행 앨범을 정리합니다.")
                .font(.subheadline)
                .foregroundStyle(SantagoTheme.mutedText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .santagoCard(cornerRadius: 28, shadowOpacity: 0.65)
    }
}

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    let model: HikeLibraryModel
    @State private var viewModel: SettingsViewModel

    init(model: HikeLibraryModel) {
        self.model = model
        _viewModel = State(initialValue: SettingsViewModel(appViewModel: model))
    }

    var body: some View {
        NavigationStack {
            List {
                Section("앨범") {
                    Button {
                        dismiss()
                        viewModel.updateAlbum()
                    } label: {
                        Label("앨범 업데이트", systemImage: "arrow.clockwise")
                    }

                    if let summary = viewModel.analysisSummary {
                        LabeledContent("최근 업데이트", value: summary.lastUpdatedText)
                        LabeledContent("전체 사진", value: "\(summary.totalPhotoCount.formatted())장")
                        LabeledContent("산 근처 사진", value: "\(summary.matchedPhotoCount.formatted())장")
                        LabeledContent("위치 없는 사진", value: "\(summary.photosWithoutLocationCount.formatted())장")
                        LabeledContent("저장된 산행", value: "\(summary.generatedRecordCount)개")
                    } else {
                        Text("아직 업데이트 기록이 없어요.")
                            .foregroundStyle(.secondary)
                    }
                }

                Section("자동 정리 기준") {
                    Text("100대 명산 좌표 반경 안에서 촬영된 사진만 자동 앨범에 담아요.")
                    Text("같은 산에서 48시간 이내에 찍힌 사진은 하나의 산행으로 묶어요.")
                }

                Section("개인정보") {
                    Text("산타고는 사진 원본을 서버로 보내지 않고, 기기 안에서 촬영 날짜와 위치 메타데이터만 분석합니다.")
                    Text("현재 위치 권한은 요청하지 않으며, 사진에 이미 저장된 위치만 거리 계산에 사용합니다.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(SantagoTheme.backgroundGradient.ignoresSafeArea())
            .navigationTitle("설정")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

struct SettingsToolbarItem: ToolbarContent {
    let model: HikeLibraryModel
    @State private var showingSettings = false

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showingSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.headline)
            }
            .accessibilityLabel("설정")
            .sheet(isPresented: $showingSettings) {
                SettingsView(model: model)
            }
        }
    }
}

private struct AlbumUpdateToolbarItem: ToolbarContent {
    let model: HikeLibraryModel

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                Task { await model.updateAlbum() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.headline)
            }
            .disabled(model.isUpdatingAlbum)
            .accessibilityLabel("앨범 업데이트")
        }
    }
}

#Preview("My Page") {
    MyPageView(model: SantagoPreviewFixtures.model())
}

#Preview("My Page Updating") {
    MyPageView(model: SantagoPreviewFixtures.updatingModel())
}

#Preview("Settings") {
    SettingsView(model: SantagoPreviewFixtures.model())
}

#Preview("My Page Components") {
    SantagoPreviewFixtures.scrollCanvas {
        MyHikeCalendarCard(model: SantagoPreviewFixtures.model(), records: SantagoPreviewFixtures.records)
        MyAnalysisSummaryCard(summary: SantagoPreviewFixtures.summary)
        MyAnalysisSummaryCard(summary: nil)
        MySummaryRow(title: "산 근처 사진", value: "32장")
        MySupportMailButton {}
        MyPrivacyCard()
    }
}
