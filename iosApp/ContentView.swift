import SwiftUI
import AVFoundation

// MARK: - Root
struct ContentView: View {
    var body: some View { MainTabView() }
}

// MARK: - Tabs
struct MainTabView: View {
    @State private var selectedTab = 0
    var body: some View {
        TabView(selection: $selectedTab) {
            CameraTabView()
                .tabItem { Label("Камера", systemImage: "camera.fill") }.tag(0)
            HistoryTabView()
                .tabItem { Label("История", systemImage: "clock.fill") }.tag(1)
            WorkshopsTabView()
                .tabItem { Label("Сервисы", systemImage: "wrench.and.screwdriver.fill") }.tag(2)
            SubscriptionTabView()
                .tabItem { Label("Тариф", systemImage: "star.fill") }.tag(3)
        }
        .accentColor(.blue)
    }
}

// MARK: - Camera Tab
struct CameraTabView: View {
    @StateObject private var cameraManager = CameraManager()
    @State private var showAnalysis = false
    @State private var capturedImage: UIImage?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if cameraManager.isAuthorized {
                    CameraPreviewView(cameraManager: cameraManager, onPhotoCaptured: { img in
                        capturedImage = img; showAnalysis = true
                    }).ignoresSafeArea()
                } else {
                    PermissionDeniedView()
                }

                // Рамка наводки
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.blue.opacity(0.8), lineWidth: 2)
                    .frame(width: 260, height: 260)
                    .shadow(color: .blue.opacity(0.3), radius: 8)

                VStack {
                    Text("Наведите камеру на повреждение")
                        .foregroundColor(.white).font(.footnote)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(.ultraThinMaterial).cornerRadius(8)
                        .padding(.top, 90)
                    Spacer()

                    // Кнопка теста
                    Button {
                        capturedImage = makeMockCarImage()
                        showAnalysis = true
                    } label: {
                        Label("Тест: Audi A6", systemImage: "car.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18).padding(.vertical, 9)
                            .background(Color.blue.opacity(0.85))
                            .cornerRadius(20)
                    }
                    .padding(.bottom, 10)
                }

                CameraControlsView(cameraManager: cameraManager) { img in
                    capturedImage = img; showAnalysis = true
                }
            }
            .navigationTitle("CarDamageAI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { cameraManager.toggleFlash() } label: {
                        Image(systemName: cameraManager.isFlashEnabled ? "bolt.fill" : "bolt.slash.fill")
                            .foregroundColor(cameraManager.isFlashEnabled ? .yellow : .white)
                    }
                }
            }
        }
        .sheet(isPresented: $showAnalysis) {
            if let img = capturedImage {
                AnalysisView(image: img)
            }
        }
        .onAppear {
            // Авто-запуск теста для демо (убрать в продакшне)
            // Сначала устанавливаем изображение синхронно, затем показываем лист
            capturedImage = makeMockCarImage()
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                showAnalysis = true
            }
        }
    }

    // Генерация мок-картинки для теста
    private func makeMockCarImage() -> UIImage {
        let size = CGSize(width: 800, height: 500)
        UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
        defer { UIGraphicsEndImageContext() }
        UIColor(red: 0.12, green: 0.14, blue: 0.18, alpha: 1).setFill()
        UIRectFill(CGRect(origin: .zero, size: size))
        let attrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.white,
            .font: UIFont.boldSystemFont(ofSize: 22)
        ]
        ("Audi A6 3.0 TDI quattro 2022\nПовреждение: задний бампер, стоп-сигнал, вмятина крышки" as NSString)
            .draw(at: CGPoint(x: 40, y: 200), withAttributes: attrs)
        return UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
    }
}

// MARK: - Permission Denied
struct PermissionDeniedView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill").font(.system(size: 60)).foregroundColor(.white)
            Text("Требуется доступ к камере").foregroundColor(.white).font(.headline)
            Button("Открыть Настройки") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }.buttonStyle(.borderedProminent)
        }
    }
}

