import Foundation

enum AppMetadata {
    static let displayName = "Tokei Pulse"
    static let releaseAssetBaseName = "TokeiPulse"
    static let version = "1.0.11"

    static let githubRepositorySlug = "byteStackForge/tokei"
    static let giteeRepositorySlug = "Engineer-Shuaishuai/tokei"
    static let developmentBranch = "personal/dev"

    static let upstreamRepositorySlug = "cclank/tokei"
    static let syncedUpstreamVersion = "v1.0.69"
    static let syncedUpstreamCommit = "a7a61256cbbf87207b327a33394fe98633116005"

    static let githubRepositoryURL = URL(string: "https://github.com/\(githubRepositorySlug)")!
    static let giteeRepositoryURL = URL(string: "https://gitee.com/\(giteeRepositorySlug)")!
    static let githubLatestWebURL = URL(
        string: "https://github.com/\(githubRepositorySlug)/releases/latest"
    )!
    static let githubLatestAPIURL = URL(
        string: "https://api.github.com/repos/\(githubRepositorySlug)/releases/latest"
    )!
    static let giteeLatestAPIURL = URL(
        string: "https://gitee.com/api/v5/repos/\(giteeRepositorySlug)/releases/latest"
    )!
    static let skillURL = URL(
        string: "https://raw.githubusercontent.com/\(githubRepositorySlug)/\(developmentBranch)/skills/tokei-setup.md"
    )!

    static func releaseAssetName(for tag: String) -> String {
        "\(releaseAssetBaseName)-\(tag).dmg"
    }

    static func releaseChecksumAssetName(for tag: String) -> String {
        releaseAssetName(for: tag) + ".sha256"
    }

    static func githubDownloadURL(for tag: String) -> URL? {
        releaseDownloadURL(host: "github.com", repository: githubRepositorySlug, tag: tag)
    }

    static func giteeDownloadURL(for tag: String) -> URL? {
        releaseDownloadURL(host: "gitee.com", repository: giteeRepositorySlug, tag: tag)
    }

    static func githubChecksumURL(for tag: String) -> URL? {
        githubDownloadURL(for: tag)?.appendingPathExtension("sha256")
    }

    static func giteeChecksumURL(for tag: String) -> URL? {
        giteeDownloadURL(for: tag)?.appendingPathExtension("sha256")
    }

    private static func releaseDownloadURL(
        host: String,
        repository: String,
        tag: String
    ) -> URL? {
        guard let encodedTag = encodePathComponent(tag),
              let encodedAsset = encodePathComponent(releaseAssetName(for: tag)) else {
            return nil
        }
        return URL(
            string: "https://\(host)/\(repository)/releases/download/\(encodedTag)/\(encodedAsset)"
        )
    }

    private static func encodePathComponent(_ value: String) -> String? {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/?#")
        return value.addingPercentEncoding(withAllowedCharacters: allowed)
    }
}
