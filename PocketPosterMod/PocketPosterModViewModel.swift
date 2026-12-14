import Foundation
import UIKit
import ImageIO

enum ModTarget: String, CaseIterable, Identifiable {
    case animatedWallpaper = "Анимированные обои"
    case passcodeTheme = "Тема экрана пароля"

    var id: String { rawValue }
}

enum AppLanguageOption: String, CaseIterable, Identifiable {
    case ru = "Русский"
    case en = "English"

    var id: String { rawValue }
}

struct DevicePreset: Identifiable, Equatable, Codable {
    let id: String
    let modelName: String
    let iosLabel: String
    let colorName: String
    let symbolName: String
    let customImageFileName: String?

    static let presets: [DevicePreset] = [
        DevicePreset(
            id: "iphone_13",
            modelName: "iPhone 13",
            iosLabel: "iOS 26.6.1",
            colorName: "Цвет не определён",
            symbolName: "iphone",
            customImageFileName: nil
        ),
        DevicePreset(
            id: "iphone_duo",
            modelName: "iPhone Duo",
            iosLabel: "iOS 26.6.1",
            colorName: "Titanium Duo",
            symbolName: "iphone.gen3",
            customImageFileName: nil
        ),
        DevicePreset(
            id: "iphone_16_pro",
            modelName: "iPhone 16 Pro",
            iosLabel: "iOS 26.6.1",
            colorName: "Desert",
            symbolName: "iphone.gen2",
            customImageFileName: nil
        )
    ]
}

@MainActor
final class PocketPosterModViewModel: ObservableObject {
    private let defaults = UserDefaults.standard

    private enum Keys {
        static let presetID = "ppm.devicePresetID"
        static let customModelName = "ppm.customModelName"
        static let customColorName = "ppm.customColorName"
        static let customDeviceImageName = "ppm.customDeviceImageName"
        static let language = "ppm.language"
        static let target = "ppm.target"
    }

    @Published var selectedTarget: ModTarget {
        didSet { defaults.set(selectedTarget.rawValue, forKey: Keys.target) }
    }

    @Published var language: AppLanguageOption {
        didSet { defaults.set(language.rawValue, forKey: Keys.language) }
    }

    @Published var devicePreset: DevicePreset {
        didSet { defaults.set(devicePreset.id, forKey: Keys.presetID) }
    }

    @Published var customModelName: String {
        didSet { defaults.set(customModelName, forKey: Keys.customModelName) }
    }

    @Published var customColorName: String {
        didSet { defaults.set(customColorName, forKey: Keys.customColorName) }
    }

    @Published var customDeviceImageURL: URL?
    @Published var lastAppliedFileName: String?
    @Published var statusMessage: String = "Выберите файл — применение запустится сразу"
    @Published var isBusy: Bool = false

    /// Автоматический выбор движка без ручных переключателей:
    /// - Для темы экрана пароля: hotd0g
    /// - Для анимированных обоев: Escape (либо hotd0g, если нужно)
    var resolvedEngineName: String {
        switch selectedTarget {
        case .passcodeTheme:
            return "hotd0g"
        case .animatedWallpaper:
            return "Escape"
        }
    }

    var effectiveModelTitle: String {
        let trimmed = customModelName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? devicePreset.modelName : trimmed
    }

    var effectiveColorTitle: String {
        let trimmed = customColorName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? devicePreset.colorName : trimmed
    }

    init() {
        let savedTarget = defaults.string(forKey: Keys.target).flatMap(ModTarget.init(rawValue:)) ?? .animatedWallpaper
        let savedLang = defaults.string(forKey: Keys.language).flatMap(AppLanguageOption.init(rawValue:)) ?? .ru
        let savedPresetID = defaults.string(forKey: Keys.presetID) ?? "iphone_13"
        let preset = DevicePreset.presets.first(where: { $0.id == savedPresetID }) ?? DevicePreset.presets[0]

        self.selectedTarget = savedTarget
        self.language = savedLang
        self.devicePreset = preset
        self.customModelName = defaults.string(forKey: Keys.customModelName) ?? preset.modelName
        self.customColorName = defaults.string(forKey: Keys.customColorName) ?? preset.colorName

        if let imgName = defaults.string(forKey: Keys.customDeviceImageName) {
            let candidate = Self.appSupportDirectory().appendingPathComponent(imgName)
            if FileManager.default.fileExists(atPath: candidate.path) {
                self.customDeviceImageURL = candidate
            }
        }
    }

