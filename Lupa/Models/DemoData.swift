import AppKit
import UniformTypeIdentifiers

/// Made-up data for `--demo` / `--demo-map` (the website's screenshots): a disk and
/// folder tree for the Map, Cleanup findings, and the Overview's readings.
/// Every name, size and date is invented; building it never touches the file
/// system, and the paths it forms don't exist on a real Mac.
enum DemoData {
    /// A ~494 GB startup disk, about 65% used, with ~9 GB purgeable.
    static let volume = Volume(
        url: URL(fileURLWithPath: "/", isDirectory: true), name: "Studio HD",
        totalCapacity: 494_200_000_000, availableCapacity: 162_150_000_000,
        availableForImportantUsage: 171_400_000_000,
        isInternal: true, isRemovable: false, isEjectable: false, isReadOnly: false, isRootVolume: true)

    /// Where the Map opens: the made-up home folder (the disk root is mostly one big "Users" tile).
    static let startPath = "/Users/alex"

    /// Shown as the scan time on the "Mapped by Legroom" card.
    static let scanDuration: TimeInterval = 41.7

    /// File type icons only (never the real file's icon), so nothing is looked up on disk.
    static func icon(for node: FileNode) -> NSImage {
        let type: UTType
        if node.path == "/" { type = .volume }
        else if node.category == .application { type = .applicationBundle }
        else if node.category == .bundle { type = .bundle }
        else if node.isDirectory { type = .folder }
        else { type = UTType(filenameExtension: (node.name as NSString).pathExtension) ?? .data }
        return NSWorkspace.shared.icon(for: type)
    }

    private indirect enum Item {
        /// name, gigabytes, days since modified
        case file(String, Double, Int)
        /// name, contents, files not listed one by one (only add to the item count)
        case folder(String, [Item], Int)
    }

