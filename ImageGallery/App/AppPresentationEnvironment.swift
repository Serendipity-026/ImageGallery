import SwiftUI

private struct AppPresentationEnvironmentModifier: ViewModifier {
    let settings: UserSettings
    let launchLanguage: Language

    func body(content: Content) -> some View {
        content
            // Language is a launch-scoped preference. Most app copy is
            // resolved through Bundle-backed String(localized:), so changing
            // only SwiftUI's locale at runtime would create a mixed-language
            // process. Persist the new language and apply it on next launch.
            .environment(\.locale, Locale(identifier: launchLanguage.localeId))
            .preferredColorScheme(settings.appAppearanceMode.colorScheme)
            // `preferredColorScheme(nil)` does not clear an explicit window
            // appearance that was set by an earlier forced mode, so the
            // returned "follow system" state needs one AppKit-level reset.
            .appliesAppAppearance(settings.appAppearanceMode)
            .tint(settings.appAccentColor.color)
            .environment(\.appAccent, settings.appAccentColor.color)
    }
}

extension View {
    func appPresentationEnvironment(settings: UserSettings, launchLanguage: Language) -> some View {
        modifier(AppPresentationEnvironmentModifier(settings: settings, launchLanguage: launchLanguage))
    }
}