    func selectPreset(_ preset: DevicePreset) {
        devicePreset = preset
        customModelName = preset.modelName
        customColorName = preset.colorName
        statusMessage = "Модель изменена на \(preset.modelName)"
    }

    func cycleLanguage() {
        let all = AppLanguageOption.allCases
        guard let idx = all.firstIndex(of: language) else { return }
        language = all[(idx + 1) % all.count]
        statusMessage = "Язык: \(language.rawValue)"
    }

    func saveCustomDeviceImage(from sourceURL: URL) {
        Task {
            do {
                let savedURL = try copyIntoAppSupport(sourceURL: sourceURL, prefix: "DeviceIcon")
                guard UIImage(contentsOfFile: savedURL.path) != nil else {
                    throw NSError(domain: "PocketPosterMod", code: 11, userInfo: [NSLocalizedDescriptionKey: "Некорректная картинка модели"])
                }
                self.customDeviceImageURL = savedURL
                self.defaults.set(savedURL.lastPathComponent, forKey: Keys.customDeviceImageName)
                self.statusMessage = "Картинка модели обновлена"
            } catch {
                self.statusMessage = "Ошибка картинки модели: \(error.localizedDescription)"
            }
        }
    }

    /// Сразу запускает применение выбранного файла без отдельной кнопки «Запустить»
    func pickAndRunImmediately(url: URL) {
        isBusy = true
        statusMessage = "Загрузка и запуск (\(resolvedEngineName))..."

        Task {
            do {
                let localFile = try copyIntoAppSupport(sourceURL: url, prefix: "Payload")
                lastAppliedFileName = url.lastPathComponent

                switch selectedTarget {
                case .animatedWallpaper:
                    guard UIImage(contentsOfFile: localFile.path) != nil else {
                        throw NSError(domain: "PocketPosterMod", code: 21, userInfo: [NSLocalizedDescriptionKey: "Файл не является изображением"])
                    }
                    let source = CGImageSourceCreateWithURL(localFile as CFURL, nil)
                    let frames = source.map { CGImageSourceGetCount($0) } ?? 0
                    if frames <= 1 {
                        throw NSError(domain: "PocketPosterMod", code: 22, userInfo: [NSLocalizedDescriptionKey: "Нужен анимированный файл обоев (>1 кадра)"])
                    }
                    try applyAnimatedWallpaper(fileURL: localFile)
                    statusMessage = "Запущено и применено: анимированные обои (\(url.lastPathComponent))"

                case .passcodeTheme:
                    try applyPasscodeTheme(fileURL: localFile)
                    statusMessage = "Запущено и применено: тема пароля (\(url.lastPathComponent))"
                }
            } catch {
                statusMessage = "Ошибка: \(error.localizedDescription)"
            }
            self.isBusy = false
        }
    }

    private static func appSupportDirectory() -> URL {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("PocketPosterMod", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private func copyIntoAppSupport(sourceURL: URL, prefix: String) throws -> URL {
        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessing { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let fm = FileManager.default
        let dir = Self.appSupportDirectory()
        let ext = sourceURL.pathExtension.isEmpty ? "bin" : sourceURL.pathExtension
        let targetName = "\(prefix)_\(UUID().uuidString).\(ext)"
        let destination = dir.appendingPathComponent(targetName)
        try fm.copyItem(at: sourceURL, to: destination)
        return destination
    }

    // MARK: - Вызовы движков (без переключателей в UI)
    private func applyAnimatedWallpaper(fileURL: URL) throws {
        // TODO: Подключить функцию применения анимированных обоев из EscapeEngine.m / BQCore.m (fileURL.path)
    }

    private func applyPasscodeTheme(fileURL: URL) throws {
        // TODO: Подключить функцию применения темы экрана пароля из Hotd0gShim.m (fileURL.path)
    }
}
