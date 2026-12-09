#if WM_RUST_ENGINE
import WMIosEngine
#endif

/// Synchronous bridge for a future serial worker. Must not be called from a
/// touch callback: a valid native decode can cost more than one frame.
enum WMNativeGlide {
    struct Key {
        let x: Float
        let y: Float
        let label: String
    }

    static func suggestions(points: [WMGlidePoint], centers: [Key], width: Float) -> [String] {
        #if WM_RUST_ENGINE
        guard (3...WMGlideSession.maximumPoints).contains(points.count),
              (3...WMGlideSession.maximumKeyEntries).contains(centers.count),
              width.isFinite, width > 0, wm_ios_es_has_dictionary() != 0 else { return [] }
        let samples = points.map { wm_ios_glide_point(x: $0.x, y: $0.y, t_ms: $0.elapsedMilliseconds) }
        var seen = Set<UInt32>()
        var keys = [wm_ios_glide_key]()
        for center in centers {
            guard let scalar = WMGlideSession.normalizedKey(center.label), seen.insert(scalar).inserted,
                  center.x.isFinite, center.y.isFinite else { return [] }
            keys.append(wm_ios_glide_key(x: center.x, y: center.y, code_point: scalar))
        }
        var result = [UInt8](repeating: 0, count: WMGlideSession.maximumOutputBytes)
        let count = samples.withUnsafeBufferPointer { input in
            keys.withUnsafeBufferPointer { centers in
                result.withUnsafeMutableBufferPointer { output in
                    wm_ios_es_glide(input.baseAddress, input.count, centers.baseAddress, centers.count,
                                    width, 3, output.baseAddress, output.count)
                }
            }
        }
        guard count > 0, Int(count) <= result.count else { return [] }
        return WMGlideSession.decodeCandidates(result.prefix(Int(count)))
        #else
        return []
        #endif
    }
}
