import SwiftUI
import AppKit

struct WidgetsTabView: View {
    @ObservedObject var module: WidgetsModule
    @State private var date = Date()

    var body: some View {
        HStack(spacing: 10) {
            card(at: \.left)
            card(at: \.right)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .environment(\.colorScheme, .dark)
        .onAppear(perform: updateDate)
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in updateDate() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in updateDate() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in updateDate() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)) { _ in updateDate() }
    }

    private func updateDate() {
        date = Date()
        let choices = [module.choices.left, module.choices.right]
        if choices.contains(.weather) || choices.contains(.prayer) {
            DailyInfoService.shared.refreshIfNeeded()
        }
    }

    private func card(at side: KeyPath<WidgetChoices, WidgetKind>) -> some View {
        let kind = module.choices[keyPath: side]
        let tint = tint(for: kind)
        return VStack(alignment: .leading, spacing: 12) {
            Label(kind.title, systemImage: kind.icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(tint)
                .lineLimit(1)
            cardContent(kind)
                .id(kind)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(LinearGradient(colors: [tint.opacity(0.14), Color(white: 0.08)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 17, style: .continuous).strokeBorder(.white.opacity(0.13))
        )
        .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        .contextMenu {
            ForEach(WidgetKind.allCases) { item in
                Button {
                    module.choose(item, at: side)
                } label: {
                    Label(item.title, systemImage: item == kind ? "checkmark" : item.icon)
                }
                .disabled(item == kind)
            }
        }
    }

    private func tint(for kind: WidgetKind) -> Color {
        switch kind {
        case .weather: return .yellow
        case .week: return .mint
        case .prayer: return .orange
        case .water: return .cyan
        case .worldClock: return .teal
        case .moon: return Color(red: 0.78, green: 0.69, blue: 1)
        }
    }

    @ViewBuilder private func cardContent(_ kind: WidgetKind) -> some View {
        switch kind {
        case .weather: WeatherWidget(date: date)
        case .week: WeekWidget(date: date)
        case .prayer: PrayerWidget(date: date)
        case .water: WaterWidget(date: date)
        case .worldClock: WorldClockWidget()
        case .moon:
            let phase = WidgetValues.moonPhase(at: date)
            Text(phase.name).font(.system(size: 24, weight: .semibold)).lineLimit(2)
            Text("Terang \(phase.illumination.formatted(.percent.precision(.fractionLength(0))))")
                .font(.caption).foregroundColor(.secondary)
        }
    }
}

private let widgetLocale = Locale(identifier: "id_ID")

private struct WidgetHint: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.system(size: 12)).foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct WeatherWidget: View {
    @ObservedObject private var daily = DailyInfoService.shared
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(widgetLocale)))
                .font(.system(size: 16, weight: .semibold)).lineLimit(2)
            if !daily.showWeather {
                WidgetHint("Nyalakan Mini Cuaca di Pengaturan → Info harian.")
            } else if let weather = daily.weather {
                HStack(spacing: 9) {
                    Image(systemName: weather.iconName).foregroundColor(.yellow).accessibilityHidden(true)
                    Text(weather.tempString(useFahrenheit: daily.useFahrenheit)).monospacedDigit()
                }
                .font(.system(size: 27, weight: .semibold, design: .rounded))
                HStack(spacing: 7) {
                    Text(daily.city).lineLimit(1)
                    if let high = weather.highC {
                        Label(WeatherSnapshot.degrees(high, useFahrenheit: daily.useFahrenheit), systemImage: "arrow.up")
                            .accessibilityLabel("Tertinggi \(WeatherSnapshot.degrees(high, useFahrenheit: daily.useFahrenheit))")
                    }
                    if let low = weather.lowC {
                        Label(WeatherSnapshot.degrees(low, useFahrenheit: daily.useFahrenheit), systemImage: "arrow.down")
                            .accessibilityLabel("Terendah \(WeatherSnapshot.degrees(low, useFahrenheit: daily.useFahrenheit))")
                    }
                }
                .font(.caption)
                .foregroundColor(.secondary)
            } else {
                WidgetHint("Cuaca belum tersedia. Cek kota di Pengaturan → Info harian.")
            }
        }
    }
}

private struct WeekWidget: View {
    private let calendarService = CalendarMeetingService.shared
    @State private var events: [AgendaEvent] = []
    @State private var hasAccess = false
    let date: Date

    private var week: DateInterval? { WidgetValues.week(containing: date) }

