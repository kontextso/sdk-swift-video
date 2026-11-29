/// The ad server's error body (JSON:API-shaped, see the API's Common page). Each item's fields are
/// decoded leniently: a missing, null or wrongly typed field is `nil`, so an item with less than the
/// contract still reaches the log. The list itself is not: an entry that is not an object fails the
/// whole body, and the client then reports the HTTP status alone, which still decides everything. The
/// SDK acts on no code today; the item goes to the log as its `title` and `detail`, else its `code`.
struct ErrorResponse: Decodable, Sendable {
    struct Item: Decodable, Sendable {
        let status: String?
        let code: String?
        /// A short human-readable summary, for the log.
        let title: String?
        let detail: String?

        /// The item as one log phrase; `nil` when the server sent none of the three. The title is the kind of
        /// problem and the detail what is wrong this time (the field of a refused request), so both are shown,
        /// `title: detail`; the code stands in when there is neither. An empty title is shown as it is, on
        /// purpose: the contract always sets `title`, so an empty one is a server bug the log should show.
        /// The SDK decides nothing on this text; the status and the item stay intact for anyone reading.
        var summary: String? {
            guard let title, let detail else { return title ?? detail ?? code }
            return "\(title): \(detail)"
        }

        private enum CodingKeys: String, CodingKey {
            case status, code, title, detail
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            status = try? container.decodeIfPresent(String.self, forKey: .status)
            code = try? container.decodeIfPresent(String.self, forKey: .code)
            title = try? container.decodeIfPresent(String.self, forKey: .title)
            detail = try? container.decodeIfPresent(String.self, forKey: .detail)
        }
    }

    let errors: [Item]
}
