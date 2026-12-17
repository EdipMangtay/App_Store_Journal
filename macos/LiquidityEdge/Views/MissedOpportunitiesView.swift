import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct MissedDetailRoute: Identifiable {
    let id = UUID()
    var opportunityID: UUID
}

struct MissedOpportunitiesView: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet

    enum PeriodFilter: String, CaseIterable {
        case all = "Tümü"
        case today = "Bugün"
        case week = "Bu Hafta"
        case month = "Bu Ay"
    }

    enum GalleryLayout: String, CaseIterable {
        case byDay = "Günlere Göre"
        case grid = "Izgara Galeri"
    }

    // Composer state
    @State private var editingID: UUID? = nil
    @State private var composerExpanded = true
    @State private var draftDate = Date()
    @State private var draftInstrument = "NQ"
    @State private var draftDirection = "Long"
    @State private var draftSession = "NY AM"
    @State private var draftTimeframe = "5M"
    @State private var draftSetup = ""
    @State private var draftPotentialR: Double? = nil
    @State private var draftReason = MissedOpportunity.reasons[0]
    @State private var draftNotes = ""
    @State private var draftFavorite = false
    @State private var draftShots: [ScreenshotDraft] = []
    @State private var isDropTargeted = false
    @State private var loadingDrop = false
    @State private var composerError: String?
    @State private var saveToast: String?
    @State private var previewingShot: ScreenshotDraft?

    // Gallery filter state
    @State private var searchQuery = ""
    @State private var periodFilter: PeriodFilter = .all
    @State private var instrumentFilter = "Tümü"
    @State private var reasonFilter = "Tümü"
    @State private var favoritesOnly = false
    @State private var galleryLayout: GalleryLayout = .byDay
    @State private var pendingDelete: MissedOpportunity?

    private var allItems: [MissedOpportunity] {
        store.scopedMissedOpportunities
    }

    private var filteredItems: [MissedOpportunity] {
        let cal = store.preferences.calendar
        let now = Date()
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return allItems.filter { item in
            switch periodFilter {
            case .all: break
            case .today: if !cal.isDate(item.date, inSameDayAs: now) { return false }
            case .week: if !cal.isDate(item.date, equalTo: now, toGranularity: .weekOfYear) { return false }
            case .month: if !cal.isDate(item.date, equalTo: now, toGranularity: .month) { return false }
            }
            if instrumentFilter != "Tümü" && item.instrument != instrumentFilter { return false }
            if reasonFilter != "Tümü" && item.reason != reasonFilter { return false }
            if favoritesOnly && !item.favorite { return false }
            if !q.isEmpty {
                let hay = "\(item.instrument) \(item.direction) \(item.session) \(item.timeframe) \(item.setupName) \(item.reason) \(item.notes) \(item.tags.joined(separator: " "))".lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }
    }

    private var dayGroups: [(day: Date, items: [MissedOpportunity])] {
        let cal = store.preferences.calendar
        let dict = Dictionary(grouping: filteredItems) { cal.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { ($0, dict[$0] ?? []) }
    }

    var body: some View {
        let items = allItems
        let visible = filteredItems
        let cal = store.preferences.calendar
        let todayCount = items.filter { cal.isDateInToday($0.date) }.count
        let totalMissedR = items.compactMap(\.potentialR).reduce(0, +)
        let favCount = items.filter(\.favorite).count
        let topReason = Dictionary(grouping: items, by: \.reason)
            .max(by: { $0.value.count < $1.value.count })?.key ?? "—"

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                // Header
                HStack(alignment: .top, spacing: 18) {
                    PageHeader(
                        eyebrow: "GÖRSEL FIRSAT ARŞİVİ · SÜRÜKLE & BIRAK",
                        title: "Alınmayan İşlemler & Fırsat Galerisi",
                        subtitle: "Marketin her gün sunduğu ama girmediğin fırsatları grafik görseli ve alt notlarıyla arşivle, görsel hafızanı güçlendir."
                    )
                    Spacer(minLength: 8)
                    HStack(spacing: 10) {
                        Button {
                            pasteFromClipboard()
                        } label: {
                            Label("Panodan Yapıştır (⌘V)", systemImage: "doc.on.clipboard")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false))
                        .help(L10n.tr("Grafik veya ekran görüntüsünü panodan doğrudan yapıştır", en: "Paste a chart or screenshot directly from clipboard"))

                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                if !composerExpanded { composerExpanded = true }
                                else if editingID != nil { resetComposer() }
                                else { composerExpanded.toggle() }
                            }
                        } label: {
                            Label(composerExpanded ? "Paneli Daralt" : "Yeni Fırsat Ekle", systemImage: composerExpanded ? "chevron.up" : "plus")
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: !composerExpanded))
                    }
                }

                // KPI Telemetry Ribbon
                GlassRibbon(accent: Palette.cyan) {
                    HStack(spacing: 18) {
                        kpiBlock("TOPLAM FIRSAT", "\(items.count)", sub: "\(items.reduce(0) { $0 + $1.images.count }) grafik görseli", color: Palette.ink)
                        dividerLine
                        kpiBlock("BUGÜN EKLENEN", "\(todayCount)", sub: "Günlük piyasa gözlemi", color: todayCount > 0 ? Palette.mint : Palette.muted)
                        dividerLine
                        kpiBlock("KAÇAN POTANSİYEL R", totalMissedR > 0 ? "+\(Format.number(totalMissedR))R" : Format.r(totalMissedR), sub: "Fırsat maliyeti toplamı", color: Palette.amber)
                        dividerLine
                        kpiBlock("A+ ÖRNEKLER", "\(favCount)", sub: "Yıldızlı yüksek kalite", color: Palette.cyan)
                        dividerLine
                        kpiBlock("EN SIK SEBEP", topReason, sub: "Birincil giriş engeli", color: Palette.blue)
                    }
                }

                // Drag & Drop Composer + Notes Below
                if composerExpanded {
                    composerPanel
                }

                // Filter & View Controls
                filterToolbar(totalCount: items.count, visibleCount: visible.count)

                // Gallery Grid / Day-Grouped Stream
                if visible.isEmpty {
                    EmptyJournal(
                        title: items.isEmpty ? "Alınmayan İşlemler Galerisi Boş" : "Filtreye Uygun Fırsat Bulunamadı",
                        subtitle: items.isEmpty
                            ? "Yukarıdaki alana Finder'dan grafik sürükleyip bırakın veya ⌘V ile yapıştırın, altta notunuzu alıp galeriye kaydedin."
                            : "Arama metnini veya aktif filtreleri sıfırlayarak tüm görsel arşivi görüntüleyebilirsiniz.",
                        actionTitle: items.isEmpty ? "Dosyadan Grafik Seç" : "Filtreleri Temizle",
                        action: {
                            if items.isEmpty {
                                composerExpanded = true
                                pickImages()
                            } else {
                                searchQuery = ""
                                periodFilter = .all
                                instrumentFilter = "Tümü"
                                reasonFilter = "Tümü"
                                favoritesOnly = false
                            }
                        }
                    )
                } else if galleryLayout == .byDay {
                    ForEach(dayGroups, id: \.day) { group in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 10) {
                                Capsule().fill(Palette.mint).frame(width: 4, height: 16)
                                Text(dayHeaderTitle(group.day, calendar: cal))
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(Palette.ink)
                                Badge(text: "\(group.items.count) fırsat", color: Palette.cyan)
                                let dayR = group.items.compactMap(\.potentialR).reduce(0, +)
                                if dayR > 0 {
                                    Badge(text: "+\(Format.number(dayR))R", color: Palette.amber)
                                }
                                Rectangle().fill(Palette.line.opacity(0.65)).frame(height: 1)
                            }
                            galleryGrid(items: group.items)
                        }
                    }
                } else {
                    galleryGrid(items: visible)
                }
            }
            .padding(28)
        }
        // Global page drop support so dropping ANYWHERE on the page works effortlessly
        .onDrop(of: [.fileURL, .png, .tiff, .jpeg, .image], isTargeted: $isDropTargeted) { providers in
            handleDropProviders(providers)
        }
        .sheet(item: $previewingShot) { shot in
            ScreenshotViewer(initial: shot) { changed in
                if let idx = draftShots.firstIndex(where: { $0.id == changed.id }) {
                    draftShots[idx] = changed
                }
            }
        }
        .confirmationDialog(
            "Bu kayıt galeriden kalıcı olarak silinsin mi?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Kaydı Sil", role: .destructive) {
                if let target = pendingDelete {
                    do {
                        try store.deleteMissedOpportunity(target.id)
                        if editingID == target.id { resetComposer() }
                    } catch { store.report(error) }
                    pendingDelete = nil
                }
            }
            Button("Vazgeç", role: .cancel) { pendingDelete = nil }
        }
    }

    // MARK: - Drag & Drop + Notes Composer Panel

    private var composerPanel: some View {
        Panel(
            title: editingID == nil ? "YENİ FIRSAT KAYDI · GÖRSEL SÜRÜKLE BIRAK & ALT NOT" : "FIRSAT KAYDINI DÜZENLE",
            subtitle: "Grafik görsellerini üst alana sürükleyip bırakın (veya ⌘V yapıştırın), hemen altında gözlem notlarınızı yazıp galeriye kaydedin.",
            accent: isDropTargeted ? Palette.mint : Palette.cyan
        ) {
            VStack(alignment: .leading, spacing: 16) {
                // 1. Visual Drag & Drop Stage
                VStack(spacing: 14) {
                    if draftShots.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: isDropTargeted ? "arrow.down.doc.fill" : "photo.badge.plus")
                                .font(.system(size: 30, weight: .light))
                                .foregroundStyle(isDropTargeted ? Palette.mint : Palette.cyan)
                                .frame(width: 62, height: 62)
                                .background((isDropTargeted ? Palette.mint : Palette.cyan).opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
                            Text(isDropTargeted ? "Bırak! Grafik hemen yüklenecek" : "Grafik ekran görüntülerini buraya sürükle ve bırak")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Palette.ink)
                            Text(L10n.tr("Finder'dan sürükle, grafik uygulamanızdan ⌘V ile yapıştır veya dosyadan çoklu seç · PNG, JPEG, HEIC, TIFF", en: "Drag from Finder, paste with ⌘V from your charting app, or select multiple files · PNG, JPEG, HEIC, TIFF"))
                                .font(.system(size: 11))
                                .foregroundStyle(Palette.muted)
                            HStack(spacing: 10) {
                                Button { pickImages() } label: {
                                    Label("Dosyadan Seç", systemImage: "folder.badge.plus")
                                }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                Button { pasteFromClipboard() } label: {
                                    Label("Panodan Yapıştır (⌘V)", systemImage: "doc.on.clipboard")
                                }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            }
                            .padding(.top, 2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Label("\(draftShots.count) grafik yüklendi · Üzerine tıklayıp çizim yapabilir veya yeni görsel sürükleyebilirsin", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(Palette.mint)
                                Spacer()
                                if loadingDrop { ProgressView().controlSize(.small) }
                                Button { pickImages() } label: {
                                    Label("+ Grafik Ekle", systemImage: "photo.badge.plus")
                                }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                                Button { pasteFromClipboard() } label: {
                                    Label("⌘V Yapıştır", systemImage: "doc.on.clipboard")
                                }
                                .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(draftShots) { shot in
                                        VStack(alignment: .leading, spacing: 6) {
                                            ZStack(alignment: .topTrailing) {
                                                Button {
                                                    previewingShot = shot
                                                } label: {
                                                    ZStack {
                                                        ScreenshotThumbnail(data: shot.thumbnailData, cacheKey: "missed-draft-\(shot.id.uuidString)")
                                                            .frame(width: 240, height: 145)
                                                        if !shot.annotations.isEmpty {
                                                            AnnotationLayer(annotations: shot.annotations)
                                                                .frame(width: 240, height: 145)
                                                        }
                                                    }
                                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                                    .overlay(alignment: .bottomLeading) {
                                                        Text("Çiz & Büyüt")
                                                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                            .foregroundStyle(.white)
                                                            .padding(.horizontal, 7).padding(.vertical, 3.5)
                                                            .background(Color.black.opacity(0.68), in: Capsule())
                                                            .padding(7)
                                                    }
                                                }
                                                .buttonStyle(.plain)

                                                Button {
                                                    draftShots.removeAll { $0.id == shot.id }
                                                } label: {
                                                    Image(systemName: "xmark.circle.fill")
                                                        .font(.system(size: 18))
                                                        .foregroundStyle(.white, Palette.red)
                                                }
                                                .buttonStyle(.plain)
                                                .padding(6)
                                                .help("Görseli kaldır")
                                            }
                                            HStack {
                                                Text(verbatim: shot.name)
                                                    .font(.system(size: 10))
                                                    .foregroundStyle(Palette.muted)
                                                    .lineLimit(1)
                                                Spacer()
                                                if !shot.annotations.isEmpty {
                                                    Badge(text: "\(shot.annotations.count) çizim", color: Palette.amber)
                                                }
                                            }
                                            .frame(width: 240)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(14)
                    }
                }
                .background(
                    (isDropTargeted ? Palette.mint.opacity(0.11) : Palette.canvas.opacity(0.45)),
                    in: RoundedRectangle(cornerRadius: 14)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(
                            isDropTargeted ? Palette.mint : Palette.line.opacity(0.95),
                            style: StrokeStyle(lineWidth: isDropTargeted ? 2 : 1.2, dash: [6, 5])
                        )
                )

                // 2. Quick Trade Opportunity Metadata Row
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        // Instrument
                        VStack(alignment: .leading, spacing: 4) {
                            Text("ENSTRÜMAN").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            let symbols = store.instruments.filter(\.enabled).map(\.symbol)
                            Picker("", selection: $draftInstrument) {
                                ForEach(symbols.isEmpty ? Catalog.instruments : symbols, id: \.self) { Text($0).tag($0) }
                            }
                            .labelsHidden().controlSize(.large).frame(width: 118)
                        }

                        // Direction
                        VStack(alignment: .leading, spacing: 4) {
                            Text("YÖN").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            SegmentedTabs(options: ["Long", "Short"], selection: $draftDirection, title: { $0 == "Long" ? "LONG" : "SHORT" })
                        }

                        // Session
                        VStack(alignment: .leading, spacing: 4) {
                            Text("SEANS").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            Picker("", selection: $draftSession) {
                                ForEach(store.preferences.sessions, id: \.self) { Text(L10n.text($0)).tag($0) }
                            }
                            .labelsHidden().controlSize(.large).frame(width: 130)
                        }

                        // Timeframe
                        VStack(alignment: .leading, spacing: 4) {
                            Text("ZAMAN DİLİMİ").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            Picker("", selection: $draftTimeframe) {
                                ForEach(Catalog.timeframes, id: \.self) { Text($0).tag($0) }
                            }
                            .labelsHidden().controlSize(.large).frame(width: 96)
                        }

                        // Date
                        VStack(alignment: .leading, spacing: 4) {
                            Text("TARİH & SAAT").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            DatePicker("", selection: $draftDate, displayedComponents: [.date, .hourAndMinute])
                                .labelsHidden().controlSize(.large)
                        }

                        Spacer(minLength: 0)

                        // Favorite A+ Toggle
                        Button {
                            draftFavorite.toggle()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: draftFavorite ? "star.fill" : "star")
                                    .foregroundStyle(draftFavorite ? Palette.amber : Palette.muted)
                                Text("A+ Örnek")
                                    .font(.system(size: 11.5, weight: .semibold))
                            }
                            .padding(.horizontal, 11).padding(.vertical, 7)
                            .background(draftFavorite ? Palette.amber.opacity(0.14) : Palette.field, in: RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(draftFavorite ? Palette.amber.opacity(0.55) : Palette.line))
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 12) {
                        // Reason why not taken
                        VStack(alignment: .leading, spacing: 4) {
                            Text("NEDEN ALMADIM?").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            Picker("", selection: $draftReason) {
                                ForEach(MissedOpportunity.reasons, id: \.self) { Text($0).tag($0) }
                            }
                            .labelsHidden().controlSize(.large).frame(width: 215)
                        }

                        // Setup / Strategy
                        VStack(alignment: .leading, spacing: 4) {
                            Text("STRATEJİ / MODEL").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            Menu {
                                Button("Belirtilmedi") { draftSetup = "" }
                                ForEach(store.setups) { s in
                                    Button(s.name) { draftSetup = s.name }
                                }
                            } label: {
                                HStack {
                                    Text(draftSetup.isEmpty ? "Strateji seç (opsiyonel)" : draftSetup)
                                        .font(.system(size: 12))
                                        .foregroundStyle(draftSetup.isEmpty ? Palette.muted : Palette.ink)
                                        .lineLimit(1)
                                    Spacer()
                                    Image(systemName: "chevron.down").font(.system(size: 10)).foregroundStyle(Palette.muted)
                                }
                                .padding(.horizontal, 10).frame(width: 205, height: 32)
                                .background(Palette.field, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Palette.line))
                            }
                            .buttonStyle(.plain)
                        }

                        // Potential R
                        VStack(alignment: .leading, spacing: 4) {
                            Text("POTANSİYEL R").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                            HStack(spacing: 6) {
                                LiveOptionalDoubleTextField("Örn: 2.5", value: $draftPotentialR)
                                    .textFieldStyle(EdgeTextFieldStyle())
                                    .frame(width: 82)
                                ForEach([1.0, 2.0, 3.0, 5.0], id: \.self) { r in
                                    Button("+\(Int(r))R") { draftPotentialR = r }
                                        .buttonStyle(EdgeButtonStyle(prominent: draftPotentialR == r, compact: true))
                                }
                            }
                        }

                        Spacer(minLength: 0)
                    }
                }

                // 3. Dedicated Bottom Notes Area directly under the chart preview
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("NOTLAR & PİYASA GÖZLEMİ", systemImage: "note.text")
                            .font(EdgeType.eyebrow).tracking(1.2)
                            .foregroundStyle(Palette.mint)
                        Spacer()
                        Text("\(draftNotes.count) karakter")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                    ZStack(alignment: .topLeading) {
                        if draftNotes.isEmpty {
                            Text("Market bu fırsatı nasıl sundu? Hangi likidite alındı, hangi teyit oluştu ve neden işleme girmedin? Bir sonraki benzer fırsatta ne yapacaksın...")
                                .font(.system(size: 12.5))
                                .foregroundStyle(Palette.muted.opacity(0.65))
                                .padding(.horizontal, 13).padding(.vertical, 11)
                                .allowsHitTesting(false)
                        }
                        TextEditor(text: $draftNotes)
                            .font(.system(size: 13))
                            .scrollContentBackground(.hidden)
                            .padding(8)
                            .frame(minHeight: 92, maxHeight: 165)
                    }
                    .background(Palette.field, in: RoundedRectangle(cornerRadius: 11))
                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Palette.line.opacity(0.9)))
                }

                if let composerError {
                    Label(composerError, systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Palette.amber)
                }

                if let saveToast {
                    Label(saveToast, systemImage: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Palette.mint)
                }

                // Save / Clear Bar
                HStack(spacing: 12) {
                    Button {
                        saveComposerEntry()
                    } label: {
                        Label(editingID == nil ? "Galeriye Kaydet" : "Değişiklikleri Güncelle", systemImage: "checkmark.circle.fill")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: true))
                    .disabled(draftShots.isEmpty && draftNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if editingID != nil || !draftShots.isEmpty || !draftNotes.isEmpty {
                        Button(editingID == nil ? "Temizle" : "Düzenlemeden Vazgeç") {
                            resetComposer()
                        }
                        .buttonStyle(EdgeButtonStyle(prominent: false))
                    }

                    Spacer()
                    Text("Görseller yerel diskte tam çözünürlüklü saklanır ve JSON yedeğine dahildir.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Palette.muted)
                }
            }
        }
    }

    // MARK: - Gallery Filter Bar

    private func filterToolbar(totalCount: Int, visibleCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Palette.muted)
                    TextField("Parite, strateji, not veya sebep ara...", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5))
                    if !searchQuery.isEmpty {
                        Button { searchQuery = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.muted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .frame(maxWidth: 320)
                .background(Palette.field, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.line))

                SegmentedTabs(options: PeriodFilter.allCases, selection: $periodFilter, title: { $0.rawValue })

                Spacer(minLength: 0)

                SegmentedTabs(options: GalleryLayout.allCases, selection: $galleryLayout, title: { $0.rawValue })
            }

            HStack(spacing: 10) {
                let instruments = ["Tümü"] + Array(Set(allItems.map(\.instrument))).sorted()
                Picker("Enstrüman", selection: $instrumentFilter) {
                    ForEach(instruments, id: \.self) { Text($0).tag($0) }
                }
                .controlSize(.regular).frame(width: 170)

                Picker("Sebep", selection: $reasonFilter) {
                    Text("Tüm Sebepler").tag("Tümü")
                    ForEach(MissedOpportunity.reasons, id: \.self) { Text($0).tag($0) }
                }
                .controlSize(.regular).frame(width: 220)

                Toggle(isOn: $favoritesOnly) {
                    Label("Sadece A+ Yıldızlılar", systemImage: favoritesOnly ? "star.fill" : "star")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .toggleStyle(.button)
                .tint(Palette.amber)

                Spacer()

                Text("\(visibleCount) / \(totalCount) kayıt gösteriliyor")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Palette.muted)
            }
        }
    }

    // MARK: - Gallery Visual Grid

    private func galleryGrid(items: [MissedOpportunity]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 320, maximum: 460), spacing: 18)], spacing: 18) {
            ForEach(items) { item in
                opportunityCard(item)
            }
        }
    }

    private func opportunityCard(_ item: MissedOpportunity) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top Visual Chart Hero
            ZStack(alignment: .topLeading) {
                Button {
                    presentRootSheet?(.missedDetail(MissedDetailRoute(opportunityID: item.id)))
                } label: {
                    ZStack {
                        if let cover = item.images.first {
                            ScreenshotThumbnail(data: cover.thumbnailData, cacheKey: "missed-thumb-\(cover.id.uuidString)")
                                .frame(height: 205)
                                .frame(maxWidth: .infinity)
                            if !cover.annotations.isEmpty {
                                AnnotationLayer(annotations: cover.annotations)
                                    .frame(height: 205)
                            }
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "note.text").font(.system(size: 28, weight: .light)).foregroundStyle(Palette.muted)
                                Text("Yalnızca Metin Notu").font(.caption).foregroundStyle(Palette.muted)
                            }
                            .frame(maxWidth: .infinity, minHeight: 160, maxHeight: 205)
                            .background(Palette.canvas)
                        }
                    }
                    .clipped()
                }
                .buttonStyle(.plain)

                // Top Overlay Badges
                HStack(spacing: 6) {
                    Text(item.instrument)
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(Color.black.opacity(0.72), in: Capsule())

                    Badge(text: item.direction == "Long" ? "LONG" : "SHORT", color: item.direction == "Long" ? Palette.mint : Palette.red)

                    if let r = item.potentialR {
                        Text("+\(Format.number(r))R")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(Palette.amber)
                            .padding(.horizontal, 7).padding(.vertical, 3.5)
                            .background(Color.black.opacity(0.72), in: Capsule())
                            .overlay(Capsule().strokeBorder(Palette.amber.opacity(0.45), lineWidth: 0.8))
                    }

                    Spacer()

                    if item.images.count > 1 {
                        Label("\(item.images.count)", systemImage: "photo.stack")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7).padding(.vertical, 3.5)
                            .background(Color.black.opacity(0.72), in: Capsule())
                    }

                    Button {
                        do { try store.toggleMissedFavorite(item.id) } catch { store.report(error) }
                    } label: {
                        Image(systemName: item.favorite ? "star.fill" : "star")
                            .font(.system(size: 12.5))
                            .foregroundStyle(item.favorite ? Palette.amber : .white.opacity(0.85))
                            .frame(width: 28, height: 28)
                            .background(Color.black.opacity(0.68), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help("A+ Örnek Yıldızla")
                }
                .padding(10)
            }

            // Bottom Info + Notes + Actions
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Badge(text: item.reason, color: reasonColor(item.reason))
                    if !item.setupName.isEmpty {
                        Badge(text: item.setupName, color: Palette.blue)
                    }
                    Spacer()
                    Text("\(item.timeframe) · \(L10n.text(item.session))")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                }

                if !item.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(item.notes)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Palette.ink.opacity(0.92))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Not eklenmedi — detaydan not ekleyebilirsin.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(Palette.muted.opacity(0.75))
                        .italic()
                }

                Divider().overlay(Palette.line.opacity(0.6))

                HStack(spacing: 8) {
                    Text(Format.date(item.date, calendar: store.preferences.calendar, time: true))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Palette.muted)
                    Spacer()
                    Button {
                        presentRootSheet?(.missedDetail(MissedDetailRoute(opportunityID: item.id)))
                    } label: {
                        Label("İncele & Çiz", systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))

                    Button {
                        loadIntoComposer(item)
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    .help("Düzenle")

                    Button(role: .destructive) {
                        pendingDelete = item
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                    .help("Sil")
                }
            }
            .padding(14)
        }
        .background(Palette.panelGradient, in: RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(item.favorite ? Palette.amber.opacity(0.42) : Palette.line.opacity(0.88), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    // MARK: - Helpers & Actions

    private func kpiBlock(_ label: String, _ value: String, sub: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(EdgeType.eyebrow).tracking(1.0).foregroundStyle(Palette.muted)
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub).font(.system(size: 10)).foregroundStyle(Palette.muted).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var dividerLine: some View {
        Rectangle().fill(Palette.line.opacity(0.7)).frame(width: 1, height: 42)
    }

    private func reasonColor(_ reason: String) -> Color {
        switch reason {
        case "Tereddüt / Korku": return Palette.amber
        case "Geç Kaldım / Kaçırdım", "Ekran Başında Değildim": return Palette.cyan
        case "Kurallara Uymuyordu", "Günlük Limit Doldu": return Palette.mint
        case "Limit Dolmadı": return Palette.blue
        default: return Palette.muted
        }
    }

    private func dayHeaderTitle(_ day: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(day) { return "Bugün · \(Format.date(day, calendar: calendar))" }
        if calendar.isDateInYesterday(day) { return "Dün · \(Format.date(day, calendar: calendar))" }
        return Format.date(day, calendar: calendar)
    }

    private func pickImages() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            importURLs(panel.urls)
        }
    }

    private func pasteFromClipboard() {
        composerError = nil
        do {
            let pasted = try ScreenshotService.fromPasteboard(category: "Entry")
            if pasted.isEmpty {
                composerError = L10n.tr("Panoda görsel bulunamadı. Önce bir ekran görüntüsü veya grafik kopyalayın (⌘⇧⌃4 veya grafik uygulamanızdan görsel kopyalama).", en: "No image found on clipboard. Copy a screenshot or chart image first (⌘⇧⌃4 or Copy Image from your charting app).")
            } else {
                composerExpanded = true
                draftShots.append(contentsOf: pasted)
                saveToast = "\(pasted.count) görsel panodan eklendi."
            }
        } catch {
            composerError = error.localizedDescription
        }
    }

    private func handleDropProviders(_ providers: [NSItemProvider]) -> Bool {
        guard !providers.isEmpty else { return false }
        loadingDrop = true
        composerError = nil
        composerExpanded = true

        Task {
            var loaded: [ScreenshotDraft] = []
            var errors: [String] = []

            for provider in providers {
                if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                    if let url = await loadFileURL(from: provider) {
                        do {
                            loaded.append(try ScreenshotService.load(url, category: "Entry"))
                            continue
                        } catch {
                            errors.append(error.localizedDescription)
                            continue
                        }
                    }
                }
                for utType in [UTType.png, UTType.jpeg, UTType.tiff, UTType.image] {
                    if provider.hasItemConformingToTypeIdentifier(utType.identifier) {
                        if let data = await loadRawData(from: provider, type: utType) {
                            do {
                                loaded.append(try ScreenshotService.load(data: data, name: "Drop-\(Int(Date().timeIntervalSince1970))-\(loaded.count + 1).png", category: "Entry"))
                                break
                            } catch {
                                errors.append(error.localizedDescription)
                                break
                            }
                        }
                    }
                }
            }

            await MainActor.run {
                loadingDrop = false
                if !loaded.isEmpty {
                    draftShots.append(contentsOf: loaded)
                    saveToast = "\(loaded.count) görsel sürükle-bırak ile yüklendi."
                }
                if !errors.isEmpty {
                    composerError = errors.joined(separator: " · ")
                }
            }
        }
        return true
    }

    private func loadFileURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { cont in
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    cont.resume(returning: url)
                } else if let url = item as? URL {
                    cont.resume(returning: url)
                } else {
                    cont.resume(returning: nil)
                }
            }
        }
    }

    private func loadRawData(from provider: NSItemProvider, type: UTType) async -> Data? {
        await withCheckedContinuation { cont in
            provider.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                cont.resume(returning: data)
            }
        }
    }

    private func importURLs(_ urls: [URL]) {
        loadingDrop = true
        composerError = nil
        Task {
            var loaded: [ScreenshotDraft] = []
            var errors: [String] = []
            for url in urls {
                do { loaded.append(try ScreenshotService.load(url, category: "Entry")) }
                catch { errors.append(error.localizedDescription) }
            }
            await MainActor.run {
                loadingDrop = false
                draftShots.append(contentsOf: loaded)
                if !errors.isEmpty { composerError = errors.joined(separator: "\n") }
            }
        }
    }

    private func saveComposerEntry() {
        FirstResponder.commitEdits()
        composerError = nil
        guard !draftShots.isEmpty || !draftNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            composerError = "Kaydetmek için en az bir grafik görseli bırakın veya not yazın."
            return
        }
        let refs = draftShots.map {
            MissedMediaRef(id: $0.id, name: $0.name, category: $0.category, thumbnailData: $0.thumbnailData, annotations: $0.annotations)
        }
        var blobs: [UUID: Data] = [:]
        for shot in draftShots { blobs[shot.id] = shot.imageData }

        let opp = MissedOpportunity(
            id: editingID ?? UUID(),
            date: draftDate,
            instrument: draftInstrument,
            direction: draftDirection,
            session: draftSession,
            timeframe: draftTimeframe,
            setupName: draftSetup,
            potentialR: draftPotentialR,
            reason: draftReason,
            notes: draftNotes.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: [],
            favorite: draftFavorite,
            images: refs
        )
        do {
            try store.saveMissedOpportunity(opp, fullImages: blobs)
            let wasEdit = editingID != nil
            resetComposer()
            saveToast = wasEdit ? "Fırsat kaydı güncellendi." : "Alınmayan işlem galeriye kaydedildi."
            EdgeHaptics.tick()
        } catch {
            composerError = error.localizedDescription
        }
    }

    private func loadIntoComposer(_ item: MissedOpportunity) {
        editingID = item.id
        draftDate = item.date
        draftInstrument = item.instrument
        draftDirection = item.direction
        draftSession = item.session
        draftTimeframe = item.timeframe
        draftSetup = item.setupName
        draftPotentialR = item.potentialR
        draftReason = item.reason
        draftNotes = item.notes
        draftFavorite = item.favorite
        draftShots = item.images.map { ref in
            ScreenshotDraft(
                id: ref.id,
                name: ref.name,
                category: ref.category,
                imageData: store.missedImageData(for: ref.id, fallbackThumbnail: ref.thumbnailData),
                thumbnailData: ref.thumbnailData,
                annotations: ref.annotations
            )
        }
        composerExpanded = true
        composerError = nil
        saveToast = "Düzenleme modu açıldı."
    }

    private func resetComposer() {
        editingID = nil
        draftDate = Date()
        draftPotentialR = nil
        draftNotes = ""
        draftFavorite = false
        draftShots = []
        composerError = nil
        saveToast = nil
    }
}