    /// The whole tree, rooted at "/" and sorted like a finished scan. Names a person
    /// would have typed themselves come in Portuguese when `portuguese` is true.
    static func tree(portuguese: Bool = false, now: Date = Date()) -> FileNode {
        func t(_ en: String, _ pt: String) -> String { portuguese ? pt : en }
        func f(_ name: String, _ gb: Double, _ days: Int) -> Item { .file(name, gb, days) }
        func d(_ name: String, _ items: [Item], extra: Int = 0) -> Item { .folder(name, items, extra) }
        /// An app bundle: Contents with the executable, libraries and resources.
        func app(_ name: String, _ gb: Double, _ days: Int, extra: Int = 1_800) -> Item {
            let exec = (name as NSString).deletingPathExtension
            return d(name, [d("Contents", [
                d("MacOS", [f(exec, gb * 0.07, days)]),
                d("Frameworks", [f("Engine.dylib", gb * 0.29, days), f("Media.dylib", gb * 0.17, days),
                                 f("Interface.dylib", gb * 0.12, days)], extra: extra / 4),
                d("Resources", [f("Assets.car", gb * 0.21, days), f("Templates.zip", gb * 0.1, days),
                                f("Guide.pdf", gb * 0.04, days)], extra: extra),
                f("Info.plist", 0.000004, days),
            ])])
        }
        /// `count` photos of `gb` in total, numbered from `first`.
        func photos(_ first: Int, _ count: Int, _ gb: Double, _ days: Int) -> [Item] {
            (0..<count).map { f("IMG_\(first + $0).heic", gb / Double(count) * (0.8 + Double($0 % 3) * 0.2), days + $0) }
        }

        let home = d("alex", [
            d(t("Videos 2025", "Vídeos 2025"), [
                f(t("Trip to the Coast.mov", "Viagem ao Litoral.mov"), 11.2, 140),
                f(t("Family Reunion.mov", "Encontro da Família.mov"), 7.6, 200),
                d(t("Drone Footage", "Imagens de Drone"), [
                    f("Clip 001.mp4", 3.2, 150), f("Clip 002.mp4", 2.7, 150), f("Clip 003.mp4", 4.1, 149),
                    f("Clip 004.mp4", 1.9, 149), f(t("Sunset.mp4", "Pôr do Sol.mp4"), 2.4, 148),
                ]),
                f(t("Wedding Edit Final.mp4", "Casamento Edição Final.mp4"), 9.8, 61),
                d(t("Exports", "Exportados"), [
                    f("Teaser 4K.mp4", 3.6, 20), f("Teaser 1080p.mp4", 1.1, 20),
                    d(t("Thumbnails", "Miniaturas"), [f("cover.jpg", 0.004, 20), f("frame-01.jpg", 0.003, 21)], extra: 140),
                ]),
                d(t("Raw Audio", "Áudio Bruto"), [
                    f(t("Interview 1.wav", "Entrevista 1.wav"), 2.2, 75), f(t("Interview 2.wav", "Entrevista 2.wav"), 1.9, 74),
                    f(t("Ambience.wav", "Ambiente.wav"), 0.8, 74),
                ]),
                f(t("Birthday.mov", "Aniversário.mov"), 3.9, 300),
            ]),
            d(t("Projects", "Projetos"), [
                d(t("Data Notebooks", "Análise de Dados"), [
                    f("model-weights.bin", 5.2, 9), f("dataset-2025.csv", 6.8, 33), f("analysis.ipynb", 0.02, 3),
                    d(t("charts", "graficos"), [f("trend.png", 0.002, 3), f("summary.png", 0.001, 4)], extra: 90),
                ], extra: 1_200),
                d(t("Mobile App", "App Mobile"), [
                    d(t("Build Cache", "Cache de Build"), [f("Debug.zip", 3.8, 1), f("Release.zip", 2.4, 6)], extra: 48_000),
                    d("Source", [f("App.swift", 0.00004, 1), f("Assets.zip", 1.2, 12)], extra: 2_300),
                    d("Screenshots", [f("home.png", 0.002, 14), f("settings.png", 0.002, 14)], extra: 60),
                ]),
                d(t("Website Redesign", "Novo Site"), [
                    d("assets", [f("hero-video.mp4", 1.4, 25), f("photos.zip", 2.1, 26)], extra: 600),
                    d("build", [f("site.zip", 0.6, 4), f("index.html", 0.00002, 4)], extra: 1_900),
                    f("Mockups.pdf", 0.35, 30),
                ], extra: 41_000),
                d(t("Brand Refresh", "Nova Identidade"), [
                    f(t("Logo Concepts.pdf", "Conceitos de Logo.pdf"), 0.4, 90),
                    f(t("Presentation.pdf", "Apresentação.pdf"), 0.6, 88),
                    d(t("Photo Shoot", "Ensaio Fotográfico"), photos(4100, 6, 0.3, 95), extra: 220),
                ]),
                d(t("Thesis", "TCC"), [
                    f(t("Thesis Draft.pdf", "Rascunho do TCC.pdf"), 0.08, 2),
                    d(t("References", "Referências"), [f("paper-01.pdf", 0.012, 120), f("paper-02.pdf", 0.009, 118)], extra: 64),
                ]),
            ]),
            d(t("Photo Archive", "Arquivo de Fotos"), [
                d("2025", [
                    d(t("Vacation", "Férias"), photos(9120, 6, 5.6, 160), extra: 1_400),
                    d(t("Weekends", "Fins de Semana"), photos(9480, 5, 4.6, 40), extra: 900),
                    d(t("Pets", "Bichos"), photos(9710, 4, 3.6, 12), extra: 610),
                ]),
                d("2024", [
                    d(t("Vacation", "Férias"), photos(6230, 6, 6.8, 520), extra: 1_200),
                    d(t("Birthdays", "Aniversários"), photos(6610, 4, 3.9, 430), extra: 700),
                    d(t("Weekends", "Fins de Semana"), photos(6890, 5, 4.5, 400), extra: 820),
                ]),
                d("2023", [
                    d(t("Wedding", "Casamento"), photos(3010, 6, 5.4, 880), extra: 1_500),
                    d(t("Weekends", "Fins de Semana"), photos(3400, 5, 4.4, 820), extra: 760),
                ]),
            ]),
            d("Library", [
                d("Application Support", [
                    d("Game Launcher", [
                        d(t("Racing Game", "Jogo de Corrida"), [f("data.pak", 5.1, 18), f("textures.pak", 1.6, 18)], extra: 3_100),
                        d(t("Space Strategy", "Estratégia Espacial"), [f("data.pak", 5.8, 44), f("music.pak", 1.1, 44)], extra: 2_200),
                        d(t("Puzzle Adventure", "Aventura de Quebra-Cabeça"), [f("data.pak", 3.4, 70)], extra: 900),
                    ]),
                    d("Music Maker", [d("Instruments", [f("Grand Piano.zip", 2.2, 200), f("Strings.zip", 1.9, 200)], extra: 1_100)]),
                    d("Code Editor", [d("extensions", [f("languages.zip", 0.6, 5), f("themes.zip", 0.3, 5)], extra: 9_800)]),
                ]),
                d("Caches", [
                    d("Dev Studio", [f("index.db", 2.1, 1), f("previews.db", 1.2, 1)], extra: 31_000),
                    d("Photo Studio", [f("thumbnails.db", 2.6, 2)], extra: 12_000),
                    d("Web Browser", [f("cache.db", 1.9, 0)], extra: 22_000),
                ]),
                d("Containers", [
                    d("Mail Client", [f("messages.db", 2.8, 0)], extra: 64_000),
                    d("Team Chat", [f("media.db", 1.2, 0)], extra: 8_200),
                ]),
            ]),
            d(t("Virtual Machines", "Máquinas Virtuais"), [
                f(t("Test Machine.img", "Máquina de Testes.img"), 14.5, 22), f("Snapshot 1.img", 1.6, 60),
            ]),
            d("Music", [
                d(t("Sample Library", "Biblioteca de Samples"), [f("Drums.zip", 4.2, 180), f("Synths.zip", 3.1, 170), f("Strings.zip", 2.9, 175)]),
                d(t("Recordings", "Gravações"), [f("Session 1.wav", 2.1, 64), f("Session 2.wav", 2.3, 57), f("Session 3.wav", 1.8, 50)]),
                d(t("Podcast Episodes", "Episódios do Podcast"), (1...8).map { f("Ep \(String(format: "%02d", $0)).mp3", 0.12, 7 * (9 - $0)) }),
                f(t("Mixes.zip", "Mixagens.zip"), 1.2, 30),
            ]),
            d("Downloads", [
                f("raw-data.zip", 4.6, 95), f("Photo Studio Installer.dmg", 2.9, 210), f("Server Image.iso", 2.3, 260),
                d(t("Course Videos", "Vídeos do Curso"), (1...5).map { f(t("Lesson 0\($0).mp4", "Aula 0\($0).mp4"), 0.9, 120 + $0) }),
                f(t("Screen Recording.mov", "Gravação de Tela.mov"), 1.7, 8),
                f("Manual.pdf", 0.02, 40),
            ]),
            d("Documents", [
                f(t("Old Backup.zip", "Backup Antigo.zip"), 2.8, 400),
                d(t("Scans", "Digitalizações"), [f("scan-001.pdf", 0.6, 100), f("scan-002.pdf", 0.8, 98)], extra: 300),
                d(t("Invoices", "Notas Fiscais"), [f("2025-11.pdf", 0.0003, 20), f("2025-10.pdf", 0.0003, 50)], extra: 180),
                d(t("Contracts", "Contratos"), [f(t("Studio Lease.pdf", "Aluguel do Estúdio.pdf"), 0.002, 300)], extra: 40),
                f(t("Budget 2026.xlsx", "Orçamento 2026.xlsx"), 0.0002, 6),
            ]),
            d("Desktop", [
                d(t("Screenshots", "Capturas de Tela"), [f("Shot 1.png", 0.003, 2), f("Shot 2.png", 0.003, 2)], extra: 210),
                f(t("Draft.mov", "Rascunho.mov"), 1.3, 3), f(t("Notes.txt", "Notas.txt"), 0.00001, 1),
            ]),
            d(".cache", [f("pip.db", 0.7, 10), f("models.db", 0.4, 15)], extra: 12_000),
            f(t("Old Mac Backup.dmg", "Backup do Mac Antigo.dmg"), 7.4, 520),
            f(t("Archive 2019.zip", "Arquivo 2019.zip"), 5.2, 700),
            f(t("Conference Talk.mov", "Palestra.mov"), 3.8, 35),
        ])

        let root = build(d("/", [
            d("Users", [home, d("Shared", [f("Shared Library.zip", 1.4, 500)])]),
            d("Applications", [
                app("Dev Studio.app", 14.6, 9, extra: 182_000), app("Video Cutter Pro.app", 6.3, 30), app("Photo Studio.app", 4.8, 12),
                app("Music Maker.app", 3.4, 45), app("3D Sculpt.app", 2.9, 90), app("Audio Mixer.app", 2.2, 60),
                app("Vector Draw.app", 1.9, 33), app("Office Writer.app", 1.6, 21), app("Spreadsheet.app", 1.4, 21),
                app("Code Editor.app", 1.2, 2), app("Presenter.app", 1.1, 21), app("Game Launcher.app", 0.9, 5),
                app("Design Board.app", 0.85, 14), app("Web Browser.app", 0.72, 1), app("Team Chat.app", 0.53, 3),
                app("Cloud Drive.app", 0.42, 7), app("Mail Client.app", 0.31, 4), app("Password Vault.app", 0.26, 11),
                app("Screen Recorder.app", 0.18, 40), app("Notes Plus.app", 0.12, 8), app("Weather Pro.app", 0.09, 16),
                d("Utilities", [app("Disk Tools.app", 0.04, 120), app("Archive Expander.app", 0.03, 200), app("Color Picker.app", 0.02, 300)]),
            ]),
            d("Library", [
                d("Audio", [d("Instrument Library", [f("Orchestra.zip", 4.6, 365), f("Choir.zip", 3.2, 365)], extra: 6_400)]),
                d("Application Support", [f("shared-data.db", 2.2, 3), f("licenses.db", 0.9, 30)], extra: 18_000),
                d("Developer", [f("Toolchain.zip", 2.3, 40)], extra: 24_000),
                d("Caches", [f("system-cache.db", 1.2, 0)], extra: 5_200),
                d("Fonts", [f("Display Sans.otf", 0.0004, 600), f("Text Serif.otf", 0.0003, 600)], extra: 310),
            ]),
            d("System", [d("Library", [
                d("Frameworks", [f("Graphics.dylib", 3.1, 40), f("Media.dylib", 2.2, 40), f("Network.dylib", 0.9, 40)], extra: 160_000),
                d("Speech", [f("Voices.pak", 3.1, 40)], extra: 2_400),
                d("Fonts", [f("System Sans.ttf", 0.02, 40)], extra: 1_100),
                d("Extensions", [f("drivers.pak", 1.4, 40)], extra: 9_800),
                d("Caches", [f("dyld.cache", 3.4, 2)], extra: 600),
            ], extra: 240_000)]),
            d("private", [d("var", [
                d("vm", [f("sleepimage", 4.3, 1), f("swapfile0", 2.1, 0), f("swapfile1", 2.1, 0)]),
                d("folders", [f("cache.db", 1.6, 0)], extra: 68_000),
            ], extra: 9_000)]),
        ]), parent: nil, now: now)
        root.sortChildrenRecursively()
        return root
    }

