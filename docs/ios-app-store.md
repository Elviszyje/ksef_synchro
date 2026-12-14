# KS-eFektywnie — App Store Connect: wszystkie teksty i ustawienia

Stan: 2026-12-11 (darmowość na wierzchu: podtytuł, tekst promocyjny, pierwszy akapit opisu i plakietka „100% za darmo” na każdym zrzucie — w wynikach wyszukiwania widać plakietkę „zakupy w aplikacji”, a to tylko napiwki; wcześniej 2026-11-30 — wersja 1.5.10: opis z kilkoma firmami, synchronizacją od daty i nowym przeglądem wyciągu, tekst „Co nowego”, notatka dla recenzenta, zrzuty 6,3″ i 6,9″; wcześniejsze stany: 2026-11-26 — wersja 1.5.2, 2026-11-15 — wersja 0.2.7). Wersja do czytania i kopiowania pole po polu: `docs/ios-app-store.html`. Teksty do wklejenia w App Store Connect (ASC), pole po polu, z limitami znaków. Długości pól z limitem sprawdzone skryptem.

Języki karty w sklepie: **polski (główny)**, angielski (U.K. lub U.S.), hiszpański (Spain), ukraiński. Tłumaczenia es/uk do przeglądu przez native speakera.

---

## 1. Informacje o aplikacji (App Information)

| Pole | Wartość |
|---|---|
| Nazwa (30) | `KS-eFektywnie` — ta sama we wszystkich językach |
| Język główny | Polski |
| Bundle ID | `pl.ksefektywnie.app` |
| SKU | `ksefektywnie-ios` (dowolny, niewidoczny dla użytkowników) |
| Kategoria główna | Finanse (Finance) |
| Kategoria dodatkowa | Biznes (Business) |
| Prawa do treści (Content Rights) | **Nie** — aplikacja nie zawiera, nie pokazuje i nie udostępnia treści stron trzecich |
| Adres polityki prywatności | pl: `https://ksefektywnie.ikolek.pl/polityka-prywatnosci.html` · en/es/uk: `https://ksefektywnie.ikolek.pl/en/privacy.html` (pole jest lokalizowane) |
| Kategoria wiekowa | 4+ (odpowiedzi w sekcji 4) |

### Nazwa i podtytuł (po 30 znaków, lokalizowane)

| Język | Nazwa | Podtytuł |
|---|---|---|
| pl | KS-eFektywnie | Darmowe faktury KSeF, przelewy |
| en | KS-eFektywnie | Free KSeF invoices & transfers |
| es | KS-eFektywnie | Facturas KSeF y pagos, gratis |
| uk | KS-eFektywnie | Рахунки KSeF безкоштовно |

Sama nazwa jest ta sama we wszystkich językach. Podtytuły z „za darmo” od 2026-12-11 (poprzednie: „Faktury z KSeF i przelewy”, „KSeF invoices & bank transfers”, „Facturas KSeF y transferencias”, „Рахунки KSeF і перекази”).

**Ryzyko recenzji (wytyczna 2.3.7):** Apple każe nie umieszczać cen w nazwie, podtytule i na zrzutach, a recenzenci czasem traktują słowo „free” jako cenę. Gdyby odrzucili: zostaw „za darmo” w tekście promocyjnym i opisie (tam wolno), w podtytule wróć do poprzedniej wersji, a zrzuty wyrenderuj bez plakietki (usuń element `.free` w `shot-grafit.html`).

**Uwaga do zapisywania w ASC:** po każdym udanym „Save” odśwież stronę przed kolejną edycją. Bez tego formularz próbuje jeszcze raz założyć dodane wcześniej języki i zgłasza „The app name you entered is already being used” — nazwę „zajmuje” wtedy ta sama aplikacja, a nie cudza.

---

## 2. Cena i dostępność (Pricing and Availability)

| Pole | Wartość |
|---|---|
| Cena | Bezpłatna (Free) |
| Dostępność | Wszystkie kraje albo tylko Polska. Aplikacja ma sens dla firm z polskim NIP-em, ale angielski, hiszpański i ukraiński interfejs przydaje się obcokrajowcom prowadzącym firmę w Polsce. **Rekomendacja: wszystkie kraje.** |
| Mac z Apple Silicon / Vision Pro | Wyłącz „Make this app available” dla Maca i Vision Pro (aplikacja nie była na nich testowana; iCloud Drive i Face ID działają inaczej). |
| Dystrybucja w UE (alternatywne sklepy) | Bez zmian (tylko App Store). |

---

## 3. Prywatność aplikacji (App Privacy)

**Data Types → „No, we do not collect data from this app”** („Dane nie są zbierane”).

Uzasadnienie (gdyby recenzent zapytał):
- Brak kont, serwera autora, analityki, reklam i SDK stron trzecich (jedyna zależność: GRDB — lokalna baza SQLite).
- Połączenia sieciowe idą do API Ministerstwa Finansów (KSeF, Biała Lista) wyłącznie na żądanie użytkownika i do App Store (napiwki). Apple nie traktuje przekazania danych do usługi, z której użytkownik sam korzysta (tu: rządowy system KSeF z jego tokenem), jako „zbierania” przez dewelopera.
- Kopia w iCloud Drive trafia do prywatnego iCloud użytkownika — deweloper nie ma do niej dostępu.
- „Zgłoś problem” otwiera aplikację Mail użytkownika; nic nie jest wysyłane automatycznie.

