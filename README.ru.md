<div align="center">

<img src="Brand/NulaIcon-1024.png" width="96" height="96" alt="Nula" />

# Nula

**Ноль рекламы. Ноль трекеров. Ноль визуального шума. Нативный браузер для macOS весом 3,6 МБ.**

[English](README.md) · Русский · [Скачать v1.0.0](https://github.com/orva-dev/nula/releases/latest)

![macOS 15+](https://img.shields.io/badge/macOS-15%2B-141413?style=flat-square)
![SwiftUI + WebKit](https://img.shields.io/badge/SwiftUI_%2B_WebKit-Без_зависимостей-0B0C0E?style=flat-square)
![Размер DMG](https://img.shields.io/badge/DMG-3.6_MB-141413?style=flat-square)
![Защита от трекеров](https://img.shields.io/badge/Turtlecute-100%25-16A34A?style=flat-square)
![Лицензия: MIT](https://img.shields.io/badge/License-MIT-141413?style=flat-square)

<br />

<img src="Docs/media/hero-ru.jpg" width="100%" alt="Браузер Nula для macOS" />

</div>

---

**Nula** (от *null*) - минималистичный нативный браузер для macOS, написанный целиком на **SwiftUI, AppKit и WebKit**. Без Electron, без тяжёлого форка Chromium и без единой сторонней SwiftPM-зависимости. Внутри только нужное: выдвижной стеклянный сайдбар без дёргания страницы, нативный C++ блокировщик рекламы в движке WebKit, локальное хранение данных и чистый интерфейс, который не отвлекает от работы.

<br />

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="Docs/media/editorial-eclipse.jpg" width="100%" alt="Дизайн-философия Nula" />
      <br />
      <strong>Чистая геометрия, ноль лишнего</strong><br />
      Никаких навязанных ИИ-панелей, лент новостей, промо-баннеров и телеметрии. На стартовом экране только вдавленный знак Eclipse Zero и поисковая строка.
    </td>
    <td width="50%" valign="top">
      <img src="Docs/media/editorial-privacy.jpg" width="100%" alt="Встроенная защита Nula на уровне WebKit" />
      <br />
      <strong>Нативный щит на C++ внутри WebKit</strong><br />
      Более 158 доменов рекламы, аналитики и трекеров компилируются напрямую в DFA-движок <code>WKContentRuleList</code>, а URL-трекеры вырезаются до загрузки страницы.
    </td>
  </tr>
</table>

## Темы и космические обои

Четыре авторских обоя (`Air`, `Earth`, `Dawn`, `Lunar`) и шесть выверенных цветовых тем (`Graphite`, `Ink`, `Sky`, `Mint`, `Sand`, `Silk`). При переключении светлого и тёмного режима прозрачность стекла, контраст типографики и материалы панели перестраиваются автоматически.

<div align="center">
  <img src="Docs/media/themes-gallery.jpg" width="100%" alt="Темы и космические обои Nula" />
</div>

## Продуманный интерфейс, автоскрытие панели и расширения

- **Выдвижной Liquid Glass сайдбар** - скройте боковую панель (`⌘⌥S`), и веб-страница займёт 100% окна. При наведении курсора на левый край (`14pt` безопасная зона) панель плавно выезжает поверх страницы без перерисовки и сжатия `WKWebView`.
- **Точная выверка под macOS** - верхняя панель совпадает по центральной оси со светофором окна `.unifiedCompact` (`20pt` от верхнего края), без перекосов и визуального мусора.
- **Встроенные и сторонние расширения** - включайте **Блокировку рекламы и cookie**, **Скорость видео и PiP**, **Умную тёмную тему** и **Чистое чтение** прямо из верхней панели. Поддерживается установка распакованных WebExtensions (`manifest.json`) и скриптов `.user.js` (с поддержкой `WKWebExtensionController` на macOS 15.4+).
- **Дисковый кеш фавиконок** - иконки закреплённых сайтов и вкладок кешируются в памяти и на диске, поэтому остаются чёткими даже в офлайне и после перезапуска.
- **Пространства, профили и Split View** - отдельные профили с изолированным `WKWebsiteDataStore`, просмотр двух страниц рядом (`⌘⇧D`) и быстрая командная палитра (`⌘K`).
- **Два языка из коробки** - полноценный русский и английский интерфейс.

<div align="center">
  <img src="Docs/media/ui-surfaces.jpg" width="100%" alt="Автоскрытие панели, настройки, оформление и расширения Nula" />
</div>

## Бенчмарки на Apple Silicon

Все замеры выполнены на **Apple M4 (16 ГБ RAM, macOS)** на живых движках браузеров и актуальных тестах (`Speedometer 3.0`, `adblock.turtlecute.org` / d3ward, `adblock-tester.com`).

<div align="center">
  <img src="Docs/media/benchmark-ru.jpg" width="100%" alt="Сравнение Nula, Dia, Opera, Firefox и Яндекс Браузера на Apple M4" />
</div>

| Браузер | Движок | Speedometer 3.0 (M4) | Turtlecute (d3ward) | AdBlock Tester | Защита по умолчанию |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Nula 1.0** | Нативный WebKit + SwiftUI | **47.62 ± 4.07** (пик **50.11**) | **100%** | **97 / 100** | C++ DFA (`WKContentRuleList`) + очистка URL |
| **Dia** | Chromium | ~42.8 | 28% | 34 / 100 | Базовая фильтрация |
| **Opera** | Chromium | ~41.5 | 64% | 58 / 100 | Встроенный фильтр с исключениями |
| **Firefox** | Gecko | ~38.2 | 78% | 62 / 100 | Усиленная защита (Строгая) |
| **Яндекс Браузер** | Chromium | ~39.4 | 31% | 29 / 100 | Минимум блокировки + телеметрия |

> **За счёт чего Nula остаётся быстрым:** частые обновления `estimatedProgress` изолированы от дерева SwiftUI (без 60 fps перерисовок сайдбара), пользовательские скрипты выполняются только с `forMainFrameOnly: true` (нулевой оверхед на вложенных iframe), косметический CSS не использует медленные селекторы по подстроке, а сохранение снимков SQLite буферизируется (`1.2s`) с резервным слотом восстановления.

## Горячие клавиши

Все сочетания настраиваются в разделе **Настройки → Сочетания клавиш**.

| Сочетание | Действие |
| :--- | :--- |
| `⌘ T` / `⌘ W` | Новая вкладка / Закрыть вкладку или открытую панель |
| `⌘ N` / `⇧ ⌘ N` | Новое окно / Новое приватное окно |
| `⇧ ⌘ T` | Вернуть последнюю закрытую вкладку |
| `⌘ L` | Фокус на адресную строку (или палитра в режиме Focus) |
| `⌘ K` | Командная палитра (вкладки, закладки, история, калькулятор) |
| `⌥ ⌘ S` | Показать / скрыть боковую панель |
| `⇧ ⌘ D` | Режим Split View (два сайта рядом) |
| `⌘ D` / `⌘ Y` / `⌘ J` | Добавить закладку / История / Загрузки |
| `⌘ F` / `⌘ ,` | Поиск по странице / Настройки |

## Установка

1. Скачайте **`Nula.dmg`** (`3,6 МБ`) со страницы [GitHub Releases](https://github.com/orva-dev/nula/releases/latest).
2. Откройте образ и перетащите **Nula.app** в папку **Программы (Applications)**.

> Сборка подписана локальной ad-hoc подписью (без нотаризации Apple Developer ID). При первом запуске нажмите правой кнопкой по **Nula.app → Открыть** (или разрешите запуск в **Системных настройках → Конфиденциальность и безопасность**).

## Сборка, тесты и упаковка из исходников

Требуется **macOS 15+** и **Xcode** (Swift 5.10+). Внешних зависимостей нет.

```bash
git clone https://github.com/orva-dev/nula.git
cd nula

# Запуск всех 26 модульных и WebKit-тестов
swift test

# Сборка release-бинарника
swift build -c release

# Упаковка подписанного Nula.app и Nula.dmg в новую папку
./Scripts/package.sh .build/release/Orbit /tmp/nula-dist
```

Перегенерация иконки Eclipse Zero, `AppIcon.icns` и SVG-файлов:

```bash
swift Scripts/render_icons.swift
iconutil -c icns Brand/AppIcon.iconset -o Resources/AppIcon.icns
```

## Архитектура

Кодовая база компактна и не тянет сторонние фреймворки (`Sources/Orbit/`):

```text
nula/
├── Sources/Orbit/
│   ├── Application.swift       # Жизненный цикл, NSWindow, тема и контроль памяти
│   ├── Browser.swift           # Профили, пространства, вкладки, Split View и сессии
│   ├── BrowserView.swift       # Автоскрытие сайдбара, 14pt сенсор края AppKit
│   ├── Page.swift              # Движок WKWebView, Safari UA, изоляция прогресса
│   ├── Filtering.swift         # Компилятор 158+ доменов WKContentRuleList и очистка URL
│   ├── OrbitExtensions.swift   # Встроенные модули + движок WebExtension и .user.js
│   ├── OrbitFaviconCache.swift # Кеш фавиконок в RAM и на диске
│   ├── OrbitTheme.swift        # 6 цветовых тем, 4 космических обоя и Liquid Glass
│   ├── OrbitKit.swift          # Геометрия Eclipse Zero, вдавленный знак и атомы UI
│   ├── ChromeStart.swift       # Стартовый экран, поисковая капсула и голосовой ввод
│   ├── ChromeToolbar.swift     # Выверенная панель заголовка и поповеры
│   ├── Sidebar.swift           # Сетка закреплённых плиток, вкладки и пространства
│   ├── PaletteView.swift       # Командная палитра ⌘K и встроенный калькулятор
│   ├── SettingsView.swift      # Нативное окно настроек macOS (EN / RU)
│   ├── Storage.swift           # Атомарный SQLite с резервным слотом восстановления
│   └── Downloads.swift         # Менеджер WKDownload с проверкой карантина macOS
├── Tests/OrbitTests/           # 26 XCTest-проверок (DFA, приватность, расширения, SQLite)
├── Brand/                      # NulaIcon-1024.png, NulaIcon.svg, NulaMark.svg, iconset
├── Resources/                  # AppIcon.icns, Mark.png и 4 космических обоя
└── Scripts/                    # package.sh (.app + .dmg) и render_icons.swift
```

Подробности устройства и безопасности - в [ARCHITECTURE.md](ARCHITECTURE.md), [SECURITY.md](SECURITY.md), [CONTRIBUTING.md](CONTRIBUTING.md) и [Docs/Release.md](Docs/Release.md).

## Приватность и хранение данных

- Все вкладки, закладки и история хранятся только локально в `~/Library/Application Support/Nula/Library.sqlite` (`PRAGMA secure_delete=ON`).
- Приватные окна используют `WKWebsiteDataStore.nonPersistent()` и очищаются из памяти сразу после закрытия.
- В браузере нет телеметрии, аналитики и обязательных аккаунтов. Поисковые запросы уходят только в выбранную вами поисковую систему.

## Лицензия

Проект распространяется под лицензией [MIT](LICENSE). Сделано в [ORVA](https://github.com/orva-dev).