// MARK: - Camera Controls
struct CameraControlsView: View {
    @ObservedObject var cameraManager: CameraManager
    var onPhotoCaptured: (UIImage) -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack(spacing: 40) {
                Button(action: {}) {
                    Image(systemName: "photo.on.rectangle").font(.system(size: 28)).foregroundColor(.white)
                        .frame(width: 56, height: 56).background(Color.gray.opacity(0.8)).clipShape(Circle())
                }
                Button {
                    cameraManager.capturePhoto { img in
                        if let img = img { onPhotoCaptured(img) }
                    }
                } label: {
                    Circle().fill(Color.blue).frame(width: 80, height: 80)
                        .overlay(Image(systemName: "camera.fill").font(.system(size: 32)).foregroundColor(.white))
                }
                Button { cameraManager.switchCamera() } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera").font(.system(size: 28)).foregroundColor(.white)
                        .frame(width: 56, height: 56).background(Color.gray.opacity(0.8)).clipShape(Circle())
                }
            }
            .padding(.bottom, 40)
        }
    }
}

// MARK: - Analysis View (Real Gemini)
struct AnalysisView: View {
    let image: UIImage
    @State private var state: AnalysisState = .loading
    @Environment(\.dismiss) var dismiss

    enum AnalysisState {
        case loading
        case success(GeminiDamageAnalysis)
        case failure(String)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Фото
                    Image(uiImage: image)
                        .resizable().scaledToFit()
                        .frame(maxHeight: 240).cornerRadius(16)
                        .shadow(radius: 6).padding(.horizontal)

                    switch state {
                    case .loading:
                        LoadingAnalysisView()
                            .task { await runAnalysis() }

                    case .success(let analysis):
                        GeminiResultView(analysis: analysis)

                    case .failure(let error):
                        ErrorView(message: error) {
                            state = .loading
                        }
                    }
                }
                .padding(.top)
            }
            .navigationTitle("Анализ повреждений")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }

    private func runAnalysis() async {
        do {
            let result = try await GeminiService.analyzeDamage(image: image)
            withAnimation { state = .success(result) }
        } catch {
            withAnimation { state = .failure(error.localizedDescription) }
        }
    }
}

// MARK: - Loading View
struct LoadingAnalysisView: View {
    @State private var progress: Double = 0
    @State private var stepIdx = 0

    let steps = [
        "Обнаружение автомобиля...",
        "Анализ повреждений...",
        "Оценка стоимости ремонта...",
        "Gemini 2.0 Flash Lite обрабатывает...",
        "Формирование отчёта..."
    ]

    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                Circle().stroke(Color.blue.opacity(0.15), lineWidth: 8).frame(width: 90, height: 90)
                Circle().trim(from: 0, to: progress)
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: 90, height: 90).rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.4), value: progress)
                Text("\(Int(progress * 100))%").font(.headline)
            }
            VStack(spacing: 6) {
                Text(steps[min(stepIdx, steps.count - 1)])
                    .font(.subheadline).foregroundColor(.secondary)
                    .animation(.easeInOut, value: stepIdx)
                Text("gemini-2.0-flash-lite").font(.caption2).foregroundColor(.blue.opacity(0.5))
            }
        }
        .padding(.vertical, 40)
        .onAppear {
            for (i, frac) in [0.2, 0.4, 0.6, 0.8, 1.0].enumerated() {
                let delay = Double(i) * 0.8
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    progress = frac; stepIdx = i
                }
            }
        }
    }
}

// MARK: - Gemini Result View
struct GeminiResultView: View {
    let analysis: GeminiDamageAnalysis

    private var sevColor: Color {
        switch analysis.severityLevel {
        case 1, 2: return .green
        case 3:    return .orange
        default:   return .red
        }
    }
    private var sevIcon: String {
        switch analysis.severityLevel {
        case 1, 2: return "checkmark.circle.fill"
        case 3:    return "exclamationmark.triangle.fill"
        default:   return "xmark.octagon.fill"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {

            // Заголовок + тип повреждения
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(analysis.damageType).font(.title3.weight(.bold))
                    if let loc = analysis.damageLocation {
                        Text(loc).font(.subheadline).foregroundColor(.secondary)
                    }
                }
                Spacer()
                Label(analysis.severityText, systemImage: sevIcon)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(sevColor)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(sevColor.opacity(0.12)).cornerRadius(8)
            }
            .padding()
            .background(Color(.systemGray6)).cornerRadius(12)

            // 3 метрики
            HStack(spacing: 10) {
                MetricCard(icon: "brain.head.profile", label: "Уверенность",
                           value: "\(analysis.confidencePercent)%",
                           color: analysis.confidence > 0.7 ? .green : .orange)
                MetricCard(icon: "banknote.fill", label: "Стоимость",
                           value: analysis.formattedCost, color: .blue)
                MetricCard(icon: "clock.fill", label: "Срочность",
                           value: analysis.urgencyText,
                           color: (analysis.urgencyLevel ?? 1) == 3 ? .red : .orange)
            }

            // Описание
            if let desc = analysis.description, !desc.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Описание", systemImage: "doc.text.fill").font(.headline)
                    Text(desc).font(.subheadline).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding().background(Color(.systemGray6)).cornerRadius(12)
            }