    private static func build(_ item: Item, parent: FileNode?, now: Date) -> FileNode {
        switch item {
        case let .file(name, gb, days):
            let bytes = Int64(gb * 1_000_000_000)
            return FileNode(name: name, isDirectory: false, isHidden: name.hasPrefix("."),
                            allocatedSize: bytes, logicalSize: bytes - bytes / 50, fileCount: 1,
                            modified: now.addingTimeInterval(-Double(days) * 86_400 - 18_000),
                            accessed: now.addingTimeInterval(-Double(days / 2) * 86_400 - 7_200), parent: parent)
        case let .folder(name, items, extra):
            let node = FileNode(name: name, isDirectory: true, isHidden: name.hasPrefix("."), parent: parent)
            node.children = items.map { build($0, parent: node, now: now) }
            node.allocatedSize = node.children.reduce(0) { $0 + $1.allocatedSize }
            node.logicalSize = node.children.reduce(0) { $0 + $1.logicalSize }
            node.fileCount = node.children.reduce(extra) { $0 + $1.fileCount }
            node.modified = node.children.compactMap(\.modified).max()
            node.accessed = node.children.compactMap(\.accessed).max()
            return node
        }
    }
}

// MARK: - Cleanup

extension DemoData {
    /// Shown as the Cleanup scan time ("scanned in 3.4 s").
    static let cleanupDuration: TimeInterval = 3.4

