#if WM_RUST_ENGINE
import WMIosEngine
#endif

enum WMNativeSuggestions {
    static let available: Bool = {
        #if WM_RUST_ENGINE
        return wm_ios_es_has_dictionary() != 0
        #else
        return false
        #endif
    }()

    static func candidates(for token: String, correctionsOnly: Bool = false) -> [String] {
        #if WM_RUST_ENGINE
        let bytes = Array(token.utf8)
        func lookup(_ mode: UInt32) -> [String] {
            var result = [UInt8](repeating: 0, count: 387)
            let written = bytes.withUnsafeBufferPointer { input in
                result.withUnsafeMutableBufferPointer { output in
                    wm_ios_es_query(mode, input.baseAddress, input.count, 3, output.baseAddress, output.count)
                }
            }
            guard written > 0, Int(written) <= result.count else { return [] }
            return String(decoding: result.prefix(Int(written)), as: UTF8.self)
                .split(separator: "\n").map(String.init)
        }
        if correctionsOnly { return lookup(UInt32(WM_IOS_CORRECTIONS)) }
        let completions = lookup(UInt32(WM_IOS_COMPLETE)).filter { $0 != token.lowercased() }
        let raw = completions.isEmpty ? lookup(UInt32(WM_IOS_CORRECTIONS)) : completions
        return raw.prefix(3).map { WMSuggestionPolicy.matchCase($0, to: token) }
        #else
        return []
        #endif
    }
}
