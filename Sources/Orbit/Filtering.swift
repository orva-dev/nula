import WebKit
import Foundation

/// Orbit's zero-overhead native WebKit content blocker (compiled to C++ DFA bytecode — 0.00ms JS runtime cost).
/// Covers ads, analytics, session replay, crash/error telemetry, social pixels, and OEM trackers without breaking sites.
enum OrbitFilter {
    static let version = 2

    static let thirdParty: [String] = [
        // Google Ads, Analytics & Telemetry
        "doubleclick.net",
        "google-analytics.com",
        "googlesyndication.com",
        "googleadservices.com",
        "googletagmanager.com",
        "googletagservices.com",
        "adservice.google.com",
        "analytics.google.com",
        "app-measurement.com",
        "click.googleanalytics.com",
        "ads.youtube.com",
        "2mdn.net",
        // Amazon & Major Programmatic Ad Networks
        "amazon-adsystem.com",
        "adtago.s3.amazonaws.com",
        "advice-ads.s3.amazonaws.com",
        "analytics.s3.amazonaws.com",
        "analyticsengine.s3.amazonaws.com",
        "media.net",
        "criteo.com",
        "criteo.net",
        "taboola.com",
        "outbrain.com",
        "adnxs.com",
        "pubmatic.com",
        "rubiconproject.com",
        "openx.net",
        "casalemedia.com",
        "adroll.com",
        "adsrvr.org",
        "smartadserver.com",
        "adform.net",
        "mgid.com",
        "revcontent.com",
        "popads.net",
        "propellerads.com",
        "adcolony.com",
        "unityads.unity3d.com",
        // Yandex, VK & CIS Ads / Trackers (strictly ad/metric subdomains; never root portals)
        "adfox.yandex.ru",
        "adfstat.yandex.ru",
        "an.yandex.ru",
        "appmetrica.yandex.ru",
        "metrika.yandex.ru",
        "mc.yandex.ru",
        "mc.yandex.com",
        "offerwall.yandex.net",
        "extmaps-api.yandex.net",
        "top-fwz1.mail.ru",
        "ad.mail.ru",
        "target.my.com",
        "counter.yadro.ru",
        "top100.rambler.ru",
        // Social Pixels & Trackers
        "connect.facebook.net",
        "pixel.facebook.com",
        "an.facebook.com",
        "ads-api.tiktok.com",
        "ads-sg.tiktok.com",
        "ads.tiktok.com",
        "analytics-sg.tiktok.com",
        "analytics.tiktok.com",
        "business-api.tiktok.com",
        "log.byteoversea.com",
        "ads-api.twitter.com",
        "static.ads-twitter.com",
        "ads.linkedin.com",
        "px.ads.linkedin.com",
        "analytics.pointdrive.linkedin.com",
        "ads.pinterest.com",
        "analytics.pinterest.com",
        "log.pinterest.com",
        "trk.pinterest.com",
        "events.reddit.com",
        "events.redditmedia.com",
        "alb.reddit.com",
        "sc-static.net",
        // Yahoo Ads & Telemetry
        "ads.yahoo.com",
        "adtech.yahooinc.com",
        "analytics.query.yahoo.com",
        "analytics.yahoo.com",
        "gemini.yahoo.com",
        "geo.yahoo.com",
        "log.fc.yahoo.com",
        "partnerads.ysm.yahoo.com",
        "udc.yahoo.com",
        "udcm.yahoo.com",
        // Behavior Analytics, Heatmaps & Session Replay
        "hotjar.com",
        "hotjar.io",
        "mouseflow.com",
        "luckyorange.com",
        "luckyorange.net",
        "freshmarketer.com",
        "clarity.ms",
        "fullstory.com",
        "mixpanel.com",
        "amplitude.com",
        "segment.io",
        "segment.com",
        "heap.io",
        "heapanalytics.com",
        "crazyegg.com",
        "scorecardresearch.com",
        "quantserve.com",
        "newrelic.com",
        "nr-data.net",
        "stats.wp.com",
        "pixel.wp.com",
        "matomo.cloud",
        "posthog.com",
        // Error & Crash Telemetry Trackers
        "sentry-cdn.com",
        "getsentry.com",
        "sentry.io",
        "bugsnag.com",
        "d2wy8f7a9ursnm.cloudfront.net",
        "rollbar.com",
        // Attribution & Marketing Trackers
        "branch.io",
        "appsflyer.com",
        "adjust.com",
        "braze.com",
        "onesignal.com",
        "optimizely.com",
        "chartbeat.com",
        "chartbeat.net",
        "omtrdc.net",
        "demdex.net",
        "2o7.net",
        // OEM & OS Telemetry
        "iadsdk.apple.com",
        "api-adservices.apple.com",
        "books-analytics-events.apple.com",
        "notes-analytics-events.apple.com",
        "weather-analytics-events.apple.com",
        "metrics.icloud.com",
        "metrics.mzstatic.com",
        "samsungads.com",
        "nmetrics.samsung.com",
        "smetrics.samsung.com",
        "analytics-api.samsunghealthcn.com",
        "api.ad.xiaomi.com",
        "sdkconfig.ad.xiaomi.com",
        "sdkconfig.ad.intl.xiaomi.com",
        "data.mistat.xiaomi.com",
        "data.mistat.rus.xiaomi.com",
        "data.mistat.india.xiaomi.com",
        "tracking.rus.miui.com",
        "adsfs.oppomobile.com",
        "adx.ads.oppomobile.com",
        "ck.ads.oppomobile.com",
        "data.ads.oppomobile.com",
        "bdapi-ads.realmemobile.com",
        "bdapi-in-ads.realmemobile.com",
        "iot-eu-logser.realme.com",
        "iot-logser.realme.com",
        "click.oneplus.cn",
        "open.oneplus.net",
        "grs.hicloud.com",
        "logbak.hicloud.com",
        "logservice.hicloud.com",
        "logservice1.hicloud.com",
        "metrics.data.hicloud.com",
        "metrics2.data.hicloud.com"
    ]

