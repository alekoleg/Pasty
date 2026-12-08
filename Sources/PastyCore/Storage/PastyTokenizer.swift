import GRDB

/// unicode61 плюс замена «ё» на «е»: запрос «счет» находит «Счёт», и наоборот.
final class PastyTokenizer: FTS5WrapperTokenizer {
    static let name = "pasty"
    let wrappedTokenizer: any FTS5Tokenizer

    init(db: Database, arguments: [String]) throws {
        wrappedTokenizer = try db.makeTokenizer(.unicode61())
    }

    func accept(token: String, flags: FTS5TokenFlags, for tokenization: FTS5Tokenization,
                tokenCallback: FTS5WrapperTokenCallback) throws {
        try tokenCallback(token.replacingOccurrences(of: "ё", with: "е"), flags)
    }
}
