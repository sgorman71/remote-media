import Foundation

// dbus-send's text format is isolated here; no shell is used to execute requests.
public enum DBusParser {
    public static func strings(in text: String) -> [String] {
        captures(#"string\s+"((?:\\.|[^"\\])*)""#, text).map { decode($0[0]) }
    }

    public static func properties(_ text: String) -> [String: String] {
        var result: [String: String] = [:]
        let pattern = #"dict entry\(\s*string\s+"((?:\\.|[^"\\])*)"\s+variant\s+(?:string\s+"((?:\\.|[^"\\])*)"|(?:boolean|int32|int64|uint32|uint64|double)\s+([^\s)]+))"#
        for match in captures(pattern, text) {
            result[decode(match[0])] = match[2].isEmpty ? decode(match[1]) : match[2]
        }
        return result
    }

    public static func captures(_ pattern: String, _ text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
            (1..<match.numberOfRanges).map { index in
                match.range(at: index).location == NSNotFound ? "" : ns.substring(with: match.range(at: index))
            }
        }
    }

    private static func decode(_ value: String) -> String {
        var output = ""
        var escaped = false
        for char in value {
            if escaped {
                switch char {
                case "n": output.append("\n")
                case "r": output.append("\r")
                case "t": output.append("\t")
                case "\\", "\"": output.append(char)
                default: output.append("\\"); output.append(char)
                }
                escaped = false
            } else if char == "\\" { escaped = true }
            else { output.append(char) }
        }
        if escaped { output.append("\\") }
        return output
    }
}