            // Затронутые детали
            if !analysis.affectedParts.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Затронутые детали", systemImage: "wrench.fill").font(.headline)
                    ForEach(analysis.affectedParts, id: \.self) { part in
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill").foregroundColor(.blue).font(.caption)
                            Text(part).font(.subheadline)
                        }
                    }
                }
                .padding().background(Color(.systemGray6)).cornerRadius(12)
            }

            // Нужные запчасти с ценами
            if !analysis.partsNeeded.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Запчасти и стоимость", systemImage: "cart.fill").font(.headline)
                    ForEach(analysis.partsNeeded, id: \.name) { part in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(part.name).font(.subheadline.weight(.medium))
                                Text(part.required ? "Обязательно" : "Опционально")
                                    .font(.caption2)
                                    .foregroundColor(part.required ? .red : .secondary)
                            }
                            Spacer()
                            let cost = NumberFormatter().also {
                                $0.numberStyle = .decimal
                                $0.groupingSeparator = " "
                            }
                            Text("\(cost.string(from: NSNumber(value: part.estimatedCost)) ?? "") ₸")
                                .font(.subheadline.weight(.semibold))
                        }
                        Divider()
                    }
                    HStack {
                        Text("Итого").font(.subheadline.weight(.bold))
                        Spacer()
                        Text(analysis.formattedCost).font(.subheadline.weight(.bold)).foregroundColor(.blue)
                    }
                }
                .padding().background(Color(.systemGray6)).cornerRadius(12)
            }

            // Метод ремонта
            if let method = analysis.repairMethod {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Рекомендация", systemImage: "lightbulb.fill").font(.headline)
                    Text(method).font(.subheadline).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let hours = analysis.laborHours {
                        Label("\(String(format: "%.1f", hours)) ч. работы", systemImage: "clock")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .padding().background(Color(.systemGray6)).cornerRadius(12)
            }

            // Powered by
            HStack {
                Spacer()
                Text("Powered by Gemini 2.0 Flash Lite")
                    .font(.caption2).foregroundColor(.secondary)
                Spacer()
            }

            // Кнопки
            VStack(spacing: 10) {
                Button { } label: {
                    Label("Найти ближайший сервис", systemImage: "location.fill")
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent)

                Button { } label: {
                    Label("Сохранить отчёт", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.bordered)
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 30)
    }
}

// MARK: - Metric Card
struct MetricCard: View {
    let icon: String; let label: String; let value: String; let color: Color
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.title3).foregroundColor(color)
            Text(value).font(.caption.weight(.bold)).foregroundColor(color)
                .multilineTextAlignment(.center).minimumScaleFactor(0.6).lineLimit(2)
            Text(label).font(.caption2).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(color.opacity(0.1)).cornerRadius(12)
    }
}

// MARK: - Error View
struct ErrorView: View {
    let message: String
    let retry: () -> Void
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48)).foregroundColor(.orange)
            Text("Ошибка анализа").font(.headline)
            Text(message).font(.subheadline).foregroundColor(.secondary)
                .multilineTextAlignment(.center).padding(.horizontal)
            Button("Повторить попытку", action: retry).buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 40)
    }
}