// MARK: - Full-Screen Lightbox, Annotation & Live Notes Detail Sheet

struct MissedOpportunityDetailSheet: View {
    @Environment(JournalStore.self) private var store
    @Environment(\.presentRootSheet) private var presentRootSheet
    @Environment(\.dismiss) private var dismiss

    @State private var currentID: UUID
    @State private var activeImageIndex = 0
    @State private var notes = ""
    @State private var reason = ""
    @State private var potentialR: Double? = nil
    @State private var favorite = false
    @State private var savedBanner = false

    init(opportunityID: UUID) {
        _currentID = State(initialValue: opportunityID)
    }

    private var ordered: [MissedOpportunity] {
        store.workspace.missedOpportunities.sorted { $0.date > $1.date }
    }

    private var currentIndex: Int? {
        ordered.firstIndex(where: { $0.id == currentID })
    }

    private var currentItem: MissedOpportunity? {
        ordered.first(where: { $0.id == currentID })
    }

    var body: some View {
        VStack(spacing: 0) {
            if let item = currentItem {
                // Header Bar
                HStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Text(item.instrument)
                            .font(.system(size: 16, weight: .bold))
                        Badge(text: item.direction == "Long" ? "LONG" : "SHORT", color: item.direction == "Long" ? Palette.mint : Palette.red)
                        Badge(text: item.timeframe, color: Palette.blue)
                        Badge(text: L10n.text(item.session), color: Palette.cyan)
                        Text(Format.date(item.date, calendar: store.preferences.calendar, time: true))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Palette.muted)
                    }
                    Spacer()

                    // Gallery Prev / Next arrows
                    if let idx = currentIndex, ordered.count > 1 {
                        HStack(spacing: 6) {
                            Button {
                                navigate(to: idx - 1)
                            } label: { Image(systemName: "chevron.left") }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            .disabled(idx <= 0)

                            Text("\(idx + 1) / \(ordered.count)")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(Palette.muted)

                            Button {
                                navigate(to: idx + 1)
                            } label: { Image(systemName: "chevron.right") }
                            .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))
                            .disabled(idx >= ordered.count - 1)
                        }
                    }

                    Button {
                        favorite.toggle()
                        persistChanges(for: item)
                    } label: {
                        Image(systemName: favorite ? "star.fill" : "star")
                            .foregroundStyle(favorite ? Palette.amber : Palette.muted)
                    }
                    .buttonStyle(EdgeButtonStyle(prominent: false, compact: true))

                    Button("Kapat") { dismiss() }
                        .buttonStyle(EdgeButtonStyle(prominent: false))
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.horizontal, 22).padding(.vertical, 16)
                .background(Palette.panel)

                Divider().overlay(Palette.line)

                // Large Visual Chart Stage + Editable Notes Below
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if !item.images.isEmpty {
                            let safeIndex = min(activeImageIndex, item.images.count - 1)
                            let ref = item.images[safeIndex]
                            let fullData = store.missedImageData(for: ref.id, fallbackThumbnail: ref.thumbnailData)

                            ZStack(alignment: .bottomTrailing) {
                                ZStack {
                                    if let nsImg = ImageCache.shared.image(for: fullData, key: "missed-full-\(ref.id.uuidString)") {
                                        Image(nsImage: nsImg)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(maxWidth: .infinity, maxHeight: 470)
                                    }
                                    AnnotationLayer(annotations: ref.annotations)
                                        .allowsHitTesting(false)
                                }
                                .frame(maxWidth: .infinity, minHeight: 320, maxHeight: 470)
                                .background(Palette.canvas, in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Palette.line))
                                .clipShape(RoundedRectangle(cornerRadius: 14))

                                Button {
                                    let shot = ScreenshotDraft(
                                        id: ref.id, name: ref.name, category: ref.category,
                                        imageData: fullData, thumbnailData: ref.thumbnailData, annotations: ref.annotations
                                    )
                                    let targetID = currentID
                                    presentRootSheet?(.screenshotViewer(ScreenshotViewerRoute(shot: shot) { updated in
                                        do { try store.updateMissedImage(targetID, updatedShot: updated) } catch { store.report(error) }
                                    }))
                                } label: {
                                    Label("Tam Ekran Çiz & İşaretle", systemImage: "pencil.tip.crop.circle")
                                }
                                .buttonStyle(EdgeButtonStyle(prominent: true, compact: true))
                                .padding(14)
                            }

                            if item.images.count > 1 {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 10) {
                                        ForEach(Array(item.images.enumerated()), id: \.element.id) { i, thumb in
                                            Button {
                                                activeImageIndex = i
                                            } label: {
                                                ScreenshotThumbnail(data: thumb.thumbnailData, cacheKey: "missed-thumb-\(thumb.id.uuidString)")
                                                    .frame(width: 110, height: 68)
                                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                                    .overlay(
                                                        RoundedRectangle(cornerRadius: 8)
                                                            .strokeBorder(i == safeIndex ? Palette.mint : Palette.line, lineWidth: i == safeIndex ? 2 : 1)
                                                    )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }

                        // Metadata & Live Notes Editor right underneath the chart
                        Panel(title: "NOTLAR & FIRSAT DEĞERLENDİRMESİ", accent: Palette.mint) {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(spacing: 14) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("NEDEN ALMADIM?").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                                        Picker("", selection: $reason) {
                                            ForEach(MissedOpportunity.reasons, id: \.self) { Text($0).tag($0) }
                                        }
                                        .labelsHidden().frame(width: 220)
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("POTANSİYEL R").font(EdgeType.eyebrow).foregroundStyle(Palette.muted)
                                        LiveOptionalDoubleTextField("Örn: 2.5", value: $potentialR)
                                            .textFieldStyle(EdgeTextFieldStyle())
                                            .frame(width: 100)
                                    }
                                    Spacer()
                                    if savedBanner {
                                        Label("Kaydedildi", systemImage: "checkmark.circle.fill")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(Palette.mint)
                                    }
                                    Button {
                                        persistChanges(for: item)
                                    } label: {
                                        Label("Notları Kaydet", systemImage: "checkmark")
                                    }
                                    .buttonStyle(EdgeButtonStyle())
                                }

                                TextEditor(text: $notes)
                                    .font(.system(size: 13.5))
                                    .scrollContentBackground(.hidden)
                                    .padding(10)
                                    .frame(minHeight: 110)
                                    .background(Palette.field, in: RoundedRectangle(cornerRadius: 11))
                                    .overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(Palette.line))
                            }
                        }
                    }
                    .padding(22)
                }
                .background(Palette.canvas.opacity(0.6))
            } else {
                EmptyJournal(title: "Kayıt Bulunamadı", subtitle: "Bu kayıt silinmiş olabilir.")
                    .padding(40)
            }
        }
        .frame(width: sheetSize.width, height: sheetSize.height)
        .background(Palette.panel)
        .foregroundStyle(Palette.ink)
        .tint(Palette.mint)
        .onAppear { syncFields() }
        .onChange(of: currentID) { _, _ in
            activeImageIndex = 0
            savedBanner = false
            syncFields()
        }
    }

    private var sheetSize: CGSize {
        let visible = (NSApp.keyWindow?.screen ?? NSScreen.main)?.visibleFrame.size ?? CGSize(width: 1280, height: 900)
        return CGSize(width: min(1080, max(820, visible.width - 110)), height: min(860, max(620, visible.height - 80)))
    }

    private func syncFields() {
        guard let item = currentItem else { return }
        notes = item.notes
        reason = item.reason
        potentialR = item.potentialR
        favorite = item.favorite
    }

    private func navigate(to index: Int) {
        guard ordered.indices.contains(index) else { return }
        currentID = ordered[index].id
    }

    private func persistChanges(for item: MissedOpportunity) {
        FirstResponder.commitEdits()
        var updated = item
        updated.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.reason = reason
        updated.potentialR = potentialR
        updated.favorite = favorite
        do {
            try store.saveMissedOpportunity(updated, fullImages: [:])
            savedBanner = true
            EdgeHaptics.tick()
        } catch {
            store.report(error)
        }
    }
}
