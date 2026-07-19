import Testing
@testable import ImageGallery

@MainActor
struct UserSettingsPresentationTests {
    @Test func typedPresentationPreferencesShareThePersistedSettingsSource() {
        let defaults = FakeUserDefaults()
        let settings = UserSettings(defaults: defaults)

        settings.appLanguage = .en
        settings.appAppearanceMode = .dark
        settings.appAccentColor = .purple

        #expect(settings.language == Language.en.rawValue)
        #expect(settings.appearanceMode == AppearanceMode.dark.rawValue)
        #expect(settings.accentColorID == AccentColor.purple.rawValue)
        #expect(defaults.string(forKey: UserDefaultsKeys.language) == Language.en.rawValue)
        #expect(defaults.integer(forKey: UserDefaultsKeys.appearanceMode) == AppearanceMode.dark.rawValue)
        #expect(defaults.string(forKey: UserDefaultsKeys.accentColorID) == AccentColor.purple.rawValue)
    }

    @Test func invalidPersistedPresentationValuesNormalizeAtTheEnvironmentBoundary() {
        let defaults = FakeUserDefaults()
        let settings = UserSettings(defaults: defaults)
        settings.language = "invalid"
        settings.appearanceMode = 999
        settings.accentColorID = "invalid"

        #expect(settings.appLanguage == .zhHans)
        #expect(settings.appAppearanceMode == .system)
        #expect(settings.appAccentColor == .system)
    }

    @Test func languageChangeIsPersistedButDoesNotMutateTheLaunchLanguage() {
        let defaults = FakeUserDefaults()
        let settings = UserSettings(defaults: defaults)
        settings.appLanguage = .zhHans
        let launchLanguage = AppLanguageActivationPolicy.launchLanguage(from: settings)

        settings.appLanguage = .en

        #expect(launchLanguage == .zhHans)
        #expect(settings.appLanguage == .en)
        #expect(defaults.string(forKey: UserDefaultsKeys.language) == Language.en.rawValue)
    }
}
