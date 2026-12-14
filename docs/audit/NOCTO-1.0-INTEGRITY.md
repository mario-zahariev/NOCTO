# NOCTO 1.0 · Total Integrity Audit

> Historical evidence for the original branch. The integrated candidate combines #80 and #81. The permanent NOCTOSecurityUI scheme runs catalogue and permission tests. See [current architecture](../ARCHITECTURE.md) and checks on the integration PR for current behavior and results.

## База и граници

База: [PR #81 / 2a238fcf1f8abf121ac76081bdc8b304cd801fb0](https://github.com/mario-zahariev/NOCTO/tree/2a238fcf1f8abf121ac76081bdc8b304cd801fb0); оригиналните [проверки](https://github.com/mario-zahariev/NOCTO/actions/runs/48954888147) са успешни. Провереният main при старта е `72590e0d61c64b3978d19dcc337ecbe74c29c127`. #78 и #79 са отделни dependency PR, #80 е отделен release/privacy PR. Няма отворени Issues при началната проверка. Нито един от тези PR не е сливан. Този одит е самостоятелен draft върху #81, не сливане, TASK 02 или Reality Layer Phase B.

Архивът от успешното заснемане [на d0bf91e](https://github.com/mario-zahariev/NOCTO/actions/runs/48952560711) документира **предишните 55 записа**, не резултата от този одит. За новия build отделните действия съдържат SHA, iOS runtime, модел, permission state, PNG и test summary. Скрийншотите на каталога не са snapshot базите от CI. Изпълнените и непроведените проверки се разграничават във финалния отчет.

## Регистър

| ID | Приоритет | Код / доказателство от базата | Причина и въздействие | Корекция и проверка |
|---|---|---|---|---|
| CAT-01 | P1 | `venues.json`; `scripts/validate_venues_json.py` | 55 вместо 50; старият минимум не открива дрейф на брой или резерв | 50 активни, 16 резерва + 1 задържан; 67 източникови и фотографски ID. Регресии за 49/51, пропуснат и дублиран резерв, Swift decode на точно 50. |
| CAT-02 | P2 | `docs/catalog/editorial-review.json`: SODA, Rooftop59, FOMO | Объркан източник на дата, повторно използвана обява и непълна жанрова атрибуция | Два проследими източника с точна дата и съгласувано жанрово описание. Не измерваме посещаемост. |
| FAV-01 | P1 | `NOCTO/ContentView.swift:52`, `NOCTO/FavoritesView.swift:10` | Профил брои суровия UUID набор; Favorites показва пресечението с каталога | Един общ филтър, без изтриване или мигриране на UUID. Hosted регресия: пази активния и недостъпния ID, показва само активния. |
| UX-01 | P2 | `NOCTO/FavoritesView.swift:19`, `NOCTO/AllVenuesMapView.swift:17–20` | Текст обещава запазване от маркер, но маркерите нямат това действие | Точен empty-state текст; няма нов map workflow. |
| AX-01 | P2 | `NOCTO/VenueCard.swift:24–33`, `NOCTO/VenueDetailView.swift:162–171` | Рисуваните кръгове 32/42 pt са и зоните за докосване | Активна зона ≥44 pt в редакторския интерфейс; запазен размер на пиктограмите. UI тест на детайла. [Apple HIG: Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons). |
| AX-02 | P3 | `NOCTO/MicroFeedback.swift:7–16` | Микро мащабирането не чете Reduce Motion | Изключва се при включена настройка; физическа проверка остава. |
| AX-03 | P1 | iPhone 17e, iOS 26.5, `91d0a82`, кадри 05/06 | Максималният Dynamic Type отрязва подзаглавието, иконите пресичат текста на карта, а символът в графиката застава зад текста | Разрастващ се hero, мащабируема колона за икони, символът е скрит в accessibility размер. Повторно заснемане и проверка на многоредовото подзаглавие. |
| LOC-01 | P2 | `NOCTO/ContentView.swift:64`, `NOCTO/LocationManager.swift:18–33` | Два пътя за `requestLocation` на предварително разрешен старт | Еднократно за текущ период на разрешение; чисти кеша при отнемане. Отказана локация се покрива от UI сценария; промяна от Settings не е равнозначна на този тест. |
| PRIV-01 | P1 | `NOCTO/FavoritesManager.swift`, app Resources | Собствените приложни UserDefaults нямат required-reason декларация в базовия bundle | `PrivacyInfo.xcprivacy` с CA92.1 в app Resources. В доказателствения build се проверява пакетираният plist. Нужен е и подписан архив/combined privacy report. [Apple TN3183](https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest). |
| DOC-01 | P2 | README, Architecture, Product Bible, Architecture Atlas, каталог | Остарели твърдения за видим Pulse, структура, брой и CI | Актуализирани текущи документи; оригиналният 54+13 пакет, бившият 55 runtime и 2035 са отделни исторически/визионерски артефакти. |
| IMG-01 | P1, остава за Release | `docs/catalog/photography-rights.json` | 0 удостоверени права за всички 50 активни | Само означена графика на NOCTO; няма внесени снимки или изпратени заявки. Самодекларирана онлайн галерия не е лиценз. |
| NAV-01 | P2, остава | `NOCTO/AllVenuesMapView.swift`; базовите PNG | Плътни маркери; обзорната карта не води към детайл. 43 ориентировъчни и 6 скрити пина не удостоверяват вход. | Потребителят чете адреса в детайла; ориентирът предлага търсене, не точна навигация. Не се въвежда нова архитектура/кластеризация. |

Анатомия/наблюдения: четим тъмен базов контраст, статична композиция, системна плаваща лента (не собствен Liquid Glass), плътен картографски изглед и натрупани контейнери. Сайтът „After Dark“ е историческа референция: започва от намерение и контури, не е копие на текущия iOS build. Разликовото дизайнерско решение остава в TASK 02. [Apple: Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass).

За млада аудитория са тестируеми задачи, не демографски внушения: намери място, разбери музиката и несигурния час, запази го, отвори адреса и намери същото място след рестарт. Не е правено качествено потребителско изследване или измерване на Gen Z посещаемост.

## Проверки и повторение

На MacBook Air M1: изтегли точния ref на одитния Draft PR в локалния си checkout, отвори `NOCTO.xcodeproj` с Xcode 26.6 (CI SDK), избери схема `NOCTO` и наличен iOS 26.5 симулатор. Няма промяна на deployment target. Ако локалният Xcode не е избран, провери `xcode-select -p` и `xcodebuild -version`.

```bash
python3 scripts/validate_venues_json.py
python3 -m unittest discover -s scripts/tests -v
swift test --disable-automatic-resolution
xcodebuild -project NOCTO.xcodeproj -scheme NOCTO -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -disableAutomaticPackageResolution build
```

Отделният audit workflow временно монтира UI test target на своя runner; не изменя продукционната Xcode схема. Активните 50 записа се сравняват байт по байт с ресурса в инсталирания bundle. Сигурността остава в съществуващите Gitleaks, Semgrep, Firebase detachment и action pinning. Офлайн декодирането не е офлайн Apple Maps; не представяме плочки, търсене и маршрут като работещи без мрежа.

Преди App Store на физически iPhone: първа инсталация, permission prompt, Settings grant/revoke, самолетен режим и повторно отваряне, точен маршрут и ориентир, VoiceOver (ред и име на бутони), максимален Dynamic Type, Reduce Motion/Transparency, светъл фон в Apple Maps; измери cold/warm launch, scroll hitches, RAM и CPU с Instruments, отделно за 50 записа и движение по карта. Не са обявени измервания или гаранции само по simulator PNG. Проверка на подписан архив, privacy report, policy URL в app и App Store Connect и данни от реален мрежов запис остават отделни Release критерии.

Не е намерен оригинален каталожен PDF в репозитория или оригиналния исторически ZIP. Нов PDF, ако бъде предоставен, е ясно обозначен експортиран документ на тези данни, не променен оригинал.