Manifest prywatności (`PrivacyInfo.xcprivacy`) jest w aplikacji: brak śledzenia, brak zbieranych danych, `UserDefaults` z powodem `CA92.1`.

---

## 4. Kategoria wiekowa (Age Rating) — odpowiedzi

Kwestionariusz ASC (wersja 2025+). Na wszystkie pytania o treści: **None / Brak**.

| Grupa pytań | Odpowiedź |
|---|---|
| Przemoc (kreskówkowa, realistyczna, długotrwała, krwawa) | None |
| Treści seksualne, nagość, wulgaryzmy, humor dla dorosłych | None |
| Alkohol, tytoń, narkotyki | None |
| Motywy grozy / strachu | None |
| Tematy medyczne / leczenie | None |
| Hazard symulowany / prawdziwy, konkursy | None / No |
| Nieograniczony dostęp do internetu (wbudowana przeglądarka) | **No** — linki otwierają się w Safari |
| Treści tworzone przez użytkowników, czat, komunikacja między użytkownikami | **No** |
| Reklamy | **No** |
| Kontrola rodzicielska / weryfikacja wieku w aplikacji | **No** |
| Lootboxy | No |

Wynik: **4+**.

---

## 5. Szyfrowanie (Export Compliance)

W `Info.plist` jest `ITSAppUsesNonExemptEncryption = NO`, więc ASC nie pyta przy każdym buildzie. Gdyby zapytał przy pierwszym zgłoszeniu:

1. *Does your app use encryption?* → **Yes** (HTTPS do API KSeF i Białej Listy; RSA-OAEP i AES-256-CBC wymagane przez KSeF przy uwierzytelnieniu i wysyłce faktur).
2. *What type of encryption algorithms does your app implement?* → **None of the algorithms mentioned above** — aplikacja nie ma własnej implementacji kryptografii, korzysta wyłącznie z szyfrowania wbudowanego w iOS (Security.framework, CommonCrypto, URLSession/TLS).
3. Dokumentacja eksportowa: niepotrzebna.

---

## 6. Napiwki (In-App Purchases)

### Zanim zaczniesz
- **Umowa Paid Apps**: ASC → Business (dawniej „Agreements, Tax, and Banking”). Umowy są przypisane do **konta dewelopera (zespołu)**, nie do aplikacji. Jeśli drugi projekt jest na tym samym koncie (zespół `X9AX9Q83H4`), umowa „Paid Apps” ze statusem **Active** obowiązuje też tutaj. Jeśli tamten projekt był na innym koncie (np. firmowym), trzeba ją podpisać tutaj. Sprawdź też, czy przy umowie są uzupełnione **dane bankowe i formularze podatkowe** (W-8BEN dla osoby z Polski) — bez nich zakupy nie przejdą recenzji.
- Zakupy dodaje się w ASC → aplikacja → **Monetization → In-App Purchases** → „+” → **Consumable**.
- Pierwsze zakupy muszą być zgłoszone **razem z wersją aplikacji**: w formularzu wersji, sekcja „In-App Purchases and Subscriptions” → wybierz wszystkie trzy.

### Produkty

| Reference Name (wewnętrzna) | Product ID | Typ | Cena (bazowo Polska) |
|---|---|---|---|
| Tip — coffee | `pl.ksefektywnie.tip.coffee` | Consumable | 4,99 zł |
| Tip — lunch | `pl.ksefektywnie.tip.lunch` | Consumable | 19,99 zł |
| Tip — big | `pl.ksefektywnie.tip.big` | Consumable | 49,99 zł |

Product ID muszą być dokładnie takie — aplikacja szuka ich po tych identyfikatorach. Ceny w innych krajach ASC przeliczy automatycznie.

### Nazwa (30) i opis (45) w każdym języku

| Produkt | Język | Display Name | Description |
|---|---|---|---|
| coffee | pl | Kawa dla autora | Mały napiwek. Niczego nie odblokowuje. |
| coffee | en | Coffee for the developer | A small tip. Unlocks nothing. |
| coffee | es | Un café para el desarrollador | Una pequeña propina. No desbloquea nada. |
| coffee | uk | Кава для розробника | Невеликі чайові. Нічого не відкривають. |
| lunch | pl | Obiad dla autora | Średni napiwek. Niczego nie odblokowuje. |
| lunch | en | Lunch for the developer | A medium tip. Unlocks nothing. |
| lunch | es | Almuerzo para el desarrollador | Una propina mediana. No desbloquea nada. |
| lunch | uk | Обід для розробника | Середні чайові. Нічого не відкривають. |
| big | pl | Wielkie dzięki | Duży napiwek. Niczego nie odblokowuje. |
| big | en | Huge thanks | A big tip. Unlocks nothing. |
| big | es | Muchísimas gracias | Una gran propina. No desbloquea nada. |
| big | uk | Величезна подяка | Великі чайові. Нічого не відкривають. |

