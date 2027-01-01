
// Added to AppModel.swift by make-screenshots.sh, in a temporary copy of the source.
extension AppModel {
    enum SampleState { case welcome, scanning, home, largest }

    convenience init(sample state: SampleState) {
        self.init()
        let scan = Node.sampleScan("Macintosh HD", [
            .folder("Users", [.folder("alex", [
                .folder("Library", [
                    .folder("Developer", [.file("DerivedData.noindex", 48.2), .file("iOS DeviceSupport.dmg", 22.6), .file("Simulators.dmg", 35.6)]),
                    .folder("Containers", [.file("Virtual disk.raw", 64), .small(1_204, 3.8)]),
                    .folder("Application Support", [.file("Phone backup.backup", 38.7), .file("Games.pak", 27.3), .small(8_310, 3.9)]),
                    .folder("Caches", [.small(20_466, 17.7)]),
                    .folder("Messages", [.file("Attachments.bundle", 14.6), .small(12, 0.8)])]),
                .folder("Pictures", [.file("Photos Library.photoslibrary", 112.4), .folder("Raw photos", [.file("Iceland.zip", 14.1), .small(310, 10.7)])]),
                .folder("Movies", [.file("Holiday 2026.fcpbundle", 86.3), .folder("Screen Recordings", [.file("Product demo.mov", 11.9), .file("Talk.mov", 6.5)])]),
                .folder("Projects", [.folder("storefront", [.small(41_200, 9)]), .folder("machine-learning", [.file("checkpoint.bin", 15.2), .file("dataset.parquet", 9.8)])]),
                .folder("Downloads", [.file("Linux.iso", 5.9), .file("Old installers.zip", 11.6)]),
                .folder("Documents", [.file("Scans.pdf", 2.4), .file("Archive.zip", 7.3)])])]),
            .folder("Applications", [.file("Photo Editor.app", 14.8), .file("Music Studio.app", 9.6), .file("Video Studio.app", 6.4), .file("Maps.app", 2.1)]),
            .folder("System", [.small(310_222, 23)]),
            .folder("private", [.file("sleepimage", 8), .small(900, 4)]),
        ], files: 1_284_310)
        let disk = Volume(path: "/", name: "Macintosh HD", total: 994_700_000_000, available: 268_000_000_000)
        volumes = [disk]
        hasFullDiskAccess = state != .welcome
        guard state != .welcome else { return }
        volume = disk
        if state == .scanning {
            progress = ScanProgress()
            progress?.files = 812_406
            progress?.bytes = 402_000_000_000
            return
        }
        result = scan
        go(to: scan.root.descendant(atPath: "/Users/alex")!)
        if state == .largest { showLargest() }
    }
}