    /// What a Cleanup scan of the made-up home folder finds: one parentless root per
    /// scanned folder, named by its full path (like `GoalResult.roots`), all under
    /// /Users/alex. Sizes and ages are chosen so the conservative suggestion picks
    /// some items in each safe group and leaves the recent and review ones alone.
    static func cleanupRoots(portuguese: Bool = false, now: Date = Date()) -> [FileNode] {
        func t(_ en: String, _ pt: String) -> String { portuguese ? pt : en }
        func f(_ name: String, _ gb: Double, _ days: Int) -> Item { .file(name, gb, days) }
        func d(_ name: String, _ items: [Item], extra: Int = 0) -> Item { .folder(name, items, extra) }
        /// An app's cache folder: a database and loose files, all last changed `days` ago.
        func cache(_ name: String, _ gb: Double, _ days: Int, extra: Int = 400) -> Item {
            d(name, [f("Cache.db", gb * 0.62, days), f("fsCachedData", gb * 0.38, days)], extra: extra)
        }
        let h = startPath
        let roots: [Item] = [
            d("\(h)/.Trash", [
                f(t("Old Project.zip", "Projeto Antigo.zip"), 1.6, 5),
                f(t("Screen Recording 2.mov", "Gravação de Tela 2.mov"), 0.7, 3),
                f(t("Untitled Poster.psd", "Cartaz sem Título.psd"), 0.18, 4),
            ]),
            d("\(h)/Library/Caches", [
                cache("Dev Studio", 3.3, 1, extra: 31_000), cache("Photo Studio", 2.6, 21, extra: 12_000),
                cache("Web Browser", 1.9, 0, extra: 22_000), cache("Video Cutter Pro", 1.4, 48),
                cache("Music Maker", 0.86, 33), cache("Team Chat", 0.54, 12), cache("Game Launcher", 0.41, 9),
                cache("Mail Client", 0.22, 3), cache("Design Board", 0.12, 64), cache("Weather Pro", 0.0004, 90, extra: 3),
            ]),
            d("\(h)/Library/Logs", [
                d("Photo Studio", [f("render.log", 0.34, 30)], extra: 40), d("Dev Studio", [f("build.log", 0.21, 15)], extra: 22),
                d("DiagnosticReports", [f("Photo Studio-2026-12.ips", 0.12, 2)], extra: 18), d("Web Browser", [f("net.log", 0.045, 9)]),
            ]),
            d("\(h)/Library/Developer/Xcode/DerivedData", [
                d("MobileApp-bxqhzlcdekfgra", [f("Build.zip", 6.8, 3)], extra: 48_000),
                d("WeatherWidget-aofkdjeuqpwnzr", [f("Build.zip", 3.1, 45)], extra: 21_000),
                d("Recipes-cwmrtfhkzuyjvb", [f("Build.zip", 2.4, 90)], extra: 17_000),
                d("ModuleCache.noindex", [f("Modules.zip", 1.7, 1)], extra: 9_000),
                d("PhotoFilters-dgyhqjxrkmtnwe", [f("Build.zip", 1.2, 20)], extra: 8_000),
            ]),
            d("\(h)/Library/Developer/Xcode/Archives", [
                d("2026-11-20", [f("Mobile App 2.4.xcarchive.zip", 1.4, 25)], extra: 900),
                d("2026-09-02", [f("Mobile App 2.3.xcarchive.zip", 1.1, 104)], extra: 850),
                d("2026-05-14", [f("Weather Widget 1.0.xcarchive.zip", 0.9, 215)], extra: 600),
            ]),
            d("\(h)/Library/Developer/Xcode/iOS DeviceSupport", [
                d("iPhone17,3 26.1 (23B5073a)", [f("Symbols.zip", 5.2, 30)], extra: 3_000),
                d("iPhone16,2 18.6 (22G5054d)", [f("Symbols.zip", 4.8, 140)], extra: 2_900),
                d("iPhone15,4 17.5 (21F5048f)", [f("Symbols.zip", 4.3, 400)], extra: 2_700),
            ]),
            d("\(h)/Library/Developer/CoreSimulator/Devices", [
                d("1F6C2A8E-5B3D-4E7A-9C21-7D8E0A4B6F13", [f("data.img", 6.1, 6)], extra: 14_000),
                d("8A2E4C6B-1D3F-4A5B-8E7C-2F9D0B1A3C57", [f("data.img", 4.2, 38)], extra: 9_000),
                d("C3B5D7E9-2A4C-4F6E-B8D1-5E7A9C1B3D24", [f("data.img", 2.1, 120)], extra: 5_000),
            ]),
            d("\(h)/Library/Application Support/MobileSync/Backup", [
                d("00008110-001A2B3C4D5E801E", [f("Manifest.db", 0.2, 200), f("Data.zip", 18.4, 200)], extra: 160_000),
                d("00008030-000F1E2D3C4B5A69", [f("Manifest.db", 0.1, 420), f("Data.zip", 9.1, 420)], extra: 90_000),
            ]),
            d("\(h)/.npm/_cacache", [f("index-v5.db", 0.3, 45), f("content-v2.db", 1.8, 46)], extra: 38_000),
            d("\(h)/.gradle/caches", [f("modules-2.db", 2.6, 60), f("transforms-4.db", 0.8, 61)], extra: 52_000),
            // the same folder the Map shows in the home folder
            d("\(h)/.cache", [f("pip.db", 0.7, 10), f("models.db", 0.4, 15)], extra: 12_000),
        ]
        return roots.map { r in
            let node = build(r, parent: nil, now: now)
            node.sortChildrenRecursively()
            return node
        }
    }