### Informacje do recenzji każdego zakupu
- **Screenshot**: zrzut ekranu Ustawienia → „Napiwek dla autora” z widocznymi trzema napiwkami (ten sam dla wszystkich trzech; min. 640×920, najprościej zrzut z iPhone'a).
- **Review Notes** (en):
  > Consumable tip for the developer. It unlocks no features or content; the app is fully functional without it. Available in Settings → “Tip for developer”.
- **Family Sharing**: wyłączone (dla consumable i tak niedostępne).
- Dostępność: wszystkie kraje, w których jest aplikacja.

Wytyczna 3.1.1 (napiwki jako IAP, bez obietnic funkcji) jest spełniona: ekran i opisy mówią wprost, że napiwek niczego nie odblokowuje.

---

## 7. Strona wersji (Version Information) — teksty lokalizowane

Adresy (pola lokalizowane):

| Pole | pl | en / es / uk |
|---|---|---|
| Support URL | `https://ksefektywnie.ikolek.pl/wsparcie.html` | `https://ksefektywnie.ikolek.pl/en/support.html` |
| Marketing URL | `https://ksefektywnie.ikolek.pl/` | `https://ksefektywnie.ikolek.pl/en/` |

Copyright: `2026 Bartosz Kolek`

### Tekst promocyjny (170, można zmieniać bez nowej wersji)

- **pl**: W pełni za darmo, bez reklam i abonamentu — napiwki są dobrowolne i niczego nie odblokowują. Faktury z KSeF, przelewy, wyciągi i sprzedaż na iPhonie.
- **en**: Completely free, no ads, no subscription — tips are optional and unlock nothing. KSeF invoices, bank transfers, statements and sales invoicing on your iPhone.
- **es**: Totalmente gratis, sin anuncios ni suscripción: las propinas son opcionales y no desbloquean nada. Facturas de KSeF, transferencias, extractos y ventas en tu iPhone.
- **uk**: Повністю безкоштовно, без реклами й підписки — чайові добровільні й нічого не відкривають. Рахунки з KSeF, перекази, виписки й продажі на iPhone.

### Słowa kluczowe (100, po przecinku, bez spacji po przecinkach)

- **pl**: `ksef,faktury,faktura,vat,przelew,elixir,mt940,wyciąg,mpp,księgowość,fa3,upo,nip,biała lista,pdf`
- **en**: `ksef,invoice,poland,vat,bank transfer,elixir,mt940,statement,accounting,e-invoice,fa3,pdf`
- **es**: `ksef,factura,polonia,iva,transferencia,elixir,mt940,extracto,contabilidad,e-factura,pdf`
- **uk**: `ksef,рахунок,фактура,польща,пдв,переказ,mt940,виписка,бухгалтерія,e-фактура,pdf`

Nazwy aplikacji i kategorii nie powtarzamy w słowach kluczowych (Apple i tak je indeksuje).

### Opis — pl

KS-eFektywnie to faktury z Krajowego Systemu e-Faktur na Twoim iPhonie — całkowicie za darmo, bez konta, bez serwera, bez abonamentu i bez reklam. Wszystkie funkcje są dostępne od razu, a zakupy w aplikacji to wyłącznie dobrowolne napiwki dla autora — niczego nie odblokowują.

FAKTURY KOSZTOWE
• Pobieranie faktur z KSeF z pełną treścią XML i wizualizacją PDF z kodem QR KSeF.
• Statusy płatności: nowa, sporna, do zapłaty, przelew przygotowany, opłacona — z notatkami i historią zmian.
• Pulpit: koszty miesiąca, kwota do zapłaty i najbliższe terminy płatności.
• Lista dzień po dniu, szybkie gesty, wyszukiwanie, filtry (ten miesiąc, poprzedni miesiąc, własny zakres dat, przeterminowane, MPP).
• Eksport listy do Excela (.xlsx) i PDF oraz podsumowanie kosztów.
• Nowe faktury pobierają się same po otwarciu aplikacji; opcjonalne powiadomienia o nowych fakturach.
• Synchronizacja od wybranej daty — pobierzesz też starsze faktury, np. od początku roku.

PRZELEWY
• Generowanie plików do banku z zatwierdzonych faktur: Erste Bank, mBank albo Elixir-0 dla pozostałych banków.
• Ostrzeżenie, gdy dostawca podaje inny rachunek niż na wcześniejszych fakturach.
• Obsługa podzielonej płatności (MPP) i historia wygenerowanych paczek.

WYCIĄGI
• Import MT940, CSV (Erste, VeloBank) oraz historii transakcji Banku Millennium (CSV, XLS, HTML).
• Przelewy same dopasowują się do faktur: rozpoznane płatności są zaznaczone od razu, a sprawdzasz tylko te, w których zgadza się sama kwota.
• Jeden przycisk oznacza faktury jako opłacone.

FAKTURY SPRZEDAŻOWE
• Wystawianie faktur, wysyłka do KSeF i pobranie UPO.
• Faktury wystawione poza aplikacją pobierają się z KSeF (tylko do odczytu).
• Dane nabywcy po NIP z Białej Listy podatników VAT.
• Katalog pozycji i nabywców — wpisujesz raz, wybierasz przy kolejnych fakturach.
• Własne szablony PDF: układ, kolor, logo, język etykiet (także dwujęzyczny), a układ strony ustawiasz, przeciągając sekcje.

KILKA FIRM
• Do 3 firm w jednej aplikacji — każda z własnym tokenem KSeF, rachunkami i szablonami.
• Przełącznik firmy w każdej zakładce i widok „Wszystkie firmy” na Pulpicie z łącznymi kosztami i kwotą do zapłaty.

BEZPIECZEŃSTWO I KOPIA
• Dane tylko na Twoim telefonie, token KSeF w pęku kluczy, blokada Face ID.
• Kopia w Twoim iCloud Drive jako zwykłe pliki (JSON, XML, pliki bankowe) — do odtworzenia na nowym telefonie.
• Przypomnienia o płatnościach w aplikacji Przypomnienia, odhaczane automatycznie po opłaceniu.

Przewodnik krok po kroku pokazuje, jak wygenerować token w KSeF i połączyć aplikację. Możesz też najpierw wypróbować wszystko na danych przykładowych.

KS-eFektywnie nie jest aplikacją Ministerstwa Finansów. KSeF to system Ministerstwa Finansów.

### Description — en

KS-eFektywnie brings invoices from Poland's National e-Invoice System (KSeF) to your iPhone — completely free, with no account, no server, no subscription and no ads. Every feature is available from the start; the in-app purchases are only optional tips for the developer and unlock nothing.

PURCHASE INVOICES
• Download invoices from KSeF with the full XML and a PDF view with the KSeF QR code.
• Payment statuses: new, disputed, to pay, transfer prepared, paid — with notes and history.
• Dashboard: this month's costs, the amount to pay and upcoming due dates.
• A day-by-day list, quick swipe actions, search and filters (this month, last month, custom date range, overdue, split payment).
• Export the list to Excel (.xlsx) and PDF, plus a cost summary.
• New invoices are downloaded when you open the app; optional notifications about new invoices.
• Sync from a chosen date — download older invoices too, for example from the start of the year.

BANK TRANSFERS
• Generate bank payment files from approved invoices: Erste Bank, mBank or Elixir-0 for other banks.
• A warning when a supplier gives a different account than on earlier invoices.
• Split payment (MPP) support and a history of generated batches.

STATEMENTS
• Import MT940, CSV (Erste, VeloBank) and Bank Millennium transaction history (CSV, XLS, HTML).
• Payments are matched to invoices automatically: recognized payments are selected right away, and you only check the ones where just the amount matches.
• One button marks the invoices as paid.

SALES INVOICES
• Issue invoices, send them to KSeF and download the UPO receipt.
• Sales invoices issued outside the app are downloaded from KSeF (read-only).
• Buyer details by tax ID from the Polish VAT White List.
• A catalog of items and buyers — enter them once, reuse them later.
• Custom PDF templates: layout, color, logo, label language (including bilingual); arrange the page by dragging sections.

SEVERAL COMPANIES
• Up to 3 companies in one app — each with its own KSeF token, bank accounts and templates.
• A company switcher in every tab and an “All companies” view on the Dashboard with combined costs and amounts to pay.

SECURITY AND BACKUP
• Data stays on your phone, the KSeF token in the Keychain, Face ID lock.
• A copy in your own iCloud Drive as plain files (JSON, XML, bank files) to restore on a new phone.
• Payment reminders in the Reminders app, checked off automatically when paid.

A step-by-step guide shows how to generate a KSeF token and connect the app. You can also try everything with sample data first.

KS-eFektywnie is not an app of the Polish Ministry of Finance. KSeF is a system of the Polish Ministry of Finance.

### Descripción — es

KS-eFektywnie lleva a tu iPhone las facturas del Sistema Nacional de Facturas Electrónicas de Polonia (KSeF), totalmente gratis, sin cuenta, sin servidor, sin suscripción y sin anuncios. Todas las funciones están disponibles desde el principio; las compras dentro de la app son solo propinas opcionales para el desarrollador y no desbloquean nada.

FACTURAS DE COMPRA
• Descarga de facturas de KSeF con el XML completo y vista en PDF con el código QR de KSeF.
• Estados de pago: nueva, en disputa, por pagar, transferencia preparada, pagada, con notas e historial.
• Panel: costes del mes, importe por pagar y próximos vencimientos.
• Lista día a día, gestos rápidos, búsqueda y filtros (este mes, mes anterior, rango de fechas, vencidas, pago dividido).
• Exportación de la lista a Excel (.xlsx) y PDF, y resumen de costes.
• Las facturas nuevas se descargan al abrir la app; notificaciones opcionales de facturas nuevas.
• Sincronización desde la fecha que elijas: descarga también facturas anteriores, por ejemplo desde principios de año.

TRANSFERENCIAS
• Generación de archivos de pago para el banco a partir de las facturas aprobadas: Erste Bank, mBank o Elixir-0 para otros bancos.
• Aviso cuando un proveedor indica una cuenta distinta a la de facturas anteriores.
• Pago dividido (MPP) e historial de lotes generados.

EXTRACTOS
• Importación de MT940, CSV (Erste, VeloBank) e historial de transacciones de Bank Millennium (CSV, XLS, HTML).
• Los pagos se concilian solos con las facturas: los pagos reconocidos quedan seleccionados y solo revisas aquellos en los que coincide únicamente el importe.
• Un botón marca las facturas como pagadas.

FACTURAS DE VENTA
• Emisión de facturas, envío a KSeF y descarga del UPO.
• Las facturas emitidas fuera de la app se descargan de KSeF (solo lectura).
• Datos del comprador por NIP desde la Lista Blanca de contribuyentes de IVA.
• Catálogo de productos y compradores: se introducen una vez y se reutilizan.
• Plantillas PDF propias: diseño, color, logotipo, idioma de las etiquetas (también bilingüe); la página se organiza arrastrando secciones.

VARIAS EMPRESAS
• Hasta 3 empresas en una sola app, cada una con su token de KSeF, sus cuentas y sus plantillas.
• Selector de empresa en cada pestaña y vista «Todas las empresas» en el Panel, con los costes y el importe por pagar en conjunto.

SEGURIDAD Y COPIA
• Los datos se quedan en tu teléfono, el token de KSeF en el llavero y bloqueo con Face ID.
• Copia en tu iCloud Drive como archivos normales (JSON, XML, archivos bancarios) para restaurarla en un teléfono nuevo.
• Recordatorios de pago en la app Recordatorios, que se marcan solos al pagar.

Una guía paso a paso explica cómo generar el token de KSeF y conectar la app. También puedes probarlo todo con datos de ejemplo.

KS-eFektywnie no es una aplicación del Ministerio de Finanzas de Polonia. KSeF es un sistema del Ministerio de Finanzas de Polonia.

### Опис — uk

KS-eFektywnie переносить на ваш iPhone рахунки-фактури з Національної системи електронних рахунків Польщі (KSeF) — повністю безкоштовно, без облікового запису, без сервера, без підписки й без реклами. Усі функції доступні одразу, а покупки в застосунку — це лише добровільні чайові для розробника, які нічого не відкривають.

ВХІДНІ РАХУНКИ
• Завантаження рахунків із KSeF з повним XML і переглядом у PDF з QR-кодом KSeF.
• Статуси оплати: новий, спірний, до оплати, переказ підготовлено, оплачено — з нотатками та історією.
• Панель: витрати за місяць, сума до сплати та найближчі терміни.
• Список день за днем, швидкі жести, пошук і фільтри (цей місяць, попередній місяць, власний діапазон дат, прострочені, розділений платіж).
• Експорт списку в Excel (.xlsx) і PDF, підсумок витрат.
• Нові рахунки завантажуються під час відкриття застосунку; необов'язкові сповіщення про нові рахунки.
• Синхронізація з вибраної дати — завантажте й давніші рахунки, наприклад від початку року.

ПЕРЕКАЗИ
• Створення файлів платежів для банку із затверджених рахунків: Erste Bank, mBank або Elixir-0 для інших банків.
• Попередження, коли постачальник зазначає інший рахунок, ніж у попередніх рахунках-фактурах.
• Розділений платіж (MPP) та історія згенерованих пакетів.

ВИПИСКИ
• Імпорт MT940, CSV (Erste, VeloBank) та історії транзакцій Bank Millennium (CSV, XLS, HTML).
• Платежі зіставляються з рахунками автоматично: розпізнані платежі позначено одразу, а перевірити треба лише ті, де збігається тільки сума.
• Одна кнопка позначає рахунки як оплачені.

РАХУНКИ НА ПРОДАЖ
• Виставлення рахунків, надсилання до KSeF і отримання UPO.
• Рахунки, виставлені поза застосунком, завантажуються з KSeF (лише для читання).
• Дані покупця за NIP з Білого списку платників ПДВ.
• Каталог позицій і покупців — вводите один раз, використовуєте знову.
• Власні шаблони PDF: макет, колір, логотип, мова підписів (зокрема двомовна); макет сторінки налаштовується перетягуванням розділів.

КІЛЬКА ФІРМ
• До 3 фірм в одному застосунку — кожна з власним токеном KSeF, банківськими рахунками й шаблонами.
• Перемикач фірми на кожній вкладці та вигляд «Усі фірми» на Панелі зі спільними витратами й сумою до сплати.

БЕЗПЕКА ТА КОПІЯ
• Дані лише на вашому телефоні, токен KSeF у в'язці ключів, блокування Face ID.
• Копія у вашому iCloud Drive як звичайні файли (JSON, XML, банківські файли) для відновлення на новому телефоні.
• Нагадування про оплату в застосунку «Нагадування», що позначаються автоматично після оплати.

Покроковий посібник показує, як згенерувати токен KSeF і підключити застосунок. Також можна спершу спробувати все на прикладових даних.

KS-eFektywnie не є застосунком Міністерства фінансів Польщі. KSeF — система Міністерства фінансів Польщі.

### Co nowego w tej wersji (What's New, 4000)

Pole pojawia się przy aktualizacji aplikacji, która już jest w sklepie (przy pierwszej wersji go nie ma). Tekst opisuje zmiany od wersji 1.0.0 do 1.5.10.

#### Co nowego — pl

Nowa odsłona KS-eFektywnie.

• Nowy wygląd w trybie jasnym i ciemnym oraz nowa ikona.
• Pulpit: koszty miesiąca, VAT, kwota do zapłaty, najbliższe terminy i najwięksi dostawcy na jednym ekranie.
• Kilka firm (do 3), każda z własnym tokenem KSeF. Przełącznik firmy w każdej zakładce i widok „Wszystkie firmy” na Pulpicie.
• Wyciągi: płatności w trzech grupach — do sprawdzenia, rozpoznane i bez faktury. Rozpoznane są zaznaczone od razu, a faktury oznaczasz jako opłacone jednym przyciskiem. Dopasowanie obejmuje też faktury opłacone poza aplikacją.
• Przelewy: ostrzeżenie, gdy dostawca podaje inny rachunek niż na wcześniejszych fakturach.
• Synchronizacja od wybranej daty, z opisem limitów KSeF i szacowanym czasem pobierania. Pierwsze pobranie sięga 60 dni wstecz.
• Faktury sprzedażowe są teraz w zakładce Faktury, obok kosztowych.
• Poprawki: pobieranie przy większej liczbie faktur, daty wystawienia na liście i nazwy kontrahentów ze znakiem „&”.

#### What's New — en

A new look for KS-eFektywnie.

• New design in light and dark mode, and a new icon.
• Dashboard: this month's costs, VAT, the amount to pay, upcoming due dates and top suppliers on one screen.
• Several companies (up to 3), each with its own KSeF token. A company switcher in every tab and an “All companies” view on the Dashboard.
• Statements: payments in three groups — to check, recognized and no invoice. Recognized payments are selected right away, and one button marks the invoices as paid. Matching now also covers invoices paid outside the app.
• Transfers: a warning when a supplier gives a different account than on earlier invoices.
• Sync from a chosen date, with KSeF limits explained and an estimated download time. The first download goes 60 days back.
• Sales invoices are now in the Invoices tab, next to purchase invoices.
• Fixes: downloading larger numbers of invoices, issue dates in the list and company names containing “&”.

#### Novedades — es

Nueva imagen de KS-eFektywnie.

• Nuevo diseño en modo claro y oscuro, y nuevo icono.
• Panel: costes del mes, IVA, importe por pagar, próximos vencimientos y principales proveedores en una pantalla.
• Varias empresas (hasta 3), cada una con su token de KSeF. Selector de empresa en cada pestaña y vista «Todas las empresas» en el Panel.
• Extractos: pagos en tres grupos: por revisar, reconocidos y sin factura. Los reconocidos quedan seleccionados y un botón marca las facturas como pagadas. La conciliación incluye también las facturas pagadas fuera de la app.
• Transferencias: aviso cuando un proveedor indica una cuenta distinta a la de facturas anteriores.
• Sincronización desde la fecha que elijas, con los límites de KSeF explicados y el tiempo estimado de descarga. La primera descarga abarca los últimos 60 días.
• Las facturas de venta están ahora en la pestaña Facturas, junto a las de compra.
• Correcciones: descarga de un mayor número de facturas, fechas de emisión en la lista y nombres de empresas con «&».

#### Що нового — uk

Нове обличчя KS-eFektywnie.

• Новий вигляд у світлому й темному режимах і нова іконка.
• Панель: витрати за місяць, ПДВ, сума до сплати, найближчі терміни та найбільші постачальники на одному екрані.
• Кілька фірм (до 3), кожна з власним токеном KSeF. Перемикач фірми на кожній вкладці та вигляд «Усі фірми» на Панелі.
• Виписки: платежі у трьох групах — перевірити, розпізнано й без рахунку. Розпізнані позначено одразу, а одна кнопка позначає рахунки як оплачені. Зіставлення охоплює й рахунки, оплачені поза застосунком.
• Перекази: попередження, коли постачальник зазначає інший рахунок, ніж у попередніх рахунках-фактурах.
• Синхронізація з вибраної дати, з поясненням лімітів KSeF і орієнтовним часом завантаження. Перше завантаження охоплює останні 60 днів.
• Рахунки на продаж тепер на вкладці «Фактури», поруч із вхідними.
• Виправлення: завантаження більшої кількості рахунків, дати виставлення у списку та назви контрагентів зі знаком «&».

---

## 8. Informacje dla recenzenta (App Review Information)

| Pole | Wartość |
|---|---|
| Sign-in required | **No** (aplikacja nie ma kont; tryb demo nie wymaga niczego) |
| Contact — imię i nazwisko | Bartosz Kolek |
| Contact — e-mail | bartosz@ikolek.pl |
| Contact — telefon | *(uzupełnij — wymagany, format międzynarodowy, np. +48 …)* |
| Attachment | niepotrzebny |

### Notes (en, do wklejenia)

> KS-eFektywnie works with KSeF, the Polish government e-invoicing system. Access to KSeF requires a Polish tax ID and a token issued by the Ministry of Finance, which reviewers do not have. The app has no user accounts and no backend; all data stays on the device and, optionally, in the user's own iCloud Drive.
>
> To review all features without KSeF:
> 1. On the first screen tap **“Try it with sample data”**. This creates a fictitious company with purchase invoices, sales invoice drafts, a bank statement and a catalog of items.
> 2. **Dashboard** tab (opens first): this month's costs, VAT, the amount to pay, upcoming due dates and top suppliers. Tap a bar in the chart to change the month; “12 months” opens the cost summary; tap a supplier to see their invoices.
> 3. **Invoices** tab: the switch at the top chooses Purchases or Sales. In Purchases use the period bar (All / This month / Last month / calendar icon for a custom date range), swipe an invoice right to approve it for payment, open an invoice to change its status, add a note and open the PDF view. The share button exports the list to Excel (.xlsx) or PDF.
> 4. **Transfers** tab: select invoices and tap “Generate file”; the file can be shared. The history button lists generated batches. One sample invoice shows a warning that the supplier's account differs from earlier invoices.
> 5. **Statements** tab: open the sample statement. Payments are split into three groups: “To check” (only the amount matches — tap “Confirm” or “Not this invoice”), “Recognized” (already selected) and “No invoice” (nothing to do). Then tap “Mark as paid” at the bottom and confirm; the matched invoices become paid.
> 6. **Invoices** tab → **Sales**: open a draft, add an item from the catalog, preview the PDF or the FA(3) XML with the buttons at the bottom. Long-press an invoice in the list for “PDF preview”. In the buyer's tax ID field you can type 7740001454 — the buyer's name and address are fetched from the public Polish VAT White List (no login needed). Sending to KSeF requires a token and is not available in demo mode.
> 7. **Several companies** (up to 3): tap the company name at the top of the Dashboard → “Add company”, or open Settings → Companies. A Polish tax ID is enough, for example 7740001454 (the name and address are filled in from the VAT White List); the KSeF token is optional. The new company starts empty, because downloading invoices requires a token. With two companies the menu on the Dashboard also offers “All companies”, which adds up costs and amounts to pay.
> 8. **Settings → Invoice templates**: open a template, then “Page layout” — touch and hold a section to drag it up or down, drag the QR code left or right. Changes are visible immediately.
> 9. **Settings → Help**: “Report a problem” opens a pre-filled email to the developer; links to the website and privacy policy.
> 10. **Settings → Tip for developer**: consumable tips that unlock nothing.
>
> Permissions and background activity: Face ID is used only if the user turns on the app lock in Settings. Access to Reminders is requested only when the user adds a payment reminder to an invoice. Background App Refresh is used to check KSeF for new invoices and, if the user turned notifications on, to post a local notification; in demo mode there is no KSeF token, so no background network activity takes place.
>
> The app does not provide banking or payment services and never moves money: it only prepares a payment file that the user uploads to their own bank's website, and reads statement files exported from the bank.
>
> “KSeF” is the name of the Ministry of Finance system the app connects to; the app states in its description that it is not a Ministry of Finance app.

---

## 9. Zrzuty ekranu i nagłówek

Gotowe grafiki w wyglądzie „Grafit”, zrobione 2026-11-30 na wersji 1.5.10 (katalog `docs/app-store/` jest poza repozytorium, tylko lokalnie):

- `docs/app-store/zrzuty-grafit-69/<język>/` — po 6 zrzutów **1320 × 2868 px (iPhone 6,9″)** dla pl, en, es, uk. Ten zestaw wgrywasz w App Store Connect w pierwszej kolejności; mniejsze rozmiary ASC przeskaluje z niego sam.
- `docs/app-store/zrzuty-grafit/<język>/` — to samo w **1206 × 2622 px (iPhone 6,3″)**, gdybyś chciał wgrać osobny zestaw dla tego rozmiaru.
- Każdy zrzut pokazuje ekran przecięty po skosie: góra w trybie jasnym, dół w ciemnym.
- W prawym górnym rogu każdego zrzutu jest miętowa plakietka „100% za darmo” / „100% free” / „100% gratis” / „100% безкоштовно” (od 2026-12-11), tak żeby darmowość była widoczna już na trzech zrzutach w wynikach wyszukiwania. Ta sama plakietka jest pod hasłem w nagłówku.
- `docs/app-store/naglowek-grafit/` — nagłówek 5244 × 2950 px w czterech językach.
- Kolejność: 1) Przelewy — „Z faktury prosto do przelewu”, 2) Pulpit — „Koszty i terminy na jednym ekranie”, 3) lista faktur — „Faktury z KSeF dzień po dniu”, 4) wyciąg — „Rozliczaj faktury z wyciągu”, 5) nowa faktura — „Wystawiaj faktury i wysyłaj do KSeF”, 6) plansza powitalna — „Bez konta, bez serwera i za darmo”.
- Nagłówki na grafikach po hiszpańsku i ukraińsku wymagają przeglądu przez native speakera, tak jak teksty w aplikacji.
- Zestaw z 1.5.10 bez plakietki leży w `docs/app-store/archiwum-1.5.10/`. Poprzedni zestaw „Grafit” (wersja 1.5.2, bez przełącznika firmy i ze starym przeglądem wyciągu) leży w `docs/app-store/archiwum-1.5.2/`. Jeszcze starszy, niebieski — w `zrzuty/` i `naglowek/`.
- Zrzut do recenzji napiwków (`docs/app-store/napiwki/`) jest jeszcze w starym, niebieskim wyglądzie.

