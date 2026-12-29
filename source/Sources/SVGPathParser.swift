import SwiftUI

/// Reads the SVG path strings used in page files.
/// Supports absolute M, L, H, V, C and Z only (see docs/REGION-FORMAT.md).
/// Anything else stops parsing and returns what was built so far.
enum SVGPathParser {
    private enum Token {
        case cmd(Character)
        case num(Double)
    }

    private static func tokenize(_ s: String) -> [Token] {
        var out: [Token] = []
        var buf = ""
        func flush() {
            if !buf.isEmpty {
                if let v = Double(buf) { out.append(.num(v)) }
                buf = ""
            }
        }
        for ch in s {
            if ch.isLetter {
                flush()
                out.append(.cmd(ch))
            } else if ch == "-" {
                flush()
                buf.append(ch)
            } else if ch == " " || ch == "," || ch == "\n" || ch == "\t" {
                flush()
            } else {
                buf.append(ch)
            }
        }
        flush()
        return out
    }

    static func path(from d: String) -> Path {
        var p = Path()
        let t = tokenize(d)
        var i = 0
        var cur = CGPoint.zero
        var start = CGPoint.zero
        var cmd: Character = " "

        func num() -> CGFloat? {
            guard i < t.count, case .num(let v) = t[i] else { return nil }
            i += 1
            return CGFloat(v)
        }

        while i < t.count {
            if case .cmd(let c) = t[i] {
                cmd = c
                i += 1
                if c == "Z" {
                    p.closeSubpath()
                    cur = start
                    continue
                }
            }
            switch cmd {
            case "M":
                guard let x = num(), let y = num() else { return p }
                cur = CGPoint(x: x, y: y)
                start = cur
                p.move(to: cur)
                cmd = "L"          // extra pairs after M are lines
            case "L":
                guard let x = num(), let y = num() else { return p }
                cur = CGPoint(x: x, y: y)
                p.addLine(to: cur)
            case "H":
                guard let x = num() else { return p }
                cur = CGPoint(x: x, y: cur.y)
                p.addLine(to: cur)
            case "V":
                guard let y = num() else { return p }
                cur = CGPoint(x: cur.x, y: y)
                p.addLine(to: cur)
            case "C":
                guard let x1 = num(), let y1 = num(),
                      let x2 = num(), let y2 = num(),
                      let x = num(), let y = num() else { return p }
                cur = CGPoint(x: x, y: y)
                p.addCurve(to: cur,
                           control1: CGPoint(x: x1, y: y1),
                           control2: CGPoint(x: x2, y: y2))
            default:
                return p           // unsupported command
            }
        }
        return p
    }
}
