import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var vm = PocketPosterModViewModel()

    @State private var showTargetFilePicker = false
    @State private var showDeviceImagePicker = false
    @State private var showDeviceEditorSheet = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Заголовок без Telegram-бейджа
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Pocket Poster Mod")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(.white)
                        Text("SideStore • Без Live Container")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 8)

                    // Карточка устройства + смена модели, картинки, цвета и языка
                    deviceCard

                    // Выбор режима (запускает сразу при выборе файла, без кнопки «Запустить»)
                    modeAndInstantRunSection

                    // Статус выполнения
                    statusCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(Color.black.ignoresSafeArea())
            .preferredColorScheme(.dark)
            .fileImporter(
                isPresented: $showTargetFilePicker,
                allowedContentTypes: vm.selectedTarget == .animatedWallpaper ? [.gif, .image] : [.item],
                allowsMultipleSelection: false
            ) { result in
                if case let .success(urls) = result, let first = urls.first {
                    vm.pickAndRunImmediately(url: first)
                }
            }
            .fileImporter(
                isPresented: $showDeviceImagePicker,
                allowedContentTypes: [.image],
                allowsMultipleSelection: false
            ) { result in
                if case let .success(urls) = result, let first = urls.first {
                    vm.saveCustomDeviceImage(from: first)
                }
            }
            .sheet(isPresented: $showDeviceEditorSheet) {
                DeviceCustomizerSheet(vm: vm)
            }
        }
    }

    private var deviceCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                deviceThumbnail
                    .frame(width: 74, height: 112)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 5) {
                    Text(vm.effectiveModelTitle)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)

                    Text(vm.devicePreset.iosLabel)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(vm.effectiveColorTitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Text("Движок: \(vm.resolvedEngineName)")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.orange.opacity(0.22))
                        .foregroundStyle(.orange)
                        .clipShape(Capsule())
                        .padding(.top, 2)
                }

                Spacer()
            }

            Divider().overlay(Color.white.opacity(0.1))

            Button {
                showDeviceEditorSheet = true
            } label: {
                HStack {
                    Text("Сменить модель, картинку и цвет")
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Divider().overlay(Color.white.opacity(0.1))

            Button {
                showDeviceImagePicker = true
            } label: {
                HStack {
                    Text("Выбрать картинку устройства")
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
            }

            Divider().overlay(Color.white.opacity(0.1))

            Button {
                vm.cycleLanguage()
            } label: {
                HStack {
                    Text("Сменить язык (\(vm.language.rawValue))")
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(Color(white: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    @ViewBuilder
    private var deviceThumbnail: some View {
        if let url = vm.customDeviceImageURL,
           let uiImg = UIImage(contentsOfFile: url.path) {
            Image(uiImage: uiImg)
                .resizable()
                .scaledToFill()
        } else {
            Image(systemName: vm.devicePreset.symbolName)
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(.white.opacity(0.85))
        }
    }

    private var modeAndInstantRunSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Режим (запуск сразу при выборе файла)")
                .font(.headline)
                .foregroundStyle(.white)

            Picker("Режим", selection: $vm.selectedTarget) {
                ForEach(ModTarget.allCases) { item in
                    Text(item.rawValue).tag(item)
                }
            }
            .pickerStyle(.segmented)

            Button {
                showTargetFilePicker = true
            } label: {
                HStack {
                    if vm.isBusy {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "bolt.fill")
                    }
                    Text(
                        vm.selectedTarget == .animatedWallpaper
                        ? "Выбрать анимированные обои и сразу применить"
                        : "Выбрать тему пароля и сразу применить"
                    )
                    .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            .disabled(vm.isBusy)

            if let lastFile = vm.lastAppliedFileName {
                Text("Последний файл: \(lastFile)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(Color(white: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Состояние")
                .font(.headline)
                .foregroundStyle(.white)
            Text(vm.statusMessage)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(white: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct DeviceCustomizerSheet: View {
    @ObservedObject var vm: PocketPosterModViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Пресеты моделей") {
                    ForEach(DevicePreset.presets) { preset in
                        Button {
                            vm.selectPreset(preset)
                        } label: {
                            HStack {
                                Image(systemName: preset.symbolName)
                                Text(preset.modelName)
                                Spacer()
                                if vm.devicePreset.id == preset.id {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                }

                Section("Своё название модели и цвет") {
                    TextField("Название модели (например, iPhone Duo)", text: $vm.customModelName)
                    TextField("Цвет", text: $vm.customColorName)
                }
            }
            .navigationTitle("Модель и цвет")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