Odtworzenie: surowe zrzuty robi się w trybie demo z argumentami `-demo -store-shots YES` (bez paska „Tryb demo”) oraz, zależnie od ekranu: `-tab payments -select-payable YES` (Przelewy), bez dodatków (Pulpit), `-tab invoices`, `-tab statements -open-statement YES`, `-tab sales -open-sale 2`, `-welcome YES` (plansza powitalna). Język i format kwot: `-AppleLanguages "(en)" -AppleLocale en_PL` (odpowiednio `pl_PL`, `es_PL`, `uk_PL`). Każdy ekran w obu trybach wyglądu (`xcrun simctl ui <urządzenie> appearance light|dark`), z paskiem stanu 09:41 (`xcrun simctl status_bar … override`). Symulator „iPhone 17 Pro” daje 1206 × 2622 → `docs/app-store/zrodla/zrzuty/raw-grafit/<język>-<ekran>-<light|dark>.png`; „iPhone 17 Pro Max” daje 1320 × 2868 → `raw-grafit-69/`. Po zrobieniu sprawdź, czy u góry zrzutu nie ma czarnej „wyspy” (symulator czasem ją dorysowuje) — taki zrzut trzeba powtórzyć.

Składają je strony `zrodla/zrzuty/shot-grafit.html?lang=pl&n=1` (okno 1206 × 2622; z `&size=69` okno 1320 × 2868) i `zrodla/naglowek/header-grafit.html?lang=pl` (okno 2622 × 1475, skala 2), renderowane w Chrome bez okna (`--headless --screenshot --window-size=… --force-device-scale-factor=…`). Uwaga: w Chrome 157 bez okna obszar strony jest o 87 px niższy niż `--window-size`, więc dół płótna się ucina. Renderuj z wysokością +87 px (np. `--window-size=1320,2955`) i przytnij obraz od góry do docelowego rozmiaru.

