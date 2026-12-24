import SwiftUI

enum SubjectColor {
    // Checked for color-blind separation on the dark window background, in this order.
    private static let palette = [0xE76624, 0x338CED, 0x00A888, 0xD28E05, 0xE24D8B, 0x0AAC23, 0x9887EF, 0xEB6263]

    static func color(for subject: Subject, in subjects: [Subject]) -> Color {
        guard let index = subjects.firstIndex(where: { $0.id == subject.id }), index < palette.count else { return .gray }
        let hex = palette[index]
        return Color(
            .sRGB,
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

struct WeekChart: View {
    let model: TimerModel
    let week: DateInterval

    private let barHeight: CGFloat = 96

    var body: some View {
        let days = model.days(in: week)
        let longest = max(days.map { model.total(in: $0) }.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(days, id: \.start) { day in
                column(for: day, longest: longest).frame(maxWidth: .infinity)
            }
        }
    }

    private func column(for day: DateInterval, longest: TimeInterval) -> some View {
        let parts = model.totalsBySubject(in: day)
        let total = model.total(in: day)
        let isToday = day.start <= model.now && model.now < day.end
        return VStack(spacing: 6) {
            Text(total >= 1 ? DurationFormat.short(total) : " ")
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(.secondary)
            VStack(spacing: 2) {
                ForEach(parts.reversed(), id: \.subject.id) { part in
                    Rectangle()
                        .fill(SubjectColor.color(for: part.subject, in: model.data.subjects))
                        .frame(height: max(2, barHeight * part.duration / longest))
                }
            }
            .frame(width: 24)
            .clipShape(.rect(topLeadingRadius: 4, topTrailingRadius: 4))
            Rectangle().fill(.quaternary).frame(height: 1).padding(.top, -6)
            Text(day.start, format: .dateTime.weekday(.abbreviated))
                .font(.system(size: 11, weight: isToday ? .semibold : .regular))
                .foregroundStyle(isToday ? .primary : .secondary)
        }
        .frame(height: barHeight + 60, alignment: .bottom)
        .contentShape(.rect)
        .help(summary(of: day, parts: parts))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary(of: day, parts: parts))
    }

    private func summary(of day: DateInterval, parts: [(subject: Subject, duration: TimeInterval)]) -> String {
        let date = day.start.formatted(.dateTime.weekday(.wide).month().day())
        guard !parts.isEmpty else { return "\(date): no study time" }
        return ([date] + parts.map { "\($0.subject.name): \(DurationFormat.short($0.duration))" }).joined(separator: "\n")
    }
}