    /// Known URL click-ID and UTM tracking query parameters stripped transparently before navigation.
    static let trackingQueryParams: Set<String> = [
        "utm_source", "utm_medium", "utm_campaign", "utm_term", "utm_content", "utm_id", "utm_reader",
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "yclid", "ymclid", "_openstat",
        "mc_cid", "mc_eid", "igshid", "msclkid", "ttclid", "twclid", "ref_src", "ref_url",
        "vero_id", "oly_enc_id", "oly_anon_id", "__s", "s_cid"
    ]

    static func stripTrackingParameters(from url: URL) -> URL {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems, !items.isEmpty else { return url }
        let filtered = items.filter { !trackingQueryParams.contains($0.name.lowercased()) }
        guard filtered.count != items.count else { return url }
        components.queryItems = filtered.isEmpty ? nil : filtered
        return components.url ?? url
    }

    static func domain(_ line: String) -> String? {
        let host = line.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !host.isEmpty, host.utf8.count <= 253,
              host.split(separator: ".", omittingEmptySubsequences: false).allSatisfy({
                  (1...63).contains($0.count) && $0.first != "-" && $0.last != "-" &&
                  $0.utf8.allSatisfy { (97...122).contains($0) || (48...57).contains($0) || $0 == 45 }
              }) else { return nil }
        return host
    }