    /// The Cleanup groups for these roots: the rules' "~" is the made-up home folder,
    /// and no app counts as open (so the suggestion never depends on this Mac).
    static func cleanupGroups(_ roots: [FileNode], rules: [CleanupRule] = CleanupRule.all, now: Date = Date()) -> [CleanupGroup] {
        roots.cleanupGroups(rules: rules, home: startPath, running: [], now: now)
    }
}

// MARK: - Overview

extension DemoData {
    /// 16 GB of memory, about two thirds in use ("Normal memory use").
    static let memory = MemorySnapshot(total: 17_179_869_184, used: 11_274_289_152, wired: 2_684_354_560,
                                       compressed: 1_395_864_371, inactive: 3_328_599_654, free: 2_576_980_378)
    static let swap = SwapUsage(used: 268_435_456, total: 1_073_741_824)

    /// What the processor card and its details say about the chip.
    static let chipName = "Apple M3 Pro"
    static let coreCount = 12
    static let uptime: TimeInterval = 3 * 86_400 + 7 * 3_600 + 12 * 60

    /// The latest CPU reading ("CPU busy"), at the end of a minute and a half of history.
    static let cpu = CPUSample(user: 0.29, system: 0.12)
    static let cpuHistory: [CPUSample] = (0..<(CPUMonitor.historyLength - 1)).map { i in
        let x = Double(i)
        let burst = (34...41).contains(i) ? 0.2 : 0
        return CPUSample(user: 0.2 + 0.06 * sin(x / 4) + 0.03 * sin(x / 1.6) + burst, system: 0.08 + 0.02 * cos(x / 3))
    } + [cpu]