// MARK: - History Tab
struct HistoryTabView: View {
    let items = [
        ("Audi A6 3.0 TDI", "29 Мар 2026", "Задний бампер, стоп-сигнал", "485 000 ₸", Color.red),
        ("Toyota Camry 2.5", "15 Мар 2026", "Вмятина двери", "120 000 ₸", Color.orange),
        ("BMW X5 xDrive", "02 Мар 2026", "Трещина лобового стекла", "85 000 ₸", Color.orange),
        ("Hyundai Tucson", "18 Фев 2026", "Царапина бампера", "25 000 ₸", Color.green),
    ]
    var body: some View {
        NavigationStack {
            List(items, id: \.0) { car, date, desc, cost, color in
                HStack {
                    Circle().fill(color).frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(car).font(.headline)
                        Text(desc).font(.subheadline).foregroundColor(.secondary)
                        Text(date).font(.caption).foregroundColor(.secondary.opacity(0.6))
                    }
                    Spacer()
                    Text(cost).font(.subheadline.weight(.semibold))
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("История анализов")
        }
    }
}

// MARK: - Workshops Tab
struct WorkshopsTabView: View {
    let items = [
        ("Audi Service Official", "пр. Достык 120", 4.9, "2.5 км", "Официальный дилер"),
        ("АвтоМастер Алматы", "ул. Абая 45", 4.8, "1.2 км", "Кузовной ремонт"),
        ("Premium Body Works", "ул. Аль-Фараби 18", 4.7, "4.3 км", "Рихтовка, покраска"),
        ("АвтоСервис Плюс", "ул. Розыбакиева 89", 4.5, "3.1 км", "Покраска кузова"),
    ]
    var body: some View {
        NavigationStack {
            List(items, id: \.0) { name, addr, rating, dist, spec in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(name).font(.headline)
                        Spacer()
                        HStack(spacing: 3) {
                            Image(systemName: "star.fill").foregroundColor(.yellow).font(.caption)
                            Text(String(format: "%.1f", rating)).font(.caption.weight(.semibold))
                        }
                    }
                    Text(spec).font(.caption).foregroundColor(.blue)
                    HStack {
                        Text(addr).font(.caption).foregroundColor(.secondary)
                        Spacer()
                        Label(dist, systemImage: "location.fill").font(.caption).foregroundColor(.blue)
                    }
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("Сервисы поблизости")
        }
    }
}

// MARK: - Subscription Tab
struct SubscriptionTabView: View {
    @State private var selected = 1
    let tiers: [(String, String, String, [String])] = [
        ("Бесплатный", "0 ₸/мес", "3 анализа", ["3 анализа", "Базовый отчёт"]),
        ("Премиум",    "2 990 ₸/мес", "30 анализов", ["30 анализов", "PDF отчёты", "Поиск сервисов"]),
        ("Про",        "5 990 ₸/мес", "100 анализов", ["100 анализов", "Приоритет AI", "API доступ"]),
        ("Бизнес",     "14 990 ₸/мес", "Безлимит", ["Безлимит", "Команда", "Интеграции"]),
    ]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Text("Выберите тариф").font(.title2.weight(.bold)).padding(.top)
                    ForEach(tiers.indices, id: \.self) { i in
                        let (name, price, limit, features) = tiers[i]
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(name).font(.headline)
                                Spacer()
                                VStack(alignment: .trailing) {
                                    Text(price).font(.subheadline.weight(.bold)).foregroundColor(.blue)
                                    Text(limit).font(.caption).foregroundColor(.secondary)
                                }
                            }
                            Divider()
                            ForEach(features, id: \.self) { f in
                                Label(f, systemImage: "checkmark.circle.fill")
                                    .font(.caption).foregroundColor(selected == i ? .blue : .secondary)
                            }
                        }
                        .padding()
                        .background(selected == i ? Color.blue.opacity(0.08) : Color(.systemGray6))
                        .cornerRadius(16)
                        .overlay(RoundedRectangle(cornerRadius: 16)
                            .stroke(selected == i ? Color.blue : .clear, lineWidth: 2))
                        .onTapGesture { withAnimation { selected = i } }
                        .padding(.horizontal)
                    }
                    Button("Подключить тариф") {}.buttonStyle(.borderedProminent)
                        .controlSize(.large).frame(maxWidth: .infinity)
                        .padding(.horizontal).padding(.bottom, 30)
                }
            }
            .navigationTitle("Подписка")
        }
    }
}

// MARK: - Helper extension
extension NumberFormatter {
    func also(_ configure: (NumberFormatter) -> Void) -> NumberFormatter {
        configure(self); return self
    }
}

#Preview { ContentView() }
