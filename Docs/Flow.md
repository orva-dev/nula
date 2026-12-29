# Nula - Desktop User Flow

```mermaid
flowchart TD
 launch --> restore{Readable session?}
 restore -->|Yes| workspace
 restore -->|First launch| setup[Choose search and appearance or skip] --> workspace
 restore -->|Damaged| recover[Keep backup slot, offer recovery]
 workspace --> tab[New tab or resume] --> address[⌘L]
 address --> action{Intent}
 action -->|Local result| switch[Select workspace, tab or command]
 action -->|URL or query| check{Allowed URL?}
 check -->|No| edit[Explain and correct] --> address
 check -->|Yes| shield[Strip tracking params + WebKit DFA] --> loading --> site
 loading --> failure[Show error and retry] --> loading
 site --> split[Compare with second tab ⌘⇧D]
 site --> request{Permission or download?}
 request -->|Allow| grant[Site access or chosen file]
 request -->|Deny| site
 site --> close{Private?}
 close -->|No| save[Debounced SQLite snapshot]
 close -->|Yes| discard[Discard non-persistent memory store]
```