---

## 10. Polityka prywatności

Pełny tekst jest opublikowany na stronie (`website/polityka-prywatnosci.html`, `website/en/privacy.html`) i dostępny w aplikacji: Ustawienia → Pomoc → Polityka prywatności. Obowiązuje od 15 października 2026. Najważniejsze punkty: brak zbierania danych, dane na urządzeniu i w iCloud użytkownika, token KSeF tylko w pęku kluczy, połączenia wyłącznie z API KSeF, Białą Listą MF (tylko wpisany NIP nabywcy lub własnej firmy i data) i App Store, zgłoszenia przez Mail na bartosz@ikolek.pl.

---

## 11. Lista kontrolna przed „Submit for Review”

- [ ] Strona `ksefektywnie.ikolek.pl` działa po HTTPS (polityka, wsparcie).
- [ ] Umowa Paid Apps aktywna, dane bankowe i podatkowe uzupełnione.
- [ ] 3 napiwki założone, ze zrzutem i notatką, dodane do wersji.
- [ ] App Privacy: „Data Not Collected” — opublikowane.
- [ ] Kategoria wiekowa wypełniona (4+).
- [ ] Teksty wersji w 4 językach, URL-e wsparcia i marketingu, copyright.
- [x] Zrzuty 6,9″ (i 6,3″) — zrobione 2026-11-30 na wersji 1.5.10.
- [ ] Telefon kontaktowy dla recenzenta.
- [ ] Build z numerem wersji publicznej (np. 1.5.10) wybrany w wersji.
- [ ] Wysyłka faktury na `api-test` sprawdzona na żywo (UPO, kod QR).

