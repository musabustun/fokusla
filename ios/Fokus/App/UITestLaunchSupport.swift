#if DEBUG
import FokusData
import FokusDomain
import OSLog
import SwiftData
import UIKit

private let logger = Logger(subsystem: "com.musabustun.fokus", category: "ui-test")

/// UI testlerini hızlandıran başlatma argümanları (yalnızca DEBUG ve `-FokusUITestMode` ile).
///
/// - `-FokusUITestOnboarded`: karşılama akışını atlar; profil hazır oluşturulur. Alan varsayılanı SAY;
///   `-FokusUITestField EA` ile değiştirilir. Karşılama akışının kendisini test edenler bu argümanı vermez.
/// - `-FokusUITestDisableAnimations`: UIKit animasyonlarını (gezinme, sayfa, klavye) kapatır; beklemeler kısalır.
@MainActor
enum UITestLaunchSupport {
    static let onboardedArgument = "-FokusUITestOnboarded"
    static let fieldArgument = "-FokusUITestField"
    static let disableAnimationsArgument = "-FokusUITestDisableAnimations"

    static func apply(arguments: [String], container: ModelContainer) {
        if arguments.contains(disableAnimationsArgument) {
            UIView.setAnimationsEnabled(false)
        }
        guard arguments.contains(onboardedArgument) else { return }
        do {
            try ProfileRepository(context: container.mainContext)
                .completeOnboarding(field: field(from: arguments), appleUserId: nil, displayName: nil)
        } catch {
            logger.error("UI test profili oluşturulamadı: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// `-FokusUITestField <SAY|EA|SOZ|DIL>`; yoksa ya da geçersizse SAY.
    static func field(from arguments: [String]) -> YksField {
        guard let index = arguments.firstIndex(of: fieldArgument), arguments.indices.contains(index + 1) else {
            return .say
        }
        return YksField(rawValue: arguments[index + 1]) ?? .say
    }
}
#endif
