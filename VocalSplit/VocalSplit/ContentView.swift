import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var model: SplitViewModel
    @EnvironmentObject private var player: StemPlayer
    @State private var photoItem: PhotosPickerItem?
    @State private var showFileImporter = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    sourceCard
                    if model.source != nil { modeCard }
                    statusSection
                    historySection
                    footer
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
            .scrollIndicators(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.audio, .movie, .audiovisualContent]
        ) { result in
            model.loadFile(result)
        }
        .onChange(of: photoItem) { _, item in
            if let item {
                model.loadPhotoItem(item)
                photoItem = nil
            }
        }
        .tint(Theme.pink)
    }

    // MARK: header

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "waveform.path")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(LinearGradient(colors: [Theme.pink, Theme.teal], startPoint: .top, endPoint: .bottom))
                .frame(width: 54, height: 54)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.08)))
            VStack(alignment: .leading, spacing: 2) {
                Text("صداجدا")
                    .font(.vazir(26, bold: true, relativeTo: .title))
                Text("جدا کردن صدای خواننده از موزیک، روی خود گوشی")
                    .font(.vazir(13, relativeTo: .subheadline))
                    .foregroundStyle(Theme.secondary)
            }
            Spacer()
        }
        .padding(.top, 14)
    }

    // MARK: source

    private var sourceCard: some View {
        Card {
            Text("۱. ویدیو یا آهنگ را انتخاب کنید")
                .font(.vazir(15, bold: true))
            if model.isLoadingSource {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("در حال آماده کردن فایل…").font(.vazir(13)).foregroundStyle(Theme.secondary)
                }
            } else if let source = model.source {
                HStack(spacing: 12) {
                    Image(systemName: source.isVideo ? "film" : "music.note")
                        .font(.system(size: 20))
                        .foregroundStyle(Theme.teal)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(Theme.teal.opacity(0.15)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(source.name).font(.vazir(14, bold: true)).lineLimit(1)
                        Text(source.duration.map { "مدت: " + Persian.duration($0) } ?? "")
                            .font(.vazir(12)).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    if !model.isBusy {
                        Button {
                            player.stop()
                            model.clearSource()
                        } label: {
                            Image(systemName: "xmark.circle.fill").font(.system(size: 22)).foregroundStyle(Theme.secondary)
                        }
                    }
                }
            }
            if !model.isBusy {
                HStack(spacing: 10) {
                    PhotosPicker(selection: $photoItem, matching: .videos, photoLibrary: .shared()) {
                        pickLabel("گالری ویدیو", system: "photo.on.rectangle.angled")
                    }
                    Button { showFileImporter = true } label: {
                        pickLabel("فایل‌ها", system: "folder")
                    }
                }
                .disabled(model.isLoadingSource)
            }
        }
    }

    private func pickLabel(_ title: String, system: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: system)
            Text(title).font(.vazir(14, bold: true))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.1)))
    }

    // MARK: mode

    private var modeCard: some View {
        Card {
            Text("۲. چی می‌خوای؟")
                .font(.vazir(15, bold: true))
            HStack(spacing: 10) {
                ForEach(SplitMode.allCases) { mode in
                    Button { model.mode = mode } label: {
                        VStack(spacing: 4) {
                            Text(mode.title).font(.vazir(14, bold: true))
                            Text(mode.detail).font(.vazir(11)).foregroundStyle(Theme.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 70)
                        .padding(.horizontal, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(model.mode == mode ? Theme.pink.opacity(0.22) : Color.white.opacity(0.06))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(model.mode == mode ? Theme.pink : Color.clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .disabled(model.isBusy)

            if !model.isBusy {
                Button {
                    player.stop()
                    model.start()
                } label: {
                    HStack {
                        Image(systemName: "wand.and.stars")
                        Text(model.mode == .full ? "استخراج آهنگ" : "شروع جداسازی").font(.vazir(16, bold: true))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(LinearGradient(colors: [Theme.pink, Theme.violet], startPoint: .leading, endPoint: .trailing))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: status

    @ViewBuilder
    private var statusSection: some View {
        switch model.phase {
        case .idle:
            EmptyView()
        case .preparing:
            progressCard(title: "در حال آماده‌سازی…", value: nil, detail: nil)
        case let .extracting(fraction):
            progressCard(title: "در حال بیرون کشیدن صدا…", value: fraction, detail: Persian.number(Int(fraction * 100)) + "٪")
        case .loadingModel:
            progressCard(title: "در حال بارگذاری مدل هوش مصنوعی…", value: nil, detail: nil)
        case let .separating(current, total):
            progressCard(
                title: "در حال جداسازی…",
                value: total > 0 ? Double(current) / Double(total) : nil,
                detail: "بخش \(Persian.number(current)) از \(Persian.number(total))"
            )
        case let .finished(session):
            Card {
                HStack {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.teal)
                    Text("آماده شد!").font(.vazir(16, bold: true))
                    Spacer()
                }
                SessionStems(session: session)
            }
        case let .failed(message):
            Card {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.amber)
                    Text(message).font(.vazir(13)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func progressCard(title: String, value: Double?, detail: String?) -> some View {
        Card {
            HStack {
                Text(title).font(.vazir(15, bold: true))
                Spacer()
                if let detail { Text(detail).font(.vazir(13)).foregroundStyle(Theme.secondary) }
            }
            if let value {
                ProgressView(value: min(max(value, 0), 1))
                    .tint(Theme.pink)
                    .environment(\.layoutDirection, .leftToRight)
                    .scaleEffect(x: -1, y: 1)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
            Text("این کار روی خود گوشی انجام می‌شود و بسته به طول فایل چند دقیقه طول می‌کشد. لطفاً برنامه را باز نگه دارید.")
                .font(.vazir(12))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(role: .destructive) { model.cancel() } label: {
                Text("لغو").font(.vazir(14, bold: true))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.red.opacity(0.15)))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.red)
        }
    }

    // MARK: history

    @ViewBuilder
    private var historySection: some View {
        let finishedID: URL? = {
            if case let .finished(s) = model.phase { return s.id }
            return nil
        }()
        let past = model.sessions.filter { $0.id != finishedID }
        if !past.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("جداسازی‌های قبلی")
                    .font(.vazir(15, bold: true))
                    .padding(.top, 6)
                ForEach(past) { session in
                    HistoryRow(session: session) { model.delete(session) }
                }
            }
        }
    }

    private var footer: some View {
        Text("فایل‌ها در برنامهٔ Files، بخش «روی iPhone من › صداجدا» هم در دسترس‌اند.")
            .font(.vazir(11))
            .foregroundStyle(Theme.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
    }
}

struct HistoryRow: View {
    let session: SplitSession
    let onDelete: () -> Void
    @State private var expanded = false
    @State private var confirmDelete = false

    var body: some View {
        Card {
            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.name).font(.vazir(14, bold: true)).lineLimit(1)
                        Text("\(Persian.number(session.stems.count)) بخش · \(Persian.date(session.date))")
                            .font(.vazir(11)).foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").foregroundStyle(Theme.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded {
                SessionStems(session: session)
                Button(role: .destructive) { confirmDelete = true } label: {
                    Label { Text("حذف").font(.vazir(13, bold: true)) } icon: { Image(systemName: "trash") }
                }
                .foregroundStyle(.red)
                .confirmationDialog("این جداسازی حذف شود؟", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("حذف", role: .destructive, action: onDelete)
                    Button("انصراف", role: .cancel) {}
                }
            }
        }
    }
}

struct SessionStems: View {
    let session: SplitSession
    @EnvironmentObject private var player: StemPlayer
    @State private var exportURLs: [URL] = []
    @State private var showExporter = false

    var body: some View {
        VStack(spacing: 10) {
            ForEach(session.stems) { stem in
                StemRow(stem: stem) {
                    exportURLs = [stem.url]
                    showExporter = true
                }
            }
            HStack(spacing: 10) {
                Button {
                    exportURLs = session.stems.map(\.url)
                    showExporter = true
                } label: {
                    actionLabel("ذخیره در Files", system: "folder.badge.plus")
                }
                ShareLink(items: session.stems.map(\.url)) {
                    actionLabel("اشتراک همه", system: "square.and.arrow.up")
                }
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $showExporter) {
            FilesExporter(urls: exportURLs) { showExporter = false }
                .ignoresSafeArea()
        }
    }

    private func actionLabel(_ title: String, system: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: system)
            Text(title).font(.vazir(13, bold: true))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(0.1)))
    }
}

struct StemRow: View {
    let stem: StemFile
    let onSave: () -> Void
    @EnvironmentObject private var player: StemPlayer

    private var color: Color {
        switch stem.kind {
        case .vocals: Theme.pink
        case .instruments: Theme.teal
        case .drums: Theme.amber
        case .bass: Theme.violet
        default: Theme.teal
        }
    }

    private var isCurrent: Bool { player.playingURL == stem.url }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Button { player.toggle(stem.url) } label: {
                    Image(systemName: isCurrent && player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(color))
                }
                .buttonStyle(.plain)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: stem.kind?.symbol ?? "music.note").foregroundStyle(color)
                        Text(stem.title).font(.vazir(14, bold: true))
                    }
                    Text(Persian.size(stem.size)).font(.vazir(11)).foregroundStyle(Theme.secondary)
                }
                Spacer()
                ShareLink(item: stem.url) {
                    Image(systemName: "square.and.arrow.up").font(.system(size: 18))
                }
                Button(action: onSave) {
                    Image(systemName: "folder.badge.plus").font(.system(size: 18))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.secondary)
            }
            if isCurrent, player.duration > 0 {
                HStack(spacing: 8) {
                    Text(Persian.duration(player.position)).font(.vazir(11)).monospacedDigit()
                    Slider(
                        value: Binding(get: { player.position }, set: { player.seek(to: $0) }),
                        in: 0 ... player.duration
                    )
                    .tint(color)
                    .environment(\.layoutDirection, .leftToRight)
                    Text(Persian.duration(player.duration)).font(.vazir(11)).monospacedDigit()
                }
                .foregroundStyle(Theme.secondary)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.05)))
    }
}
