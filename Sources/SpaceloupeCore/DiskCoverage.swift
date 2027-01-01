import Foundation

/// How much of a disk's used space a scan has explained.
public struct DiskCoverage: Equatable, Sendable {
    public let total: Int64
    public let free: Int64
    /// Space taken by other volumes that share this disk, which the scan does not look at.
    public let otherVolumes: Int64
    /// What the scanned files add up to. It can pass `usedHere`, because copies that share space on APFS count in full.
    public let scanned: Int64

    public init(total: Int64, free: Int64, otherVolumes: Int64 = 0, scanned: Int64) {
        self.total = max(0, total)
        self.free = min(max(0, free), self.total)
        self.otherVolumes = min(max(0, otherVolumes), self.total - self.free)
        self.scanned = max(0, scanned)
    }

    public var used: Int64 { total - free }
    /// Used by the volume being scanned.
    public var usedHere: Int64 { used - otherVolumes }
    public var accountedFor: Int64 { min(scanned, usedHere) }
    public var notAccountedFor: Int64 { usedHere - accountedFor }
    /// Whole percent of `usedHere`, rounded down so that 100 means everything.
    public var accountedPercent: Int { usedHere > 0 ? Int(Double(accountedFor) / Double(usedHere) * 100) : 100 }
}
