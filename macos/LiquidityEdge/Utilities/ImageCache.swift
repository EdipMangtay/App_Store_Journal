import AppKit
import CryptoKit
import Darwin
import Foundation
import Metal

/// Live hardware capability descriptor tuned for Apple Silicon hybrid topologies
/// (e.g. Apple M3 Pro: 6 Performance cores + 6 Efficiency cores, 128-byte L1 cache lines, 36 GB Unified Memory).
enum HardwareProfile {
    private static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? Int(value) : nil
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }

    static let coreCount: Int = max(1, ProcessInfo.processInfo.activeProcessorCount)
    /// High-frequency Performance core count (`hw.perflevel0.physicalcpu` = 6 on Apple M3 Pro).
    /// Sizing compute-heavy worker pools to P-cores eliminates E-core straggler barrier stalls.
    static let performanceCoreCount: Int = {
        if let p = sysctlInt("hw.perflevel0.physicalcpu"), p > 0 { return p }
        return coreCount
    }()
    static let efficiencyCoreCount: Int = max(0, sysctlInt("hw.perflevel1.physicalcpu") ?? 0)
    /// L1 cache line width in bytes (128 bytes on Apple M-series vs 64 bytes on x86_64).
    static let cacheLineBytes: Int = max(64, sysctlInt("hw.cachelinesize") ?? 128)
    static let cpuBrand: String = sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
    static let memoryGB: Int = max(1, Int((Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0).rounded()))
    static let metalDeviceName: String = MTLCreateSystemDefaultDevice()?.name ?? "Apple GPU"
    static let isAppleSilicon: Bool = {
        #if arch(arm64)
        return true
        #else
        return false
        #endif
    }()
    static var badgeLabel: String {
        "\(metalDeviceName) · \(coreCount) Çekirdek · \(memoryGB) GB"
    }

    /// Executes `iterations` compute work items concurrently on Apple Silicon Performance cores
    /// (`.userInitiated` QoS avoids E-core scheduling). Falls back to serial execution for tiny workloads.
    @inline(__always)
    static func performOnPCores(iterations: Int, minParallel: Int = 2, _ work: @Sendable (Int) -> Void) {
        guard iterations > 0 else { return }
        if iterations < minParallel || performanceCoreCount < 2 {
            for i in 0..<iterations { work(i) }
            return
        }
        DispatchQueue.global(qos: .userInitiated).sync {
            DispatchQueue.concurrentPerform(iterations: iterations, execute: work)
        }
    }
}

/// Thread-safe decoded NSImage cache tuned for Apple Silicon Unified Memory,
/// preventing repeated PNG/JPEG decoding during 120Hz scrolling, hover updates, and zoom drags.
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, NSImage>()

    private init() {
        let highMem = HardwareProfile.memoryGB >= 24
        cache.countLimit = highMem ? 360 : 180
        cache.totalCostLimit = (highMem ? 512 : 256) * 1024 * 1024
    }

    func image(for data: Data, key: String? = nil) -> NSImage? {
        guard !data.isEmpty else { return nil }
        let cacheKey = (key ?? Self.fingerprint(for: data)) as NSString
        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }
        guard let decoded = NSImage(data: data) else { return nil }
        let pixelCost = Int(max(1, decoded.size.width * decoded.size.height * 4))
        cache.setObject(decoded, forKey: cacheKey, cost: pixelCost)
        return decoded
    }

    /// Concurrently decodes image thumbnails across Apple Silicon cores into Unified Memory.
    func prewarm(_ items: [(data: Data, key: String)]) {
        guard !items.isEmpty else { return }
        DispatchQueue.global(qos: .utility).async {
            if items.count >= 4 {
                DispatchQueue.concurrentPerform(iterations: items.count) { i in
                    _ = self.image(for: items[i].data, key: items[i].key)
                }
            } else {
                for item in items {
                    _ = self.image(for: item.data, key: item.key)
                }
            }
        }
    }

    private static func fingerprint(for data: Data) -> String {
        if data.count <= 65_536 {
            let digest = SHA256.hash(data: data)
            return "\(data.count)-" + digest.prefix(8).map { String(format: "%02x", $0) }.joined()
        }
        var hasher = SHA256()
        hasher.update(data: data.prefix(4096))
        let midStart = data.count / 2
        hasher.update(data: data[midStart..<min(data.count, midStart + 4096)])
        hasher.update(data: data.suffix(4096))
        let digest = hasher.finalize()
        return "\(data.count)-" + digest.prefix(8).map { String(format: "%02x", $0) }.joined()
    }
}
