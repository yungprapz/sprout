import ManagedSettings
import ManagedSettingsUI
import UIKit

/// The screen iOS shows over a blocked app or website.
final class ShieldConfigurationProvider: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration { shield }
    override func configuration(shielding application: Application, in category: ActivityCategory)
        -> ShieldConfiguration { shield }
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { shield }
    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory)
        -> ShieldConfiguration { shield }

    private var shield: ShieldConfiguration {
        let cream = UIColor(red: 0xF8 / 255, green: 0xF5 / 255, blue: 0xEF / 255, alpha: 1)
        let forest = UIColor(red: 0x34 / 255, green: 0x4C / 255, blue: 0x40 / 255, alpha: 1)
        return ShieldConfiguration(
            backgroundColor: cream,
            icon: UIImage(systemName: "leaf.fill")?.withTintColor(forest, renderingMode: .alwaysOriginal),
            title: .init(text: "Resting for now", color: forest),
            subtitle: .init(text: "You set this time aside. This will be here when your session ends.", color: forest),
            primaryButtonLabel: .init(text: "Back to my day", color: cream),
            primaryButtonBackgroundColor: forest)
    }
}
