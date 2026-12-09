import WMIosEngine

func query(_ mode: UInt32, _ word: String) -> String {
    let bytes = Array(word.utf8)
    var result = [UInt8](repeating: 0, count: 3 * 129)
    let count = bytes.withUnsafeBufferPointer { input in
        result.withUnsafeMutableBufferPointer { output in
            wm_ios_demo_query(mode, input.baseAddress, input.count, 3, output.baseAddress, output.count)
        }
    }
    precondition(count >= 0 && Int(count) <= result.count, "Rust ABI returned an error")
    return String(decoding: result.prefix(Int(count)), as: UTF8.self)
}

precondition(query(UInt32(WM_IOS_NORMALIZE), "MAN\u{0303}ANA") == "mañana")
precondition(query(UInt32(WM_IOS_COMPLETE), "ho") == "hola\nhogar\nhorario")
precondition(query(UInt32(WM_IOS_CORRECTIONS), "mndo").contains("mundo"))
precondition(query(UInt32(WM_IOS_CORRECTIONS), "mundo").isEmpty)
print("PASS: Swift imported the C module and called the Rust bridge")
