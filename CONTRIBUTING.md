# Contributing to Nula

Nula is released under the [MIT License](LICENSE). Contributions, bug reports, and pull requests are welcome.

## Guidelines

- Read [ARCHITECTURE.md](ARCHITECTURE.md) before making structural changes. Keep English and Russian localizations, accessibility labels, and private browsing isolation intact.
- Treat websites, imported bookmarks, extensions, and test fixtures as untrusted input. Stick to native macOS frameworks and avoid adding external SwiftPM dependencies.
- Keep `WKContentRuleList` patterns strictly disjunction-free (WebKit rejects `|` alternation in `url-filter` regexes) and verify rule compilation with `swift test`.
- Never include personal browser profiles, cookies, bookmarks, or local user paths in commits or test fixtures.
- Before opening a PR, run:

```bash
swift test
swift build -c release
```

Describe what changed, the commands run, and any manual UI verification performed.