    static func encode(_ profile: Profile) throws -> (String, Bool) {
        let lines = profile.rules.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty && !$0.hasPrefix("#") }
        let hosts = lines.prefix(1000).compactMap(domain)
        let exceptions = profile.exceptions.prefix(1000).compactMap(domain)
        var items = [[String: Any]]()
        func block(_ name: String, thirdPartyOnly: Bool) {
            let escaped = name.replacingOccurrences(of: ".", with: "\\.")
            var trigger: [String: Any] = ["url-filter": "^https?://([^/]+\\.)?" + escaped + "[:/]"]
            if !exceptions.isEmpty { trigger["unless-domain"] = exceptions }
            if thirdPartyOnly { trigger["load-type"] = ["third-party"] }
            items.append(["trigger": trigger, "action": ["type": "block"]])
        }
        for host in thirdParty { block(host, thirdPartyOnly: true) }
        for host in Set(hosts).sorted() { block(host, thirdPartyOnly: false) }
        let json = try JSONSerialization.data(withJSONObject: items, options: [.sortedKeys])
        return (String(decoding: json, as: UTF8.self),
                hosts.count != lines.count || exceptions.count != profile.exceptions.count)
    }

    /// Native WebKit C++ cosmetic & ad-asset shield (fast Bloom-filter exact class/ID selectors ONLY — 0ms Speedometer penalty!).
    static func encodeCosmeticShield(exceptions rawExceptions: [String] = []) throws -> String {
        let exceptions = rawExceptions.prefix(1000).compactMap(domain)
        var items = [[String: Any]]()

        // 1. Ad script, banner & tracking pixel URL patterns (strictly disjunction-free for WebKit C++ DFA)
        let adURLPatterns = [
            "^https?://[^/]+/ads/",
            "^https?://[^/]+/.*/ads/",
            "^https?://[^/]+/.*/adserv",
            "^https?://[^/]+/.*/pagead/",
            "^https?://[^/]+/.*/adframe",
            "^https?://[^/]+/.*banner_ads",
            "^https?://[^/]+/.*ads_banner",
            "^https?://[^/]+/.*ad-banner",
            "^https?://[^/]+/.*advertising_ads",
            "^https?://[^/]+/.*/advert",
            "^https?://[^/]+/.*/ads\\.js",
            "^https?://[^/]+/.*/adverts\\.js",
            "^https?://[^/]+/.*/pagead\\.js",
            "^https?://[^/]+/.*/popunder\\.js",
            "^https?://[^/]+/.*/prebid\\.js",
            "^https?://[^/]+/.*/fbevents\\.js",
            "^https?://[^/]+/.*bugsnag.*\\.js",
            "^https?://[^/]+/.*/ads\\.gif",
            "^https?://[^/]+/.*/banner\\.gif",
            "^https?://[^/]+/.*/pixel\\.gif",
            "^https?://[^/]+/.*/tracking\\.gif",
            "^https?://[^/]+/.*/ad\\.swf",
            "^https?://[^/]+/.*/banner\\.swf"
        ]
        for pattern in adURLPatterns {
            var trigger: [String: Any] = [
                "url-filter": pattern,
                "resource-type": ["script", "image", "raw", "media", "document"]
            ]
            if !exceptions.isEmpty { trigger["unless-domain"] = exceptions }
            items.append(["trigger": trigger, "action": ["type": "block"]])
        }

        // 2. Native WebKit CSS display-none (strictly exact class/ID/tag selectors — zero [class*=] slow substring scans!)
        let cosmeticSelectors = [
            ".adbox", ".adsbox", ".textads", ".textAd", ".ad-banner", ".banner-ads",
            ".pub_300x250", ".pub_300x250m", ".pub_728x90", ".ads-banner", ".ad-container",
            "#ad-banner", "#ad-container", "#ads-wrapper", "ins.adsbygoogle",
            "#onetrust-consent-sdk", ".fc-consent-root", ".qc-cmp2-container",
            "ytd-promoted-sparkles-web-renderer", "ytd-display-ad-renderer", ".ytd-banner-promo-renderer"
        ].joined(separator: ", ")

        var cssTrigger: [String: Any] = ["url-filter": "^https?://"]
        if !exceptions.isEmpty { cssTrigger["unless-domain"] = exceptions }
        items.append([
            "trigger": cssTrigger,
            "action": ["type": "css-display-none", "selector": cosmeticSelectors]
        ])

        let json = try JSONSerialization.data(withJSONObject: items, options: [.sortedKeys])
        return String(decoding: json, as: UTF8.self)
    }
}

@MainActor func compileRules(_ profile: Profile, completion: @escaping (WKContentRuleList?, String?) -> Void) {
    guard profile.blocking else { completion(nil, nil); return }
    do {
        let (json, skipped) = try OrbitFilter.encode(profile)
        let note = skipped ? tr("Skipped invalid or excess domains. Enter up to 1,000 ASCII hosts, one per line.",
                                "Пропущены неверные или лишние домены. До 1000 адресов в ASCII, по одному в строке.") : nil
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "dev.orva.orbit.v\(OrbitFilter.version).\(profile.id.uuidString)",
            encodedContentRuleList: json
        ) { rules, error in completion(rules, error?.localizedDescription ?? note) }
    } catch { completion(nil, error.localizedDescription) }
}

@MainActor func compileCosmeticShield(_ profile: Profile, completion: @escaping (WKContentRuleList?) -> Void) {
    guard profile.blocking else { completion(nil); return }
    do {
        let json = try OrbitFilter.encodeCosmeticShield(exceptions: profile.exceptions)
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "dev.orva.orbit.cosmetic.v\(OrbitFilter.version).\(profile.id.uuidString)",
            encodedContentRuleList: json
        ) { rules, _ in completion(rules) }
    } catch { completion(nil) }
}