---

## 12. TestFlight — testerzy zewnętrzni (Test Information)

Pierwszy build dla testerów zewnętrznych przechodzi skróconą recenzję (Beta App Review). ASC pyta wtedy o te same rzeczy co przy wersji do sklepu: kontakt, logowanie i notatki.

| Pole | Wartość |
|---|---|
| Feedback Email | bartosz@ikolek.pl |
| Marketing URL | `https://ksefektywnie.ikolek.pl/` |
| Privacy Policy URL | `https://ksefektywnie.ikolek.pl/polityka-prywatnosci.html` |
| Sign-in required | **odznaczone** — aplikacja nie ma kont |
| Contact Information | jak w sekcji 8 |
| Review Notes | tekst z sekcji 8 |

### Beta App Description

- **pl**: KS-eFektywnie to faktury z Krajowego Systemu e-Faktur na iPhonie: pobieranie faktur kosztowych, pliki przelewów dla banku, rozliczanie wyciągów i wystawianie faktur. Dane zostają na telefonie — bez konta i bez serwera. Bez tokenu KSeF możesz wypróbować aplikację na danych przykładowych.
- **en**: KS-eFektywnie brings invoices from Poland's National e-Invoice System (KSeF) to the iPhone: download purchase invoices, prepare bank payment files, match bank statements and issue sales invoices. Data stays on the phone — no account and no server. Without a KSeF token you can try the app with sample data.

