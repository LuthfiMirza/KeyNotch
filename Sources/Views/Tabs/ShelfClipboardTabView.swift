import SwiftUI
import UniformTypeIdentifiers

public struct ShelfClipboardTabView: View {
    @ObservedObject var clipboard = ClipboardService.shared
    @ObservedObject var transfer = DownloadTransferService.shared
    @ObservedObject var shelf = FileShelfService.shared
    @ObservedObject var devTools = DevToolsService.shared
    @State private var subTab: Int = 0 // 0 = Files, 1 = Clipboard, 2 = Queue, 3 = Dev Ports
    @State private var isTargeted: Bool = false
    @State private var clipboardQuery: String = ""
    @State private var isSearching: Bool = false
    
    public init() {}
    
    public var body: some View {
        VStack(spacing: 8) {
            // Sub-Tab Switcher
            HStack(spacing: 6) {
                // Files Shelf Tab
                Button(action: { subTab = 0 }) {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.down.on.square")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("File")
                            .font(.system(size: 10.5, weight: .semibold))
                        if !shelf.stagedFiles.isEmpty {
                            Text("\(shelf.stagedFiles.count)")
                                .font(.system(size: 8.5, weight: .bold))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.blue)
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundColor(subTab == 0 ? .white : .white.opacity(0.5))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(subTab == 0 ? Color.white.opacity(0.12) : Color.clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                
                // Clipboard History Tab
                Button(action: { subTab = 1 }) {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Papan klip")
                            .font(.system(size: 11, weight: .semibold))
                        if !clipboard.history.isEmpty {
                            Text("\(clipboard.history.count)")
                                .font(.system(size: 9, weight: .bold))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.yellow.opacity(0.8))
                                .foregroundColor(.black)
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundColor(subTab == 1 ? .white : .white.opacity(0.5))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(subTab == 1 ? Color.white.opacity(0.12) : Color.clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                
                // Sequential Paste Queue Tab
                Button(action: { subTab = 2 }) {
                    HStack(spacing: 4) {
                        Image(systemName: "square.stack.3d.down.right.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text("Antrean")
                            .font(.system(size: 10.5, weight: .semibold))
                        if !clipboard.pasteQueue.isEmpty {
                            Text("\(clipboard.pasteQueue.count)")
                                .font(.system(size: 8.5, weight: .bold))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.green)
                                .foregroundColor(.black)
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundColor(subTab == 2 ? .white : .white.opacity(0.5))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(subTab == 2 ? Color.white.opacity(0.12) : Color.clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                
                // Localhost Port Radar & Dev Tools Tab
                Button(action: {
                    subTab = 3
                    devTools.scanActivePorts()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "terminal.fill")
                            .font(.system(size: 10, weight: .semibold))
                        Text("Port")
                            .font(.system(size: 10.5, weight: .semibold))
                        if !devTools.activePorts.isEmpty {
                            Text("\(devTools.activePorts.count)")
                                .font(.system(size: 8.5, weight: .bold))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color.purple)
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                        }
                    }
                    .foregroundColor(subTab == 3 ? .white : .white.opacity(0.5))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(subTab == 3 ? Color.white.opacity(0.12) : Color.clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                
                Spacer()
                
                // Context Actions
                if subTab == 0 {
                    HStack(spacing: 8) {
                        Button(action: {
                            transfer.toggleDemoTransfer()
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: transfer.isSimulatingDemo ? "stop.circle.fill" : "arrow.down.circle")
                                    .font(.system(size: 9, weight: .bold))
                                Text(transfer.isSimulatingDemo ? "Hentikan demo" : "Simulasi unduhan")
                                    .font(.system(size: 9, weight: .medium))
                            }
                            .foregroundColor(transfer.isSimulatingDemo ? .orange : Color.cyan)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(transfer.isSimulatingDemo ? Color.orange.opacity(0.18) : Color.cyan.opacity(0.12))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        if !shelf.stagedFiles.isEmpty {
                            Button(action: { shelf.clearAll() }) {
                                Text("Hapus semua")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                } else if subTab == 1 {
                    HStack(spacing: 8) {
                        // Plain-Text Sanitizer Toggle
                        Button(action: {
                            clipboard.toggleAutoCleanPlainText()
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: clipboard.autoCleanPlainText ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(clipboard.autoCleanPlainText ? .green : .white.opacity(0.4))
                                Text("Teks polos")
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundColor(clipboard.autoCleanPlainText ? .white : .white.opacity(0.5))
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(clipboard.autoCleanPlainText ? Color.green.opacity(0.18) : Color.white.opacity(0.06))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        if !clipboard.history.isEmpty {
                            Button(action: toggleSearch) {
                                Image(systemName: isSearching ? "xmark.circle.fill" : "magnifyingglass")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(isSearching ? .yellow : .white.opacity(0.6))
                            }
                            .buttonStyle(PlainButtonStyle())
                            .help("Cari di riwayat")
                            
                            Button(action: { clipboard.clearHistory() }) {
                                Text("Hapus")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                } else if subTab == 2 {
                    HStack(spacing: 8) {
                        Button(action: {
                            clipboard.toggleAutoQueueMode()
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: clipboard.autoQueueMode ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(clipboard.autoQueueMode ? .green : .white.opacity(0.4))
                                Text("Otomatis")
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundColor(clipboard.autoQueueMode ? .white : .white.opacity(0.5))
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(clipboard.autoQueueMode ? Color.green.opacity(0.18) : Color.white.opacity(0.06))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .help("Saat aktif, setiap Cmd+C otomatis masuk ke antrean tempel berurutan")
                        
                        if !clipboard.pasteQueue.isEmpty {
                            Button(action: { clipboard.clearQueue() }) {
                                Text("Kosongkan")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            .buttonStyle(PlainButtonStyle())
                            .help("Kosongkan antrean tempel")
                        }
                    }
                } else if subTab == 3 {
                    Button(action: { devTools.scanActivePorts() }) {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 9, weight: .bold))
                            Text(devTools.isScanning ? "Memindai…" : "Pindai")
                                .font(.system(size: 9.5, weight: .semibold))
                        }
                        .foregroundColor(.purple)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Color.purple.opacity(0.18))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 14)
            
            // Content
            if subTab == 0 {
                filesShelfView
            } else if subTab == 1 {
                clipboardHistoryView
            } else if subTab == 2 {
                pasteQueueView
            } else {
                devPortsView
            }
        }
        .onAppear {
            clipboard.checkPasteboard()
        }
        .onDisappear { closeSearch() }
        .onChange(of: subTab) { _ in closeSearch() }
    }
    
    private func closeSearch() {
        isSearching = false
        clipboardQuery = ""
        IslandState.shared.isSearchingClipboard = false
    }
    
    private func toggleSearch() {
        if isSearching { closeSearch(); return }
        isSearching = true
        IslandState.shared.isSearchingClipboard = true
    }
    
    // MARK: - Files Shelf View
    
    private var filesShelfView: some View {
        VStack(spacing: 6) {
            // Live Transfer Card if active download exists
            if let primary = transfer.primaryTransfer {
                activeTransferCard(primary)
            }
            
            if shelf.stagedFiles.isEmpty {
                // Drop Target Area
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(
                            isTargeted ? Color.blue : Color.white.opacity(0.2),
                            style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                        )
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isTargeted ? Color.blue.opacity(0.1) : Color.white.opacity(0.04))
                        )
                    
                    VStack(spacing: 4) {
                        Image(systemName: "arrow.down.doc.fill")
                            .font(.system(size: transfer.primaryTransfer != nil ? 18 : 24))
                            .foregroundColor(isTargeted ? .blue : .white.opacity(0.6))
                        
                        Text("Seret file dari Desktop atau Finder ke sini")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white)
                        
                        Text("Tempat singgah file • Seret keluar ke mana saja • Konversi gambar dan OCR")
                            .font(.system(size: 9.5))
                            .foregroundColor(.white.opacity(0.45))
                    }
                    .padding(8)
                }
                .frame(height: transfer.primaryTransfer != nil ? 75 : 125)
                .padding(.horizontal, 14)
                .onDrop(of: ["public.file-url"], isTargeted: $isTargeted) { providers in
                    handleDrop(providers)
                }
            } else {
                // List of Staged Files
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 6) {
                        ForEach(shelf.stagedFiles) { file in
                            stagedFileRow(file)
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .frame(height: transfer.primaryTransfer != nil ? 78 : 130)
                .onDrop(of: ["public.file-url"], isTargeted: $isTargeted) { providers in
                    handleDrop(providers)
                }
            }
        }
    }
    
    // MARK: - 📥 Active Transfer Card
    private func activeTransferCard(_ item: ActiveTransferItem) -> some View {
        HStack(spacing: 10) {
            // Circular Progress Ring & Icon
            ZStack {
                Circle()
                    .stroke(Color.cyan.opacity(0.2), lineWidth: 3)
                    .frame(width: 32, height: 32)
                
                Circle()
                    .trim(from: 0, to: CGFloat(item.progress))
                    .stroke(
                        Color.cyan,
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .frame(width: 32, height: 32)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.5), value: item.progress)
                
                Image(systemName: item.isAirDrop ? "airdrop" : "arrow.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.cyan)
            }
            
            // File Details & Progress Bar
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(item.filename)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    Text("\(item.percentageString) · \(item.speedString)")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.cyan)
                }
                
                // Linear Bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.12))
                            .frame(height: 4)
                        
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.cyan, Color.blue],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(4, geo.size.width * CGFloat(item.progress)), height: 4)
                            .animation(.linear(duration: 0.5), value: item.progress)
                    }
                }
                .frame(height: 4)
                
                // Metadata
                HStack {
                    Text(item.sizeProgressString)
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.55))
                    
                    Spacer()
                    
                    Text(item.timeRemainingString)
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.55))
                }
            }
            
            // Finder Button
            Button(action: {
                transfer.revealInFinder(item)
            }) {
                Image(systemName: "folder")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.75))
                    .padding(6)
                    .background(Color.white.opacity(0.1))
                    .clipShape(Circle())
            }
            .buttonStyle(PlainButtonStyle())
            .help("Tampilkan di Finder")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.cyan.opacity(0.3), lineWidth: 1)
                )
        )
        .padding(.horizontal, 14)
    }
    
    private func stagedFileRow(_ file: StagedFile) -> some View {
        HStack(spacing: 10) {
            // macOS File Icon
            Image(nsImage: file.icon)
                .resizable()
                .frame(width: 28, height: 28)
            
            // Name & Size
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text(file.fileSizeString)
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.5))
            }
            
            Spacer()
            
            // Quick Actions for Images
            if file.isImage {
                HStack(spacing: 5) {
                    Button(action: {
                        FileConverterService.shared.convertImage(url: file.url, to: .png) { _ in }
                    }) {
                        Text("PNG")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Button(action: {
                        FileConverterService.shared.convertImage(url: file.url, to: .jpg(quality: 0.8)) { _ in }
                    }) {
                        Text("JPG")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(PlainButtonStyle())
                    
                    Button(action: {
                        FileConverterService.shared.performOCR(on: file.url) { _ in }
                    }) {
                        Image(systemName: "text.viewfinder")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .background(Color.purple.opacity(0.3))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            
            // Remove Button
            Button(action: {
                shelf.removeFile(id: file.id)
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onDrag {
            NSItemProvider(contentsOf: file.url) ?? NSItemProvider()
        }
    }
    
    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        shelf.addFiles(from: providers)
        return true
    }
    
    // MARK: - Clipboard History View
    
    private var clipboardHistoryView: some View {
        VStack(spacing: 6) {
            if clipboard.history.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 24))
                        .foregroundColor(.yellow.opacity(0.6))
                    Text("Belum ada salinan")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Salin teks dari aplikasi apa pun (⌘C atau klik kanan).\nKeyNotch mencatatnya di sini.")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
                }
                .frame(height: 125)
            } else {
                if isSearching {
                    TextField("Cari salinan", text: $clipboardQuery)
                        .textFieldStyle(PlainTextFieldStyle())
                        .font(.system(size: 11))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.08))
                        .cornerRadius(8)
                        .padding(.horizontal, 14)
                }
                let shown = ClipboardList.visible(clipboard.history, query: clipboardQuery)
                if shown.isEmpty {
                    Text("Tidak ada salinan yang cocok")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.45))
                        .frame(height: isSearching ? 90 : 125)
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 5) {
                            ForEach(shown) { item in
                                clipboardRow(item)
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                    .frame(height: isSearching ? 100 : 130)
                }
            }
        }
    }
    
    private func clipboardRow(_ item: ClipboardItem) -> some View {
        HStack(spacing: 8) {
            // Pin: keeps the item on top and out of "Hapus"
            Button(action: { clipboard.togglePin(item) }) {
                Image(systemName: item.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 10))
                    .foregroundColor(item.isPinned ? .yellow : .white.opacity(0.3))
            }
            .buttonStyle(PlainButtonStyle())
            .help(item.isPinned ? "Lepas sematan" : "Sematkan di atas")
            
            // Color Swatch if HEX code
            if item.isHexColor, let hex = item.colorHex {
                Circle()
                    .fill(Color(hex: hex))
                    .frame(width: 16, height: 16)
                    .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 1))
            } else {
                Image(systemName: "text.quote")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.4))
            }
            
            Text(item.content)
                .font(.system(size: 11, design: item.isHexColor ? .monospaced : .default))
                .foregroundColor(.white)
                .lineLimit(1)
            
            Spacer()
            
            // Add to Sequential Paste Queue
            Button(action: {
                clipboard.addToQueue(item)
            }) {
                HStack(spacing: 3) {
                    Image(systemName: "plus")
                        .font(.system(size: 9, weight: .bold))
                    Text("Antre")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundColor(.white.opacity(0.8))
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(Color.white.opacity(0.08))
                .clipShape(Capsule())
            }
            .buttonStyle(PlainButtonStyle())
            
            // 1-Click Copy with Checkmark Feedback
            Button(action: {
                clipboard.copyToPasteboard(item)
            }) {
                HStack(spacing: 4) {
                    if clipboard.recentlyCopiedId == item.id {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.green)
                        Text("Tersalin")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.green)
                    } else {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.6))
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.08))
                .clipShape(Capsule())
            }
            .buttonStyle(PlainButtonStyle())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
    
    // MARK: - Sequential Paste Queue View
    
    private var pasteQueueView: some View {
        VStack(spacing: 6) {
            if clipboard.pasteQueue.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "square.stack.3d.down.right")
                        .font(.system(size: 24))
                        .foregroundColor(.green.opacity(0.6))
                    Text("Antrean tempel masih kosong")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Klik '+ Antre' pada salinan, atau nyalakan 'Antrean otomatis'.\nLalu tekan ⌥⇧V di mana saja untuk menempel satu per satu.")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.45))
                        .multilineTextAlignment(.center)
                }
                .padding(12)
                .frame(height: 125)
            } else {
                VStack(spacing: 6) {
                    // Quick Action: Paste Next
                    HStack {
                        Button(action: {
                            clipboard.popNextInQueue()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text("Tempel berikutnya")
                                    .font(.system(size: 11, weight: .bold))
                                Text("(⌥⇧V)")
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundColor(.black.opacity(0.6))
                            }
                            .foregroundColor(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Color.green)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        Spacer()
                        
                        Text("\(clipboard.pasteQueue.count) item siap")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    .padding(.horizontal, 14)
                    
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 5) {
                            ForEach(Array(clipboard.pasteQueue.enumerated()), id: \.element.id) { index, item in
                                HStack(spacing: 8) {
                                    Text("#\(index + 1)")
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .foregroundColor(index == 0 ? .green : .white.opacity(0.4))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(index == 0 ? Color.green.opacity(0.2) : Color.white.opacity(0.06))
                                        .clipShape(Capsule())
                                    
                                    Text(item.content)
                                        .font(.system(size: 11))
                                        .foregroundColor(index == 0 ? .white : .white.opacity(0.7))
                                        .lineLimit(1)
                                    
                                    Spacer()
                                    
                                    Button(action: {
                                        clipboard.removeFromQueue(at: index)
                                    }) {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundColor(.white.opacity(0.35))
                                            .frame(width: 18, height: 18)
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(index == 0 ? Color.green.opacity(0.08) : Color.white.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                    .frame(height: 98)
                }
            }
        }
    }
    
    // MARK: - Sub-Tab 3: Localhost Port Radar & Quick Dev Tools
    
    private var devPortsView: some View {
        VStack(spacing: 8) {
            // Quick Dev Action Strip
            HStack(spacing: 8) {
                Button(action: {
                    FileConverterService.shared.captureScreenAndOCR()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "text.viewfinder")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.cyan)
                        Text("OCR layar (⌥⇧O)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                
                Button(action: {
                    devTools.pickColor()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "eyedropper.halffull")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.orange)
                        Text(devTools.lastPickedHex ?? "Pipet warna")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
                }
                .buttonStyle(PlainButtonStyle())
                
                Spacer()
            }
            .padding(.horizontal, 14)
            
            // Active Localhost Ports List
            if devTools.activePorts.isEmpty {
                VStack(spacing: 5) {
                    Image(systemName: "network.slash")
                        .font(.system(size: 16))
                        .foregroundColor(.white.opacity(0.25))
                    Text(devTools.isScanning ? "Memindai port localhost…" : "Tidak ada server dev yang aktif")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.5))
                    Text("Port yang mendengarkan (:3000, :5173, :8000, :8080, …) tampil di sini")
                        .font(.system(size: 9.5))
                        .foregroundColor(.white.opacity(0.3))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 112)
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .padding(.horizontal, 14)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 5) {
                        ForEach(devTools.activePorts) { item in
                            HStack(spacing: 8) {
                                Text(":\(item.port)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.purple)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Color.purple.opacity(0.18))
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.command)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text("PID \(item.pid) · localhost:\(item.port)")
                                        .font(.system(size: 9.5))
                                        .foregroundColor(.white.opacity(0.45))
                                }
                                
                                Spacer()
                                
                                Button(action: {
                                    devTools.openPort(item.port)
                                }) {
                                    HStack(spacing: 3) {
                                        Image(systemName: "safari")
                                            .font(.system(size: 9, weight: .bold))
                                        Text("Buka")
                                            .font(.system(size: 9.5, weight: .bold))
                                    }
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.cyan)
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(PlainButtonStyle())
                                
                                Button(action: {
                                    devTools.killProcess(pid: item.pid, port: item.port)
                                }) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundColor(.red.opacity(0.85))
                                        .padding(5)
                                        .background(Color.red.opacity(0.16))
                                        .clipShape(Circle())
                                }
                                .buttonStyle(PlainButtonStyle())
                                .help("Hentikan PID \(item.pid)")
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .frame(height: 118)
            }
        }
        .onAppear {
            devTools.scanActivePorts()
        }
    }
}

// MARK: - Color Hex Initializer Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
