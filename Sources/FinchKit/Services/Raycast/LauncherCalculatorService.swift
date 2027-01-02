import AppKit
import Foundation

public struct CalculatorEvaluation: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case math
        case unitConversion(fromSymbol: String, toSymbol: String)
    }

    public let expression: String
    public let value: Double
    public let formattedValue: String
    public let formattedResult: String
    public let kind: Kind

    public init(
        expression: String,
        value: Double,
        formattedValue: String,
        formattedResult: String,
        kind: Kind
    ) {
        self.expression = expression
        self.value = value
        self.formattedValue = formattedValue
        self.formattedResult = formattedResult
        self.kind = kind
    }
}

public enum LauncherCalculatorService {
    public static func evaluate(_ rawQuery: String) -> CalculatorEvaluation? {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 160 else { return nil }
        if trimmed.hasPrefix("/") || trimmed.hasPrefix("~/")
            || trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return nil
        }

        if let conversion = evaluateUnitConversion(trimmed) {
            return conversion
        }
        return evaluateMathExpression(trimmed)
    }

    public static func copyToClipboard(_ answer: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(answer, forType: .string)
    }

    // MARK: - Unit Conversion

    private enum UnitFamily: Equatable {
        case length
        case temperature
        case digitalStorage
        case mass
        case time
        case volume
    }

    private struct UnitDef {
        let family: UnitFamily
        let symbol: String
        let factorToBase: Double
    }

    private static let unitTable: [String: UnitDef] = [
        // Length (base: meters)
        "mm": UnitDef(family: .length, symbol: "mm", factorToBase: 0.001),
        "millimeter": UnitDef(family: .length, symbol: "mm", factorToBase: 0.001),
        "millimeters": UnitDef(family: .length, symbol: "mm", factorToBase: 0.001),
        "cm": UnitDef(family: .length, symbol: "cm", factorToBase: 0.01),
        "centimeter": UnitDef(family: .length, symbol: "cm", factorToBase: 0.01),
        "centimeters": UnitDef(family: .length, symbol: "cm", factorToBase: 0.01),
        "m": UnitDef(family: .length, symbol: "m", factorToBase: 1.0),
        "meter": UnitDef(family: .length, symbol: "m", factorToBase: 1.0),
        "meters": UnitDef(family: .length, symbol: "m", factorToBase: 1.0),
        "km": UnitDef(family: .length, symbol: "km", factorToBase: 1000.0),
        "kilometer": UnitDef(family: .length, symbol: "km", factorToBase: 1000.0),
        "kilometers": UnitDef(family: .length, symbol: "km", factorToBase: 1000.0),
        "in": UnitDef(family: .length, symbol: "in", factorToBase: 0.0254),
        "inch": UnitDef(family: .length, symbol: "in", factorToBase: 0.0254),
        "inches": UnitDef(family: .length, symbol: "in", factorToBase: 0.0254),
        "ft": UnitDef(family: .length, symbol: "ft", factorToBase: 0.3048),
        "foot": UnitDef(family: .length, symbol: "ft", factorToBase: 0.3048),
        "feet": UnitDef(family: .length, symbol: "ft", factorToBase: 0.3048),
        "yd": UnitDef(family: .length, symbol: "yd", factorToBase: 0.9144),
        "yard": UnitDef(family: .length, symbol: "yd", factorToBase: 0.9144),
        "yards": UnitDef(family: .length, symbol: "yd", factorToBase: 0.9144),
        "mi": UnitDef(family: .length, symbol: "mi", factorToBase: 1609.344),
        "mile": UnitDef(family: .length, symbol: "mi", factorToBase: 1609.344),
        "miles": UnitDef(family: .length, symbol: "mi", factorToBase: 1609.344),

        // Temperature (special formula conversion)
        "c": UnitDef(family: .temperature, symbol: "°C", factorToBase: 1.0),
        "celsius": UnitDef(family: .temperature, symbol: "°C", factorToBase: 1.0),
        "f": UnitDef(family: .temperature, symbol: "°F", factorToBase: 1.0),
        "fahrenheit": UnitDef(family: .temperature, symbol: "°F", factorToBase: 1.0),
        "k": UnitDef(family: .temperature, symbol: "K", factorToBase: 1.0),
        "kelvin": UnitDef(family: .temperature, symbol: "K", factorToBase: 1.0),

        // Digital Storage (binary 1024 base)
        "b": UnitDef(family: .digitalStorage, symbol: "B", factorToBase: 1.0),
        "byte": UnitDef(family: .digitalStorage, symbol: "B", factorToBase: 1.0),
        "bytes": UnitDef(family: .digitalStorage, symbol: "B", factorToBase: 1.0),
        "kb": UnitDef(family: .digitalStorage, symbol: "KB", factorToBase: 1024.0),
        "kib": UnitDef(family: .digitalStorage, symbol: "KiB", factorToBase: 1024.0),
        "mb": UnitDef(family: .digitalStorage, symbol: "MB", factorToBase: pow(1024.0, 2)),
        "mib": UnitDef(family: .digitalStorage, symbol: "MiB", factorToBase: pow(1024.0, 2)),
        "gb": UnitDef(family: .digitalStorage, symbol: "GB", factorToBase: pow(1024.0, 3)),
        "gib": UnitDef(family: .digitalStorage, symbol: "GiB", factorToBase: pow(1024.0, 3)),
        "tb": UnitDef(family: .digitalStorage, symbol: "TB", factorToBase: pow(1024.0, 4)),
        "tib": UnitDef(family: .digitalStorage, symbol: "TiB", factorToBase: pow(1024.0, 4)),
        "pb": UnitDef(family: .digitalStorage, symbol: "PB", factorToBase: pow(1024.0, 5)),
        "pib": UnitDef(family: .digitalStorage, symbol: "PiB", factorToBase: pow(1024.0, 5)),

        // Mass (base: kg)
        "mg": UnitDef(family: .mass, symbol: "mg", factorToBase: 1e-6),
        "g": UnitDef(family: .mass, symbol: "g", factorToBase: 0.001),
        "gram": UnitDef(family: .mass, symbol: "g", factorToBase: 0.001),
        "grams": UnitDef(family: .mass, symbol: "g", factorToBase: 0.001),
        "kg": UnitDef(family: .mass, symbol: "kg", factorToBase: 1.0),
        "oz": UnitDef(family: .mass, symbol: "oz", factorToBase: 0.028349523125),
        "ounce": UnitDef(family: .mass, symbol: "oz", factorToBase: 0.028349523125),
        "ounces": UnitDef(family: .mass, symbol: "oz", factorToBase: 0.028349523125),
        "lb": UnitDef(family: .mass, symbol: "lb", factorToBase: 0.45359237),
        "lbs": UnitDef(family: .mass, symbol: "lb", factorToBase: 0.45359237),
        "pound": UnitDef(family: .mass, symbol: "lb", factorToBase: 0.45359237),
        "pounds": UnitDef(family: .mass, symbol: "lb", factorToBase: 0.45359237),

        // Time (base: seconds)
        "ms": UnitDef(family: .time, symbol: "ms", factorToBase: 0.001),
        "s": UnitDef(family: .time, symbol: "s", factorToBase: 1.0),
        "sec": UnitDef(family: .time, symbol: "s", factorToBase: 1.0),
        "secs": UnitDef(family: .time, symbol: "s", factorToBase: 1.0),
        "min": UnitDef(family: .time, symbol: "min", factorToBase: 60.0),
        "mins": UnitDef(family: .time, symbol: "min", factorToBase: 60.0),
        "h": UnitDef(family: .time, symbol: "h", factorToBase: 3600.0),
        "hr": UnitDef(family: .time, symbol: "h", factorToBase: 3600.0),
        "hrs": UnitDef(family: .time, symbol: "h", factorToBase: 3600.0),
        "d": UnitDef(family: .time, symbol: "d", factorToBase: 86400.0),
        "day": UnitDef(family: .time, symbol: "d", factorToBase: 86400.0),
        "days": UnitDef(family: .time, symbol: "d", factorToBase: 86400.0),

        // Volume (base: ml)
        "ml": UnitDef(family: .volume, symbol: "mL", factorToBase: 1.0),
        "l": UnitDef(family: .volume, symbol: "L", factorToBase: 1000.0),
        "liter": UnitDef(family: .volume, symbol: "L", factorToBase: 1000.0),
        "liters": UnitDef(family: .volume, symbol: "L", factorToBase: 1000.0),
        "floz": UnitDef(family: .volume, symbol: "fl oz", factorToBase: 29.5735295625),
        "cup": UnitDef(family: .volume, symbol: "cup", factorToBase: 236.5882365),
        "cups": UnitDef(family: .volume, symbol: "cup", factorToBase: 236.5882365),
        "gal": UnitDef(family: .volume, symbol: "gal", factorToBase: 3785.411784),
        "gallon": UnitDef(family: .volume, symbol: "gal", factorToBase: 3785.411784),
        "gallons": UnitDef(family: .volume, symbol: "gal", factorToBase: 3785.411784),
    ]

    private static let conversionRegex = try? NSRegularExpression(
        pattern: #"^\s*([+-]?(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d+)?)\s*°?\s*([a-zA-Z]+)\s+(?:to|in|as|->)\s+°?\s*([a-zA-Z]+)\s*$"#,
        options: [.caseInsensitive]
    )

    private static func evaluateUnitConversion(_ input: String) -> CalculatorEvaluation? {
        guard let regex = conversionRegex else { return nil }
        let nsRange = NSRange(input.startIndex..<input.endIndex, in: input)
        guard let match = regex.firstMatch(in: input, options: [], range: nsRange),
              let numRange = Range(match.range(at: 1), in: input),
              let fromRange = Range(match.range(at: 2), in: input),
              let toRange = Range(match.range(at: 3), in: input) else {
            return nil
        }

        let numText = input[numRange].replacingOccurrences(of: ",", with: "")
        guard let value = Double(numText), value.isFinite else { return nil }

        let fromKey = input[fromRange].lowercased()
        let toKey = input[toRange].lowercased()
        guard let fromUnit = unitTable[fromKey],
              let toUnit = unitTable[toKey],
              fromUnit.family == toUnit.family else {
            return nil
        }

        let converted: Double
        if fromUnit.family == .temperature {
            let celsius: Double = switch fromUnit.symbol {
            case "°F": (value - 32.0) * 5.0 / 9.0
            case "K": value - 273.15
            default: value
            }
            converted = switch toUnit.symbol {
            case "°F": celsius * 9.0 / 5.0 + 32.0
            case "K": celsius + 273.15
            default: celsius
            }
        } else {
            let base = value * fromUnit.factorToBase
            converted = base / toUnit.factorToBase
        }

        guard converted.isFinite else { return nil }
        let formatted = formatNumber(converted, isConversion: true)
        return CalculatorEvaluation(
            expression: input,
            value: converted,
            formattedValue: formatted,
            formattedResult: "\(formatted) \(toUnit.symbol)",
            kind: .unitConversion(fromSymbol: fromUnit.symbol, toSymbol: toUnit.symbol)
        )
    }

    // MARK: - Safe Recursive-Descent Math Parser

    private enum Token: Equatable {
        case number(Double)
        case identifier(String)
        case plus
        case minus
        case multiply
        case divide
        case power
        case percent
        case keywordOf
        case keywordMod
        case leftParen
        case rightParen
    }

    private struct EvalValue {
        let value: Double
        let isPercent: Bool
    }

    private static let commaNumberRegex = try? NSRegularExpression(pattern: #"^\d{1,3}(?:,\d{3})+(?:\.\d+)?$"#)

    private static func tokenize(_ input: String) -> (tokens: [Token], hasOperatorOrFunc: Bool)? {
        let chars = Array(input)
        var index = 0
        var tokens: [Token] = []
        var hasOperatorOrFunc = false

        while index < chars.count {
            let ch = chars[index]
            if ch.isWhitespace {
                index += 1
                continue
            }
            if ch.isNumber || (ch == "." && index + 1 < chars.count && chars[index + 1].isNumber) {
                let start = index
                while index < chars.count && (chars[index].isNumber || chars[index] == "." || chars[index] == ",") {
                    index += 1
                }
                let raw = String(chars[start..<index])
                let cleaned: String
                if raw.contains(",") {
                    guard let regex = commaNumberRegex,
                          regex.firstMatch(in: raw, options: [], range: NSRange(raw.startIndex..<raw.endIndex, in: raw)) != nil else {
                        return nil
                    }
                    cleaned = raw.replacingOccurrences(of: ",", with: "")
                } else {
                    cleaned = raw
                }
                guard let number = Double(cleaned), number.isFinite else { return nil }
                tokens.append(.number(number))
                continue
            }
            if ch.isLetter || ch == "π" {
                let start = index
                while index < chars.count && (chars[index].isLetter || chars[index] == "π") {
                    index += 1
                }
                let word = String(chars[start..<index]).lowercased()
                switch word {
                case "of":
                    tokens.append(.keywordOf)
                    hasOperatorOrFunc = true
                case "mod":
                    tokens.append(.keywordMod)
                    hasOperatorOrFunc = true
                case "pi", "π", "e":
                    tokens.append(.identifier(word))
                case "sqrt", "abs", "round", "floor", "ceil", "sin", "cos", "tan", "log", "ln":
                    tokens.append(.identifier(word))
                    hasOperatorOrFunc = true
                default:
                    return nil
                }
                continue
            }
            switch ch {
            case "+":
                tokens.append(.plus)
                hasOperatorOrFunc = true
            case "-", "−":
                tokens.append(.minus)
                hasOperatorOrFunc = true
            case "*", "×":
                if ch == "*" && index + 1 < chars.count && chars[index + 1] == "*" {
                    index += 1
                    tokens.append(.power)
                } else {
                    tokens.append(.multiply)
                }
                hasOperatorOrFunc = true
            case "/", "÷":
                tokens.append(.divide)
                hasOperatorOrFunc = true
            case "^":
                tokens.append(.power)
                hasOperatorOrFunc = true
            case "%":
                tokens.append(.percent)
                hasOperatorOrFunc = true
            case "(":
                tokens.append(.leftParen)
            case ")":
                tokens.append(.rightParen)
            default:
                return nil
            }
            index += 1
        }

        return (tokens, hasOperatorOrFunc)
    }

    private struct Parser {
        let tokens: [Token]
        var pos: Int = 0

        var current: Token? {
            pos < tokens.count ? tokens[pos] : nil
        }

        mutating func consume() -> Token? {
            guard pos < tokens.count else { return nil }
            let token = tokens[pos]
            pos += 1
            return token
        }

        mutating func parseExpression() -> EvalValue? {
            parseAddSub()
        }

        mutating func parseAddSub() -> EvalValue? {
            guard var lhs = parseMulDiv() else { return nil }
            while let op = current, op == .plus || op == .minus {
                _ = consume()
                guard let rhs = parseMulDiv() else { return nil }
                if rhs.isPercent && !lhs.isPercent {
                    let result = op == .plus ? lhs.value * (1.0 + rhs.value) : lhs.value * (1.0 - rhs.value)
                    lhs = EvalValue(value: result, isPercent: false)
                } else {
                    let result = op == .plus ? lhs.value + rhs.value : lhs.value - rhs.value
                    lhs = EvalValue(value: result, isPercent: lhs.isPercent && rhs.isPercent)
                }
            }
            return lhs
        }

        mutating func parseMulDiv() -> EvalValue? {
            guard var lhs = parsePower() else { return nil }
            while let op = current {
                switch op {
                case .multiply, .keywordOf:
                    _ = consume()
                    guard let rhs = parsePower() else { return nil }
                    lhs = EvalValue(value: lhs.value * rhs.value, isPercent: false)
                case .divide:
                    _ = consume()
                    guard let rhs = parsePower(), rhs.value != 0 else { return nil }
                    lhs = EvalValue(value: lhs.value / rhs.value, isPercent: false)
                case .keywordMod, .percent:
                    _ = consume()
                    guard let rhs = parsePower(), rhs.value != 0 else { return nil }
                    let rem = lhs.value.truncatingRemainder(dividingBy: rhs.value)
                    lhs = EvalValue(value: rem, isPercent: false)
                default:
                    return lhs
                }
            }
            return lhs
        }

        mutating func parsePower() -> EvalValue? {
            guard let base = parseUnary() else { return nil }
            if current == .power {
                _ = consume()
                guard let exponent = parsePower() else { return nil }
                let result = pow(base.value, exponent.value)
                guard result.isFinite else { return nil }
                return EvalValue(value: result, isPercent: false)
            }
            return base
        }

        mutating func parseUnary() -> EvalValue? {
            if current == .plus {
                _ = consume()
                return parseUnary()
            }
            if current == .minus {
                _ = consume()
                guard let val = parseUnary() else { return nil }
                return EvalValue(value: -val.value, isPercent: val.isPercent)
            }
            return parsePostfix()
        }

        mutating func parsePostfix() -> EvalValue? {
            guard var value = parsePrimary() else { return nil }
            while current == .percent {
                let nextAfterPercent = (pos + 1 < tokens.count) ? tokens[pos + 1] : nil
                let startsPrimary: Bool
                switch nextAfterPercent {
                case .number, .leftParen, .identifier:
                    startsPrimary = true
                default:
                    startsPrimary = false
                }
                if startsPrimary {
                    break
                }
                _ = consume()
                value = EvalValue(value: value.value / 100.0, isPercent: true)
            }
            return value
        }

        mutating func parsePrimary() -> EvalValue? {
            guard let token = consume() else { return nil }
            switch token {
            case .number(let n):
                return EvalValue(value: n, isPercent: false)
            case .identifier(let name):
                switch name {
                case "pi", "π":
                    return EvalValue(value: .pi, isPercent: false)
                case "e":
                    return EvalValue(value: M_E, isPercent: false)
                default:
                    guard current == .leftParen else { return nil }
                    _ = consume()
                    guard let arg = parseExpression(), current == .rightParen else { return nil }
                    _ = consume()
                    let result: Double
                    switch name {
                    case "sqrt":
                        guard arg.value >= 0 else { return nil }
                        result = sqrt(arg.value)
                    case "abs": result = abs(arg.value)
                    case "round": result = arg.value.rounded()
                    case "floor": result = floor(arg.value)
                    case "ceil": result = ceil(arg.value)
                    case "sin": result = sin(arg.value)
                    case "cos": result = cos(arg.value)
                    case "tan": result = tan(arg.value)
                    case "log":
                        guard arg.value > 0 else { return nil }
                        result = log10(arg.value)
                    case "ln":
                        guard arg.value > 0 else { return nil }
                        result = log(arg.value)
                    default:
                        return nil
                    }
                    guard result.isFinite else { return nil }
                    return EvalValue(value: result, isPercent: false)
                }
            case .leftParen:
                guard let inner = parseExpression(), current == .rightParen else { return nil }
                _ = consume()
                return inner
            default:
                return nil
            }
        }
    }

    private static func evaluateMathExpression(_ input: String) -> CalculatorEvaluation? {
        guard let lexed = tokenize(input), lexed.hasOperatorOrFunc, !lexed.tokens.isEmpty else {
            return nil
        }
        var parser = Parser(tokens: lexed.tokens)
        guard let result = parser.parseExpression(),
              parser.pos == parser.tokens.count,
              result.value.isFinite else {
            return nil
        }
        let formatted = formatNumber(result.value, isConversion: false)
        return CalculatorEvaluation(
            expression: input,
            value: result.value,
            formattedValue: formatted,
            formattedResult: formatted,
            kind: .math
        )
    }

    // MARK: - Formatting

    public static func formatNumber(_ value: Double, isConversion: Bool) -> String {
        if abs(value) < 1e-12 {
            return "0"
        }
        if abs(value - value.rounded()) < 1e-9 && abs(value) < 1e15 {
            return String(Int64(value.rounded()))
        }
        let decimals: Int
        if isConversion {
            decimals = abs(value) >= 1.0 ? 2 : 4
        } else {
            decimals = 6
        }
        var formatted = String(format: "%.\(decimals)f", value)
        while formatted.contains(".") && formatted.hasSuffix("0") {
            formatted.removeLast()
        }
        if formatted.hasSuffix(".") {
            formatted.removeLast()
        }
        return formatted
    }
}