    var body: some View {
        Group {
            if hasAccess, let week = week {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 2) {
                        ForEach(0..<7) { index in
                            if let day = Calendar.current.date(byAdding: .day, value: index, to: week.start) {
                                dayCell(day)
                            }
                        }
                    }
                    let now = Date()
                    TimelineView(.explicit([now] + events.map(\.start).filter { $0 > now }.sorted())) { context in
                        if let next = WidgetValues.nextEvent(events, after: context.date, in: week) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(next.title).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                                let day = next.start.formatted(.dateTime.weekday(.abbreviated).locale(widgetLocale))
                                Text(next.allDay ? "\(day) · Sepanjang hari" : "\(day) · \(AgendaDay.time(next.start))")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("Agenda berikutnya: \(next.title), \(next.start.formatted(.dateTime.weekday(.wide).locale(widgetLocale)))\(next.allDay ? ", sepanjang hari" : ", pukul \(AgendaDay.time(next.start))")")
                        } else {
                            WidgetHint("Tidak ada agenda berikutnya minggu ini.")
                        }
                    }
                }
            } else {
                WidgetHint("Izinkan Kalender untuk KeyNotch di Pengaturan Sistem → Privasi & Keamanan.")
            }
        }
        .onAppear(perform: refresh)
        .onChange(of: week) { _ in refresh() }
        .onReceive(calendarService.agendaChanges) { _ in refresh() }
    }

    private func refresh() {
        hasAccess = calendarService.hasCalendarAccess
        events = week.map { calendarService.eventsForWidgets(in: $0) } ?? []
    }

    private func dayCell(_ day: Date) -> some View {
        let isToday = Calendar.current.isDate(day, inSameDayAs: date)
        let calendars = WidgetValues.calendarDots(events, on: day)
        return VStack(spacing: 4) {
            Text(day.formatted(.dateTime.weekday(.abbreviated).locale(widgetLocale)))
                .font(.system(size: 9)).foregroundColor(.secondary)
            Text(day.formatted(.dateTime.day().locale(widgetLocale)))
                .font(.system(size: 13, weight: isToday ? .bold : .medium)).monospacedDigit()
            HStack(spacing: 2) {
                ForEach(calendars.prefix(3)) { source in
                    Circle().fill(Color(cgColor: source.color)).frame(width: 4, height: 4)
                }
            }
            .frame(height: 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 7).fill(isToday ? Color.mint.opacity(0.2) : .clear))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().locale(widgetLocale)) + (calendars.isEmpty ? "" : ", " + calendars.map(\.title).joined(separator: ", ")))
    }
}

private struct PrayerWidget: View {
    @ObservedObject private var daily = DailyInfoService.shared
    let date: Date

    var body: some View {
        if !daily.showPrayerTimes {
            WidgetHint("Nyalakan Jadwal Sholat di Pengaturan → Info harian.")
        } else {
            let schedule = WidgetValues.prayerSchedule(daily.prayers, on: date)
            let now = Date()
            TimelineView(.explicit([now] + schedule.map(\.date).filter { $0 > now })) { context in
                if let next = schedule.first(where: { $0.date > context.date }) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(next.prayer.name).font(.system(size: 16, weight: .semibold))
                        Text(AgendaDay.time(next.date))
                            .font(.system(size: 34, weight: .semibold, design: .rounded)).monospacedDigit()
                        Text(Calendar.current.isDate(next.date, inSameDayAs: context.date) ? daily.city : "Perkiraan besok · \(daily.city)")
                            .font(.caption).foregroundColor(.secondary)
                    }
                } else {
                    WidgetHint("Jadwal belum tersedia. Cek kota di Pengaturan → Info harian.")
                }
            }
        }
    }
}

private struct WaterWidget: View {
    @ObservedObject private var registry = ModuleRegistry.shared
    let date: Date

    var body: some View {
        if let hydration = registry.module("hydration") as? HydrationModule {
            WaterCounter(hydration: hydration, date: date)
        } else {
            WidgetHint("Nyalakan Minum dan peregangan di Pengaturan → Fitur.")
        }
    }
}

private struct WaterCounter: View {
    @ObservedObject var hydration: HydrationModule
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(hydration.state.water) / \(hydration.target) gelas")
                .font(.system(size: 24, weight: .semibold, design: .rounded)).monospacedDigit()
            ProgressView(value: Double(min(hydration.state.water, hydration.target)), total: Double(hydration.target))
                .tint(.cyan)
            Button("+1 gelas") { hydration.add(water: 1) }
                .buttonStyle(.borderedProminent)
                .tint(.cyan)
                .disabled(hydration.state.water >= HydrationState.maxCount)
        }
        .onAppear { hydration.load(now: date) }
        .onChange(of: date) { hydration.load(now: $0) }
    }
}

private struct WorldClockWidget: View {
    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 10) {
                clock("London", zone: "Europe/London", at: context.date)
                clock("Tokyo", zone: "Asia/Tokyo", at: context.date)
            }
        }
    }

    private func clock(_ city: String, zone: String, at date: Date) -> some View {
        HStack {
            Text(city).font(.system(size: 13, weight: .medium))
            Spacer(minLength: 5)
            if let timeZone = TimeZone(identifier: zone) {
                Text(WidgetValues.clock(date, timeZone: timeZone))
                    .font(.system(size: 24, weight: .semibold, design: .rounded)).monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