### What to Test (wersja 1.5.10)

- **pl**: Wyciągi: nowy przegląd w trzech grupach (do sprawdzenia, rozpoznane, bez faktury) — rozpoznane płatności są zaznaczone od razu, a faktury oznaczasz jako opłacone jednym przyciskiem; po pobraniu nowych faktur użyj „Szukaj ponownie”. Synchronizacja od wybranej daty: Ustawienia → Połączenie z KSeF → „Synchronizuj od daty…”. Przełącznik firmy w każdej zakładce; dotknięcie dostawcy na Pulpicie otwiera jego faktury. Uwagi: Ustawienia → Zgłoś problem.
- **en**: Statements: a new review in three groups (to check, recognized, no invoice) — recognized payments are selected right away and one button marks the invoices as paid; after downloading new invoices use “Search again”. Sync from a chosen date: Settings → KSeF connection → “Sync from date…”. A company switcher in every tab; tapping a supplier on the Dashboard opens their invoices. Feedback: Settings → Report a problem.

---

## 13. Digital Services Act (UE) — status przedsiębiorcy

Żeby aplikacja była dostępna w krajach UE (w tym w Polsce), w ASC trzeba zadeklarować, czy jesteś „traderem” (przedsiębiorcą) w rozumieniu aktu o usługach cyfrowych: ASC → Business → sekcja zgodności / Digital Services Act. Bez tej deklaracji aplikacja nie jest pokazywana w sklepach UE.

- **Trader**: podajesz adres, telefon i e-mail; Apple je weryfikuje i **pokazuje publicznie** na stronie aplikacji w UE.
- **Non-trader**: nic nie jest publikowane, ale to oświadczenie, że nie działasz w ramach działalności gospodarczej lub zawodowej.

To decyzja prawna po Twojej stronie. Przesłanki za statusem tradera: aplikacja ma płatne napiwki (przychód), konto jest na firmę albo aplikacja jest częścią działalności.