    static let thermal = ThermalReading(chip: 51.6, chipMax: 63.2, battery: 31.4, ssd: 37.8, state: .nominal)

    /// Open apps and system processes, made up. `demo` rows show a generic icon and their
    /// Quit button does nothing, so they can never touch a real process.
    private static let processes: [(name: String, cpu: Double, gb: Double, isApp: Bool)] = [
        ("Photo Studio", 38.4, 3.4, true), ("Web Browser", 12.6, 2.2, true), ("WindowServer", 7.9, 0.48, false),
        ("Dev Studio", 5.1, 1.7, true), ("Music Maker", 3.2, 0.9, true), ("Team Chat", 2.4, 0.62, true),
        ("kernel_task", 2.1, 0.03, false), ("Mail Client", 0.8, 0.41, true),
    ]
    static func topProcesses(byCPU: Bool, limit: Int = 6) -> [ProcessInfoRow] {
        let rows = processes.enumerated().map { i, p in
            ProcessInfoRow(pid: Int32(90_001 + i), name: p.name, cpu: p.cpu, memory: Int64(p.gb * 1_073_741_824), isApp: p.isApp, demo: true)
        }
        return Array(rows.sorted { byCPU ? $0.cpu > $1.cpu : $0.memory > $1.memory }.prefix(limit))
    }

    /// A made-up Wi‑Fi network with a fast link.
    static var wifi: WiFiInfo {
        WiFiInfo(interface: "en0", ssid: "Studio 5G", rssi: -54, transmitRateMbps: 1_201,
                 security: String(localized: "WPA3 Personal"), channel: 149)
    }
    static let net = NetworkSample(downBytesPerSec: 3_400_000, upBytesPerSec: 420_000)
    static let netHistory: [NetworkSample] = (0..<(NetworkMonitor.historyLength - 1)).map { i in
        let x = Double(i)
        let download = (18...26).contains(i) ? 9_800_000.0 : 0
        return NetworkSample(downBytesPerSec: 1_200_000 + 900_000 * (1 + sin(x / 2.5)) + download,
                             upBytesPerSec: 180_000 + 120_000 * (1 + cos(x / 3.2)))
    } + [net]
    static let netTotals = NetTotals(received: 18_700_000_000, sent: 2_350_000_000)

    /// "Freed by Legroom": a few months of use.
    static let freedBytes: Int64 = 38_420_000_000
    static let freedItems = 1_276
    static func lastFreed(now: Date = Date()) -> Date { now.addingTimeInterval(-2 * 86_400 - 3 * 3_600) }
}
