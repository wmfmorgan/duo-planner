import SwiftUI
import DuoPlannerCore

enum TodayStateCard {
    static func card(
        _ title: String, _ message: String, _ button: String?, _ id: String,
        cardID: String, posture: DisplayPosture, action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TodayCopy.styled(title, font: .headline, ink: TodayInk.primary)
            TodayCopy.styled(message, font: .body, ink: TodayInk.secondary)
            if let button {
                Button(action: action) {
                    TodayCopy.text(button).font(.body.weight(.semibold)).foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, posture.isNarrowTwoPane ? 4 : 12)
                        .frame(maxWidth: posture.isNarrowTwoPane ? .infinity : nil, minHeight: 44)
                }
                    .frame(minWidth: 44, minHeight: 44)
                    .background(TodayInk.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityIdentifier(id).todayMeasured(id)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(TodayInk.hairline, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(cardID)
        .todayMeasured(cardID)
    }
}
