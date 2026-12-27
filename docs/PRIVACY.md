# Приватность Windows 11 Pro на новом ПК

**Цель:** чтобы свежая Windows 11 Pro отправляла в Microsoft как можно меньше данных и не показывала рекламу — но обновления, Магазин, winget, активация и вход в приложения работали как обычно.
**Что в итоге:** умеренный набор настроек применяется одним скриптом, всё записывается в файл состояния и возвращается одной командой.

Документ составлен 22.12.2026. У каждой настройки стоит ссылка на страницу Microsoft и одна из трёх пометок: *подтверждено*, *с оговоркой* или *не подтверждено*; сколько каких — в сводке в конце раздела 5. Про ESET сверено со справкой ESET. Где проверить было нечем, так и написано.

> **Проверено.** Скрипты прошли на настоящем ПК 25.12.2026 (Windows 11 Pro 26H2), повторная сверка — 27.12.2026: [RESULTS.md](RESULTS.md). На другом ПК первый запуск — обязательно с `-WhatIf`, и внимательно прочитать, что он покажет. Политику виджетов Windows записать не даёт — её включают руками.

---

## 1. Порядок действий

### Этап 1. Подготовка (5 минут)

- Кто делает: **вы**. Откат: не нужен — ничего не меняется.
- Открыть **Windows PowerShell** (не «PowerShell 7» и не «x86») от имени администратора, под своей обычной учётной записью.
- Перейти в папку `privacy`.
- Разрешить запуск скриптов только для этого окна: `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass` (после закрытия окна всё вернётся как было).
- Включить защиту системы на диске C:, иначе точку восстановления создать не получится: `Enable-ComputerRestore -Drive "C:\"`.
  По словам Microsoft, на свежей Windows защита системы может быть выключена.

### Этап 2. Посмотреть, что изменится (2 минуты)

- Кто делает: **вы**. Откат: не нужен — режим `-WhatIf` ничего не меняет.
- `.\Get-PrivacyReport.ps1` — как всё настроено сейчас.
- `.\Set-Privacy.ps1 -WhatIf` — что скрипт собирается изменить.

### Этап 3. Применить умеренный набор (2–3 минуты)

- Кто делает: **скрипт**, запускаете **вы**. Откат: `.\Undo-Privacy.ps1` (минута).
- `.\Set-Privacy.ps1`
- Перезагрузить компьютер.

### Этап 4. Ручные переключатели в «Параметрах» (10 минут)

- Кто делает: **вы**. Откат: вернуть переключатели руками.
- Пройти список из раздела 6 — это то, для чего у Microsoft нет документированного параметра или политика не действует в Pro.

### Этап 5. Правила в ESET (15–20 минут, после установки ESET)

- Кто делает: **вы**, руками в окне ESET. Откат: выключить или удалить правило.
- Ввести адреса из раздела 8.

### Этап 6. По желанию — более жёсткие группы

- Кто делает: **скрипт** по вашему решению. Откат: `.\Undo-Privacy.ps1 -Id <имя>`.
- Например, `.\Set-Privacy.ps1 -Group DiagTrackService` — остановить службу телеметрии. Что при этом теряется — в таблице раздела 5.

### Что откуда запускается

| Файл | Что делает | Нужен администратор | Меняет систему |
| --- | --- | --- | --- |
| `Get-PrivacyReport.ps1` | Показывает текущее состояние всех настроек | Нет | Нет |
| `Set-Privacy.ps1` | Применяет настройки приватности | Да | Да |
| `Optimize-Windows.ps1` | Скорость и удобство (см. `OPTIMIZE.md`) | Да | Да |
| `Undo-Privacy.ps1` | Возвращает всё по файлу состояния | Да | Да |
| `Privacy.Settings.psd1` | Перечень настроек (данные, не скрипт) | — | — |
| `Privacy.Common.ps1` | Общие функции для четырёх скриптов | — | — |
| `Update-Docs.ps1` | Пересобирает таблицы этого документа из перечня настроек | Нет | Нет (только два файла `.md`) |
| `privacy-state.json` | Появится после первого изменения: «как было до» | — | — |

### Риски и что нужно от вас

- **Скрипты проверены на одном ПК.** Если что-то пошло не так — `.\Undo-Privacy.ps1`, а при серьёзной поломке — точка восстановления.
- В «Параметрах» и в Edge появится надпись **«Некоторыми параметрами управляет ваша организация»**. Это нормально: так Windows показывает любые политики.
- **Чьи личные настройки меняются.** Часть настроек (реклама, отзывы, ввод, Проводник) лежит в личном разделе реестра. Скрипт применяет их тому, **кто вошёл в Windows**, даже если запущен от имени другой учётной записи. Так бывает в двух случаях: вы обычный пользователь и вводите пароль администратора; или включена «Защита администратора» Windows 11 — при ней программы с правами администратора работают под скрытой служебной учётной записью. Скрипт напишет, кому применяет настройки. Если узнать, кто вошёл, не удалось (удалённый запуск без рабочего стола; несколько «Проводников» разных учётных записей в одном сеансе), он предупредит и применит их запустившему. Увидели такое предупреждение при включённой «Защите администратора» — личные настройки ушли служебной учётной записи, то есть впустую: верните их (`Undo-Privacy.ps1`) и запустите скрипт из обычного сеанса с рабочим столом. Распознать этот случай сам скрипт не берётся: надёжного признака «Защиты администратора» в документации Microsoft не описано.
- Файл `privacy-state.json` **не удаляйте и не переносите на другой компьютер** — без него откат невозможен, а на чужом ПК скрипт откажется с ним работать.
- Держите папку со скриптами там, куда не пишут посторонние: откат работает с правами администратора и читает этот файл. На случай подмены стоит преграда, но она не полная — см. «Как устроен откат» в разделе 7.
- Запускайте набор **с диска NTFS, не с флешки**: файл состояния заменяется способом, который на флешках (FAT, exFAT) может не сработать. Сбой при этом безопасный — настройка просто не применится, — но работать будет неудобно.
- От вас нужно решение по необязательным группам (раздел 5, конец) и ручная работа в «Параметрах» и в ESET.

### Как проверим, что всё работает

1. `.\Get-PrivacyReport.ps1` — у настроек умеренного набора стоит `[как в наборе]`.
2. «Параметры → Центр обновления Windows → Проверить наличие обновлений» — проверка проходит.
3. Microsoft Store открывается, любое приложение обновляется.
4. `winget upgrade` в терминале показывает список без ошибок.
5. «Параметры → Система → Активация» — «Активно».
6. Вход в нужные приложения (браузер, почта, Bitwarden и т. д.) работает.
7. После установки ESET: в журнале ESET видны срабатывания правил брандмауэра из раздела 8, а пункты 2–6 по-прежнему проходят.

---

## 2. Что сейчас с Windows 11

- Текущая версия — **Windows 11 26H2** (вышла 29.09.2026). Для Home и Pro она поддерживается до 10.10.2028. 26H2 ставится поверх 24H2/25H2 небольшим пакетом. Версия 26H1 предназначена только для новых устройств на новых процессорах.
- **Уровни диагностических данных** теперь называются «обязательные» и «необязательные». Значение «выключено» (0) действует только в Enterprise, Education и Server.
- **Recall** («Вспомнить») — снимки экрана с поиском по ним. Работает только на компьютерах **Copilot+** (нужен нейропроцессор от 40 TOPS). На Ryzen 7 7800X3D такого нет, поэтому Recall на этом ПК недоступен. Политики всё равно ставим — как страховку.
- **Click to Do** — действия над тем, что на экране. Тоже функция Copilot+.
- **Copilot** — теперь обычное приложение из Магазина. Старая политика «Отключить Windows Copilot» помечена Microsoft как устаревшая и на новое приложение не действует. Документированный способ — удалить приложение (это делает `Optimize-Windows.ps1 -Group Apps`).
- В «Параметрах» 26H2 раздел «Общие» переименован в **«Рекомендации и предложения»**, появилась отдельная страница **«Персонализированные предложения»** и страница **«Создание текста и изображений»** (какие приложения могут пользоваться встроенным ИИ).
- **Резервное копирование Windows** (настройки и список приложений в облако) работает только при входе в Windows с учётной записью Microsoft. С локальной учётной записью оно не действует.
- Появилось **«Восстановление на момент времени»** — отдельная от классических точек восстановления функция: снимки примерно раз в сутки, хранятся 72 часа.

---

## 3. Чего достичь нельзя

Говорю прямо, чтобы не было ложных ожиданий.

1. **В Pro нельзя политикой выключить телеметрию полностью.** Минимум — «обязательные диагностические данные». Значение 0 Windows в Pro молча считает как 1. Остановить службу DiagTrack (необязательная группа скрипта) или закрыть ей сеть (раздел 8) — способы неподдерживаемые, и «нуля» они тоже не дают: отчёты об ошибках, Edge, служба настроек и «обязательные данные служб» (обновления, лицензии, Магазин, вход) идут отдельно. Последние, по словам Microsoft, от настроек диагностических данных не зависят вовсе.
2. **В Pro нет документированной политики, которая убирает результаты Bing из меню «Пуск».** Политика «Не искать в интернете» действует только в Enterprise и Education. Что остаётся — в разделе 5 (группа Search) и в разделе 8 (правило для `SearchHost.exe`).
3. **Политики «потребительских возможностей» и «Windows: интересное» в Pro не действуют** — Microsoft оставила их для Enterprise и Education. Рекламные плитки, советы и «интересное» в Pro выключаются только руками в «Параметрах» (раздел 6), и крупное обновление Windows может включить часть из них обратно.
4. **Выключение рекламного идентификатора не уменьшает количество рекламы** — так пишет сама Microsoft. Реклама просто перестаёт быть «подобранной».
5. **Нельзя закрыть «всё Microsoft» и сохранить обновления.** Обновления, Магазин, активация, проверка сертификатов и SmartScreen ходят на адреса Microsoft; их список — в разделе 8, блокировать их нельзя.
6. **Список адресов Microsoft неполный по определению.** Microsoft составляла его так: неделя простоя на виртуальной машине с локальной учётной записью, только IPv4. Она сама предупреждает, что у вас результаты могут отличаться и что балансировщики меняются.
7. **Обновления Windows могут вернуть часть настроек.** Политики (раздел реестра `Policies`) держатся надёжно, обычные параметры и задачи планировщика — нет. После крупного обновления стоит снова запустить `Get-PrivacyReport.ps1`.

---

## 4. Что не трогаем и почему

| Что | Почему не трогаем |
| --- | --- |
| **Microsoft Defender** | После установки ESET Windows сама переводит Defender в выключенное состояние — так описано у Microsoft. Вырезать или отключать его скриптом не нужно и вредно. |
| **Защита от подделки (Tamper Protection)** | Она не даёт программам и скриптам менять настройки Defender: правка «как будто проходит», но не действует. На регистрацию стороннего антивируса не влияет. Наши настройки Defender не касаются, поэтому она нам не мешает. |
| **SmartScreen** | Защита от вредных сайтов и файлов. Адреса SmartScreen в списке «не блокировать». |
| **Брандмауэр Windows** | Скриптом не выключаем. ESET со своим брандмауэром сам берёт на себя эту роль. |
| **Центр обновления, Магазин, winget, активация** | Должны работать. Политики обновлений не меняем. |
| **Служба настроек (OneSettings)** | Политика «Отключить загрузку OneSettings» в Pro действует, но Microsoft предупреждает, что часть приложений может перестать работать. В умеренный набор не входит. |
| **Служба DiagTrack** | По умолчанию не трогаем: её отключение Microsoft не поддерживает. Вынесено в необязательную группу. |
| **Местоположение, камера, микрофон** | Это разрешения для приложений — решаются по ходу работы, в «Параметрах». Общий выключатель ломает карты, погоду и поиск устройства. |
| **OneDrive** | Политика запрета есть, но это уже вопрос «пользуюсь или нет». Владелец 23.12.2026 решил удалить: группа `RemoveOneDrive` в `Optimize-Windows.ps1`. |
| **Журнал буфера обмена (Win+V)** | Он локальный. Выключаем только синхронизацию буфера между устройствами. |
| **Список последних файлов и «Рекомендуем» в Пуске** | Это локальное удобство, а не утечка. Убираем только «рекомендованные сайты». |
| **Список языков для сайтов** | Параметр документирован, но после выключения часть сайтов откроется на английском. Оставлено на ваше усмотрение (раздел 6). |
| **Устаревшие политики** | «Отключить Windows Copilot» (устарела), «Разрешить Кортану» (Кортаны больше нет), устаревшие политики Edge — в набор не включены: они ничего не дают. |
| **Paint: Cocreator, Image Creator** | Политики есть и в Pro действуют, но это функции, а не сбор данных. Не трогаем. |
| **Файл hosts** | См. раздел 7. |
| **Сторонние «твикеры», «сборки», чистильщики реестра** | Не используем: непонятно, что именно они меняют, и нет отката. |

---

## 5. Все настройки набора

Как читать таблицы:

- **Где** — параметр реестра и значение, которое ставит скрипт. `HKLM` — настройка на весь компьютер, `HKCU` — только для вашей учётной записи. Раздел `Policies` — это политики: то же самое, что меняет редактор групповой политики.
- **В Pro** — действует ли в вашей редакции, по таблице редакций на странице политики у Microsoft.
- **Источник** — страница Microsoft и степень уверенности: *подтверждено* (ключ и значение есть в документации), *с оговоркой* (есть, но не всё сходится — написано, что именно), *не подтверждено* (в документации Microsoft этого нет).

Все значения имеют тип `REG_DWORD` (целое число).

Про политики Edge с пометкой «с оговоркой»: на страницах шести политик (покупки, рекомендации, Rewards, лента новой вкладки, «Не отслеживать», боковая панель) Microsoft пишет, что они **не применяются к профилю Edge, в который вошли с личной учётной записью Microsoft**. Если в Edge не входить — они должны работать; если входить — эти шесть пунктов выключайте руками в настройках Edge.

Таблицы ниже собраны из перечня настроек (`Privacy.Settings.psd1`) скриптом `Update-Docs.ps1` — руками их не правят.

<!-- BEGIN TABLES -->

### Группа `Telemetry` — Диагностические данные и отзывы

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Уровень данных о работе Windows, которые уходят в Microsoft: обязательные или ещё и необязательные (посещённые сайты в Edge, использование программ, расширенные отчёты о сбоях) | Диагностические данные: только обязательные | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`AllowTelemetry` = `1` | Да | Необязательные данные больше не отправляются; переключатель в Параметрах блокируется | В Параметрах появится надпись «Некоторыми параметрами управляет организация». Программа предварительной оценки Windows (Insider) работать не будет. Значение 0 («выключено») в Pro не действует — Windows считает его как 1 | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-system#allowtelemetry) — подтверждено |
| Иногда Microsoft запрашивает с компьютера дополнительные журналы, чтобы разобрать проблему | Не отправлять дополнительные журналы диагностики | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`LimitDiagnosticLogCollection` = `1` | Да | Журналы не собираются и не уходят | Поддержке Microsoft будет труднее разбирать редкие сбои на вашем ПК | [Microsoft](https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/windows-error-reporting-diagnostics-enablement-guidance) — подтверждено |
| Дамп — снимок памяти программы в момент сбоя; в полном дампе могут оказаться куски ваших документов | Ограничить отправку дампов памяти | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`LimitDumpCollection` = `1` | Да | Уходят только короткие дампы (мини-дамп ядра и краткий дамп программы) | Меньше сведений для исправления ошибок на стороне Microsoft | [Microsoft](https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/windows-error-reporting-diagnostics-enablement-guidance) — подтверждено |
| Всплывающие вопросы «Оцените Windows» от Центра отзывов | Не показывать просьбы оставить отзыв | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection`<br>`DoNotShowFeedbackNotifications` = `1` | Да | Просьбы об отзывах не появляются | Нет | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.16 — подтверждено |
| Как часто Windows может спрашивать отзыв (настройка пользователя) | Частота отзывов: «Никогда» (период) | `HKCU\Software\Microsoft\Siuf\Rules`<br>`PeriodInNanoSeconds` = `0` | Да | То же, что «Никогда» в Параметрах | Нет | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.16 — **с оговоркой:** Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано |
| Вторая половина той же настройки частоты отзывов | Частота отзывов: «Никогда» (число запросов) | `HKCU\Software\Microsoft\Siuf\Rules`<br>`NumberOfSIUFInPeriod` = `0` | Да | То же, что «Никогда» в Параметрах | Нет | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.16 — **с оговоркой:** Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано |
| «Улучшение рукописного ввода и набора»: в Microsoft уходят образцы того, что вы печатаете и пишете пером | Не отправлять образцы набранного и написанного текста | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput`<br>`AllowLinguisticDataCollection` = `0` | Да | Образцы текста не отправляются | Нет заметных | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-textinput#allowlinguisticdatacollection) — подтверждено |
| Windows запоминает слова, которые вы печатаете, чтобы подсказывать их при наборе | Не накапливать набранный текст для личного словаря | `HKCU\Software\Microsoft\InputPersonalization`<br>`RestrictImplicitTextCollection` = `1` | Да | Набранный текст не накапливается | Подсказки слов на экранной клавиатуре перестают подстраиваться под вас | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.21 — **с оговоркой:** Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано |
| То же для письма пером | Не накапливать рукописный ввод для личного словаря | `HKCU\Software\Microsoft\InputPersonalization`<br>`RestrictImplicitInkCollection` = `1` | Да | Рукописный ввод не накапливается | Распознавание почерка перестаёт подстраиваться под вас | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.21 — **с оговоркой:** Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано |
| При первом входе новой учётной записи и после некоторых обновлений Windows показывает экран с переключателями приватности | Не показывать экран «Выберите параметры конфиденциальности» при входе | `HKLM\SOFTWARE\Policies\Microsoft\Windows\OOBE`<br>`DisablePrivacyExperience` = `1` | Да | Экран не появляется и не предлагает заново включить отправку данных | Новая учётная запись этого экрана не увидит: её переключатели останутся такими, как задала Windows, — их выставляют руками или этим же скриптом | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy#disableprivacyexperience) — подтверждено |

### Группа `Advertising` — Реклама и «рекомендации»

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Рекламный идентификатор — номер, по которому приложения узнают вас и подбирают рекламу | Выключить рекламный идентификатор | `HKLM\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo`<br>`DisabledByGroupPolicy` = `1` | Да | Приложения не получают этот номер | Рекламы меньше не станет (так пишет сама Microsoft) — она просто перестанет быть «подобранной под вас» | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy#disableadvertisingid) — подтверждено |
| Windows записывает, какие программы вы запускаете, чтобы «улучшать Пуск и поиск» | Не отслеживать запуски приложений | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced`<br>`Start_TrackProgs` = `0` | Да | Запуски не записываются | В меню «Пуск» пропадёт список «Часто используемые». Возможно, перестанет запоминаться и история окна «Выполнить» (Win+R) — в документации этого нет, проверьте на своём ПК | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.1 — **с оговоркой:** Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано |
| «Персонализированные предложения»: Windows подбирает советы, рекламу и рекомендации по вашим диагностическим данным | Не подбирать советы и рекламу по диагностическим данным | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableTailoredExperiencesWithDiagnosticData` = `1` | Да | Диагностические данные не используются для подбора рекламы | Нет | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowtailoredexperienceswithdiagnosticdata) — подтверждено |
| Windows показывает предложения не только от Microsoft, но и от сторонних издателей | Не предлагать приложения и сервисы сторонних фирм | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableThirdPartySuggestions` = `1` | Да | Сторонние предложения не показываются | Предложения самой Microsoft остаются (их полностью убирают только политики Enterprise) | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowthirdpartysuggestionsinwindowsspotlight) — подтверждено |
| В разделе «Рекомендуем» меню «Пуск» Windows показывает сайты, подобранные по истории браузера | Убрать «рекомендованные сайты» из меню «Пуск» | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Explorer`<br>`HideRecommendedPersonalizedSites` = `1` | Да | Сайты в «Пуске» не показываются | Нет | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-start#hiderecommendedpersonalizedsites) — подтверждено |
| Windows сама ставит и предлагает приложения и игры из Магазина | Выключить «потребительские возможности» (установка рекламных приложений) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableWindowsConsumerFeatures` = `1` | **Нет** — только Enterprise и Education | В Enterprise и Education рекламные приложения не ставятся | В Pro НЕ действует: Microsoft оставила эту политику только для Enterprise и Education | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowwindowsconsumerfeatures) — подтверждено, включая то, что в Pro не действует: Только Enterprise и Education; в Pro не действует |
| Всплывающие советы и подсказки по Windows | Выключить советы Windows | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableSoftLanding` = `1` | **Нет** — только Enterprise и Education | В Enterprise и Education советы не показываются | В Pro НЕ действует; в Pro советы выключаются только руками в Параметрах | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowwindowstips) — подтверждено, включая то, что в Pro не действует: Только Enterprise и Education; в Pro не действует |
| «Интересное» (Spotlight) — картинки, советы и предложения на экране блокировки и в системе | Выключить «Windows: интересное» целиком | `HKCU\Software\Policies\Microsoft\Windows\CloudContent`<br>`DisableWindowsSpotlightFeatures` = `1` | **Нет** — только Enterprise и Education | В Enterprise и Education выключает всё разом | В Pro НЕ действует; в Pro фон экрана блокировки меняется руками в Параметрах | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowwindowsspotlight) — подтверждено, включая то, что в Pro не действует: Только Enterprise и Education; в Pro не действует |
| Microsoft может менять закреплённые значки и подсказки через облако | Выключить содержимое, подбираемое из облака (значки на панели задач) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableCloudOptimizedContent` = `1` | **Нет** — только Enterprise и Education | В Enterprise и Education панель задач не меняется извне | В Pro НЕ действует | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#disablecloudoptimizedcontent) — подтверждено, включая то, что в Pro не действует: Только Enterprise и Education; в Pro не действует |
| Сообщения вида «закончилось место в OneDrive», «продлите Microsoft 365» | Выключить напоминания о подписках и учётной записи Microsoft | `HKLM\SOFTWARE\Policies\Microsoft\Windows\CloudContent`<br>`DisableConsumerAccountStateContent` = `1` | **Нет** — только Enterprise и Education | В Enterprise и Education такие сообщения не показываются | В Pro НЕ действует | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#disableconsumeraccountstatecontent) — подтверждено, включая то, что в Pro не действует: Только Enterprise и Education; в Pro не действует |

### Группа `Search` — Поиск в меню «Пуск»

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Поиск Windows может использовать ваше местоположение | Поиску не давать местоположение | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`AllowSearchToUseLocation` = `0` | Да | Местоположение в поиск не передаётся | Нет заметных | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#allowsearchtouselocation) — подтверждено |
| В окне поиска Windows показывает картинки, «события дня» и ссылки из интернета | Выключить «главное в поиске» (картинки и новости в окне поиска) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`EnableDynamicContentInWSB` = `0` | Да | Окно поиска становится чистым и не тянет содержимое из сети | Нет | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#allowsearchhighlights) — подтверждено |
| Поиск Windows может показывать письма и файлы из облачной учётной записи | Не искать в облаке (OneDrive, Outlook) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`AllowCloudSearch` = `0` | Да | Запросы не уходят в облачные сервисы | В поиске не будет писем и файлов из облака (с локальной учётной записью их и так нет) | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#allowcloudsearch) — подтверждено: политика и ключ — на странице Microsoft; имя параметра AllowCloudSearch и значения 0, 1, 2 сверены по шаблону политик Windows (Search.admx) |
| Меню «Пуск» отправляет набранный текст в Bing и показывает результаты из интернета | Политика «Не разрешать поиск в интернете» | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`DisableWebSearch` = `1` | Не подтверждено | Скорее всего, никакого: политика осталась от старого поиска Windows | Вреда нет, но и пользы, вероятно, тоже. Рабочий способ в Pro — правило брандмауэра для SearchHost.exe (см. раздел про ESET) | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 2.1 — **не подтверждено:** По документации не подтверждено для Windows 11: в шаблоне политик Windows (Search.admx) у этой политики указано «поддерживается: Windows XP и Windows Server 2003 с Windows Search 3.01». В инструкции Microsoft для Enterprise ключ назван, но в Windows 11 он, скорее всего, ничего не делает |
| Главная политика, которая убирает результаты из интернета в поиске Windows | Политика «Не искать в интернете и не показывать результаты из интернета» | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Search`<br>`ConnectedSearchUseWeb` = `0` | **Нет** — только Enterprise и Education | В Enterprise и Education результаты из интернета пропадают | В Pro НЕ действует — так указано в таблице редакций на странице политики | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#donotusewebresults) — подтверждено, включая то, что в Pro не действует: Только Enterprise и Education; в Pro не действует |
| Политика Проводника «Отключить показ недавних поисковых запросов»; по сторонним сведениям заодно убирает результаты Bing из «Пуска» | Выключить подсказки в поле поиска (не подтверждено для «Пуска») | `HKCU\Software\Policies\Microsoft\Windows\Explorer`<br>`DisableSearchBoxSuggestions` = `1` | Не подтверждено | Возможно, уберёт результаты из интернета в «Пуске» в Pro | Проводник перестанет подсказывать прошлые запросы. Действие на «Пуск» Microsoft не обещает — может перестать работать после обновления | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer#disablesearchboxsuggestions) — **не подтверждено:** По документации не подтверждено: Microsoft описывает эту политику только как «не показывать недавние запросы в поле поиска Проводника». То, что она убирает результаты Bing из «Пуска», — сведения из сторонних источников |

### Группа `AI` — Recall, Click to Do, ИИ в Paint и Блокноте

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Recall («Вспомнить») делает снимки экрана каждые несколько секунд и строит по ним поиск. Работает только на компьютерах Copilot+ с нейропроцессором — на Ryzen 7 7800X3D его нет | Запретить включение Recall | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI`<br>`AllowRecallEnablement` = `0` | Да | Recall нельзя включить, его части удаляются. На этом ПК — страховка на будущее | Нужна перезагрузка. Recall будет недоступен, даже если когда-нибудь захочется его попробовать (вернуть — через Undo) | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#allowrecallenablement) — подтверждено |
| Вторая политика Recall: запрещает сохранять снимки экрана | Запретить сохранение снимков экрана для Recall | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI`<br>`DisableAIDataAnalysis` = `1` | Да | Снимки не сохраняются, уже сделанные удаляются | Нет (на этом ПК Recall и так недоступен) | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableaidataanalysis) — подтверждено |
| Click to Do разбирает содержимое экрана и предлагает действия с текстом и картинками (тоже функция Copilot+) | Выключить Click to Do | `HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsAI`<br>`DisableClickToDo` = `1` | Да | Содержимое экрана не разбирается | Функция пропадёт; на ПК без нейропроцессора её и так нет | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableclicktodo) — **с оговоркой:** Политика описана и отмечена как работающая в Pro, но в графе «версия Windows» у неё стоит Windows Insider Preview |
| Рисует картинку по наброску и описанию | Paint: выключить Cocreator | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint`<br>`DisableCocreator` = `1` | Да | Кнопка исчезает, текст и картинки не уходят в облако Microsoft | Нет этой функции в Paint; сам Paint работает | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disablecocreator) — подтверждено |
| Создаёт картинку по описанию через облако Microsoft | Paint: выключить создание картинок | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint`<br>`DisableImageCreator` = `1` | Да | Кнопка исчезает, текст и картинки не уходят в облако Microsoft | Нет этой функции в Paint; сам Paint работает | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableimagecreator) — подтверждено |
| Дорисовывает выделенное место по описанию | Paint: выключить дорисовку | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint`<br>`DisableGenerativeFill` = `1` | Да | Кнопка исчезает, текст и картинки не уходят в облако Microsoft | Нет этой функции в Paint; сам Paint работает | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disablegenerativefill) — подтверждено |
| Переписывает и сокращает текст через облако Microsoft | Блокнот: выключить ИИ | `HKLM\SOFTWARE\Policies\WindowsNotepad`<br>`DisableAIFeatures` = `1` | Да | Кнопка исчезает, текст и картинки не уходят в облако Microsoft | Нет переписывания и сокращения текста; сам Блокнот работает | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/manage-notepad) — подтверждено |

### Группа `Widgets` — Виджеты и лента новостей

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Панель виджетов (Win+W) с погодой и лентой новостей MSN, в ленте — реклама | Выключить виджеты | `HKLM\SOFTWARE\Policies\Microsoft\Dsh`<br>`AllowNewsAndInterests` = `0` | Да | Нет ленты MSN, нет фоновых запросов к ней, значок погоды уходит с панели задач | Виджеты пропадают целиком, включая погоду на панели задач | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-newsandinterests#allownewsandinterests) — подтверждено |

### Группа `Sync` — Журнал действий и облачная синхронизация

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Журнал действий — запись о том, какие приложения и файлы вы открывали | Выключить журнал действий | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`EnableActivityFeed` = `0` | Да | Журнал не ведётся | Нет заметных (временной шкалы в Windows 11 уже нет) | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.22 — подтверждено |
| Вторая политика журнала действий: запись на самом ПК | Не сохранять журнал действий на этом компьютере | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`PublishUserActivities` = `0` | Да | Действия не записываются | Нет заметных | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.22 — подтверждено |
| Третья политика журнала действий: отправка в облако | Не отправлять журнал действий в Microsoft | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`UploadUserActivities` = `0` | Да | Журнал не уходит в Microsoft | Нет заметных | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 18.22 — подтверждено |
| Скопированное может уходить в облако, чтобы вставить на другом устройстве | Не синхронизировать буфер обмена между устройствами | `HKLM\SOFTWARE\Policies\Microsoft\Windows\System`<br>`AllowCrossDeviceClipboard` = `0` | Да | Содержимое буфера (в том числе пароли) не покидает компьютер | Нельзя скопировать на ПК и вставить на телефоне. Локальный журнал буфера (Win+V) продолжает работать | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy#allowcrossdeviceclipboard) — подтверждено |
| Windows копирует в учётную запись Microsoft настройки, пароли Wi-Fi, список приложений | Выключить синхронизацию параметров Windows с облаком | `HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync`<br>`DisableSettingSync` = `2` | Да | Настройки не уходят в облако, даже если позже войти в Windows с учётной записью Microsoft | Настройки не переедут на другой ПК сами; «Резервное копирование Windows» в облако не сработает | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 21 — подтверждено |
| Вторая половина той же политики синхронизации | Не давать включить синхронизацию обратно из Параметров | `HKLM\SOFTWARE\Policies\Microsoft\Windows\SettingSync`<br>`DisableSettingSyncUserOverride` = `1` | Да | Синхронизация не включится случайно | Чтобы включить, придётся вернуть настройку (Undo) | [Microsoft](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services), раздел 21 — подтверждено |

### Группа `Edge` — Microsoft Edge

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Данные о работе браузера, которые Edge отправляет в Microsoft (0 — выключено, 1 — обязательные, 2 — и необязательные) | Edge: только обязательные диагностические данные | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`DiagnosticData` = `1` | Да | Не отправляются сведения о посещённых сайтах и использовании функций | В Edge появится «Управляется вашей организацией». Значение 0 Microsoft называет нерекомендуемым, поэтому ставим 1 | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/diagnosticdata) — подтверждено |
| Edge передаёт историю просмотра для подбора рекламы, новостей и поиска | Edge: не использовать историю просмотра для рекламы | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`PersonalizationReportingEnabled` = `0` | Да | История не используется для рекламы | Нет | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/personalizationreportingenabled) — подтверждено |
| Кнопка «Отправить отзыв» и всплывающие опросы в Edge | Edge: выключить отзывы и опросы | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`UserFeedbackAllowed` = `0` | Да | Опросы не появляются | Нельзя отправить отзыв из браузера | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/userfeedbackallowed) — подтверждено |
| На страницах магазинов Edge отправляет сведения о товаре и показывает купоны и сравнение цен | Edge: выключить «покупки» (купоны, сравнение цен) | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`EdgeShoppingAssistantEnabled` = `0` | Да | Страницы магазинов не разбираются | Нет купонов и истории цен | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/edgeshoppingassistantenabled) — **с оговоркой:** По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано |
| Всплывающие «попробуйте эту функцию Edge» | Edge: выключить рекомендации и рекламу функций | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`ShowRecommendationsEnabled` = `0` | Да | Подсказки-реклама не появляются | Нет | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/showrecommendationsenabled) — **с оговоркой:** По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано |
| Настраиваемые фоны, подсказки и рекомендации служб Microsoft в Edge | Edge: выключить подборки и рекомендации Microsoft | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`SpotlightExperiencesAndRecommendationsEnabled` = `0` | Да | Рекомендации не показываются | Нет | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/spotlightexperiencesandrecommendationsenabled) — подтверждено |
| Программа баллов Microsoft Rewards и её уведомления | Edge: убрать Microsoft Rewards | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`ShowMicrosoftRewards` = `0` | Да | Нет значка и уведомлений Rewards | Нельзя копить баллы из Edge | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/showmicrosoftrewards) — **с оговоркой:** По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано |
| Лента MSN с новостями и рекламой на странице новой вкладки | Edge: убрать ленту новостей с новой вкладки | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`NewTabPageContentEnabled` = `0` | Да | Новая вкладка без ленты и без запросов к MSN | Нет новостей на новой вкладке | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/newtabpagecontentenabled) — **с оговоркой:** По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано |
| Заголовок Do Not Track — просьба к сайтам не следить за вами | Edge: отправлять сайтам просьбу «не отслеживать» | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`ConfigureDoNotTrack` = `1` | Да | Сайты, которые уважают просьбу, следят меньше | Большинство сайтов эту просьбу не выполняет | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/configuredonottrack) — **с оговоркой:** По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано |
| Экран первого запуска и заставка, где Edge предлагает войти и перенести данные | Edge: не показывать мастер первого запуска | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`HideFirstRunExperience` = `1` | Да | Нет экрана первого запуска и заставки | Про синхронизацию Edge всё равно спросит при запуске (так написано у Microsoft); перенос закладок из другого браузера придётся запускать из настроек Edge | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/hidefirstrunexperience) — подтверждено |
| Боковая панель Edge — полоса справа с мини-приложениями | Edge: выключить боковую панель | `HKLM\SOFTWARE\Policies\Microsoft\Edge`<br>`HubsSidebarEnabled` = `0` | Да | Нет боковой панели и её фоновых запросов | Мини-приложения боковой панели недоступны. Значок Copilot на панели инструментов эта политика НЕ убирает: начиная с Edge 141 им управляет только политика Microsoft365CopilotChatIconEnabled, а она по описанию Microsoft действует лишь в рабочих профилях (Entra ID) — на домашнем ПК её ставить бесполезно, поэтому в наборе её нет | [Microsoft](https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/hubssidebarenabled) — **с оговоркой:** По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано |

### Группа `DeliveryOptimization` — Раздача обновлений другим компьютерам

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Оптимизация доставки: части обновлений и приложений Магазина могут скачиваться с других компьютеров и раздаваться им. По документации Microsoft, по умолчанию обмен идёт только между компьютерами одной домашней сети | Обновления качать только с серверов Microsoft (без обмена с другими ПК) | `HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization`<br>`DODownloadMode` = `0` | Да | ПК ничего не раздаёт и ничего не берёт у других компьютеров; обновления идут как обычно, напрямую с серверов Microsoft | Компьютеры в домашней сети перестают делиться обновлениями друг с другом — каждый качает своё сам | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-deliveryoptimization#dodownloadmode) — подтверждено<br>[Microsoft, вторая страница](https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services) — имя параметра DODownloadMode, раздел 28 |

### Группа `Tasks` — Задачи планировщика (программа улучшения качества)

Применяется по умолчанию.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Задача программы улучшения качества. По описанию Microsoft, собирает и отправляет данные об использовании, только если пользователь согласился участвовать в программе | Отключить задачу Consolidator | Планировщик заданий:<br>`\Microsoft\Windows\Customer Experience Improvement Program\Consolidator`<br>→ отключить | Да (от редакции не зависит) | Задача не запускается вовсе — даже если участие в программе когда-нибудь окажется включённым | Нет заметных | [Microsoft](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration) — **с оговоркой:** Microsoft советует отключать эту задачу только в руководстве по настройке виртуальных рабочих столов (VDI), не для домашних ПК |
| Задача программы улучшения качества для USB: собирает сведения о USB-устройствах | Отключить задачу UsbCeip | Планировщик заданий:<br>`\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip`<br>→ отключить | Не подтверждено | Задача не запускается | Нет заметных | [Microsoft](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration) — **не подтверждено:** По документации не подтверждено: в руководстве Microsoft этой задачи нет, назначение известно только из описания самой задачи в Windows |
| Собирает и отправляет данные о проверках диска (если включена программа улучшения качества) | Отключить задачу Autochk\Proxy | Планировщик заданий:<br>`\Microsoft\Windows\Autochk\Proxy`<br>→ отключить | Да (от редакции не зависит) | Задача не запускается | Нет заметных; сама проверка диска работает как прежде | [Microsoft](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration) — **с оговоркой:** Microsoft советует отключать эту задачу только в руководстве по настройке виртуальных рабочих столов (VDI) |
| Отправляет в Microsoft общие сведения о дисках и системе | Отключить задачу DiskDiagnosticDataCollector | Планировщик заданий:<br>`\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector`<br>→ отключить | Да (от редакции не зависит) | Задача не запускается | Нет заметных; предупреждения о сбоях диска (SMART) от неё не зависят | [Microsoft](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration) — **с оговоркой:** Microsoft советует отключать эту задачу только в руководстве по настройке виртуальных рабочих столов (VDI) |

### Группа `AppExperienceTasks` — Задача оценки совместимости (по желанию)

**Необязательная:** применяется, только если назвать её явно — `.\Set-Privacy.ps1 -Group AppExperienceTasks`.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Собирает сведения о программах и устройствах, чтобы оценить готовность к новой версии Windows | Отключить задачу оценки совместимости (старое имя) | Планировщик заданий:<br>`\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser`<br>→ отключить | Да (от редакции не зависит) | Меньше сведений о составе программ уходит в Microsoft; нет фоновой нагрузки на диск | Windows Update хуже знает, готов ли ПК к новой версии Windows: крупное обновление может задержаться | [Microsoft](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration) — **с оговоркой:** В руководстве Microsoft по VDI задача названа «Compatibility»; это старое имя, в Windows 11 26H2 задача называется иначе (см. следующую строку) |
| Та же задача под именем, которое она носит в Windows 11 26H2 | Отключить задачу оценки совместимости (имя в Windows 11 26H2) | Планировщик заданий:<br>`\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp`<br>→ отключить | Да (от редакции не зависит) | Меньше сведений о составе программ уходит в Microsoft; нет фоновой нагрузки на диск | Windows Update хуже знает, готов ли ПК к новой версии Windows: крупное обновление может задержаться | [Microsoft](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration) — **с оговоркой:** Точное имя задачи взято с Windows 11 26H2 (сборка 26300); в руководстве Microsoft по VDI она названа «Compatibility» |

### Группа `DiagTrackService` — Служба телеметрии DiagTrack (по желанию)

**Необязательная:** применяется, только если назвать её явно — `.\Set-Privacy.ps1 -Group DiagTrackService`.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Служба «Функциональные возможности для подключённых пользователей и телеметрия» — именно она собирает и отправляет диагностические данные | Остановить и отключить службу DiagTrack | Служба `DiagTrack`<br>→ остановить, тип запуска «Отключена» | Да (от редакции не зависит) | Диагностические данные Windows, в том числе обязательные, эта служба больше не собирает и не отправляет | Это не «ноль данных»: отчёты об ошибках, Edge, служба настроек и «обязательные данные служб» (обновления, лицензии, Магазин) идут своими путями. Способ не поддерживается Microsoft: крупное обновление может включить службу обратно. Не работает программа предварительной оценки Windows (Insider) — ей нужны необязательные данные; Центр отзывов может не приложить диагностику к отзыву; могут хуже работать средства устранения неполадок и оценка совместимости обновлений. Более мягкая замена — правила ESET | [Microsoft](https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration) — **с оговоркой:** Microsoft упоминает отключение этой службы только в руководстве по VDI, со словами «можно отключить в сети без интернета». Для домашних ПК такого совета нет<br>[Microsoft, вторая страница](https://learn.microsoft.com/en-us/windows/privacy/required-service-data) — какие данные идут помимо диагностических |

### Группа `ErrorReporting` — Отчёты об ошибках Windows (по желанию)

**Необязательная:** применяется, только если назвать её явно — `.\Set-Privacy.ps1 -Group ErrorReporting`.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| После сбоя программы Windows отправляет отчёт (а иногда и дамп памяти) в Microsoft | Выключить отчёты об ошибках Windows | `HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting`<br>`Disabled` = `1` | Да | Отчёты о сбоях не уходят | Windows перестанет искать решения для сбоев; разработчикам программ не придут ваши отчёты | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-errorreporting#disablewindowserrorreporting) — подтверждено |

### Группа `Speech` — Распознавание речи в облаке (по желанию)

**Необязательная:** применяется, только если назвать её явно — `.\Set-Privacy.ps1 -Group Speech`.

| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |
| --- | --- | --- | --- | --- | --- | --- |
| Голос отправляется в Microsoft для распознавания (голосовой ввод Win+H, диктовка) | Выключить распознавание речи в облаке | `HKLM\SOFTWARE\Policies\Microsoft\InputPersonalization`<br>`AllowInputPersonalization` = `0` | Да | Голос не уходит в облако | Перестаёт работать голосовой ввод (Win+H) и диктовка в приложениях, которые используют облако Microsoft | [Microsoft](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy#allowinputpersonalization) — подтверждено |

### Сводка по набору

| Показатель | Сколько |
| --- | --- |
| Всего настроек приватности в перечне | 61 |
| из них параметров реестра / задач планировщика / служб | 54 / 6 / 1 |
| Подтверждено документацией Microsoft | 40 |
| — из них действуют в Pro | 34 |
| — из них только Enterprise и Education (в Pro пропускаются) | 6 |
| В документации есть, но с оговоркой | 18 |
| По документации не подтверждено (только с ключом `-IncludeUnconfirmed`) | 3 |
| В группах по умолчанию | 56 |
| Реально применится в Pro при запуске без ключей | 47 |

<!-- END TABLES -->

---

## 6. Что сделать руками в «Параметрах»

Здесь то, что скриптом не делается: либо у Microsoft нет документированного параметра, либо политика в Pro не действует. Названия даю по английской справке Microsoft; в русской Windows перевод может немного отличаться.

**При первой настройке Windows (экраны после установки):** на всех экранах про данные, рекламу, «индивидуальные возможности», поиск устройства и рукописный ввод отвечайте «Нет» / «Только обязательные».

**Параметры → Конфиденциальность и защита → Рекомендации и предложения** (описано у Microsoft):

- «Показывать мне персонализированную рекламу по рекламному идентификатору» — выкл. (скрипт уже закрыл это политикой).
- «Улучшать Пуск и поиск, отслеживая запуски приложений» — выкл. (скрипт уже выключил).
- «Показывать рекомендуемое содержимое в приложении Параметры» — **выкл. руками**.
- «Разрешить сайтам показывать местное содержимое по моему списку языков» — на ваш выбор: если выключить, часть сайтов откроется на английском.

**Параметры → Конфиденциальность и защита → Персонализированные предложения** (описано у Microsoft):

- «Получать персонализированные советы, рекламу и рекомендации на основе моих действий в Windows» — выкл. (скрипт уже закрыл это политикой).

**Параметры → Конфиденциальность и защита → Диагностика и отзывы:**

- «Отправлять необязательные диагностические данные» — после скрипта выключено и заблокировано.
- «Удалить диагностические данные» — нажать один раз, чтобы стереть уже собранное.

**Параметры → Конфиденциальность и защита → Разрешения поиска** (описано у Microsoft, страница «Windows Search and Privacy»):

- «Журнал поиска на этом устройстве» — выкл. и «Очистить журнал».
- «Поиск содержимого в облаке» — выкл. для обеих учётных записей.

**Параметры → Персонализация → Экран блокировки** (переключатель значится в каталоге параметров Microsoft; что именно он отключает, отдельной страницей не описано):

- Вместо «Windows: интересное» выбрать «Фото» или «Слайд-шоу».
- Снять галочку «Отображать забавные факты, шутки, подсказки…».

**Параметры → Персонализация → Пуск** (переключатель значится в каталоге параметров Microsoft; подробного описания нет):

- «Показывать рекомендации с советами, сочетаниями клавиш, новыми приложениями» — выкл.

**Параметры → Система → Уведомления → Дополнительные параметры** (*по документации не подтверждено*: в справке Microsoft эти три галочки не описаны, но это обычные переключатели, и вреда от них нет):

- «Показывать экран приветствия Windows после обновлений» — снять.
- «Предлагать способы завершить настройку устройства» — снять.
- «Получать советы и предложения при использовании Windows» — снять.

**Проводник → три точки → Параметры → Вид** (*по документации не подтверждено*):

- «Показывать уведомления поставщика синхронизации» — снять (это реклама OneDrive в Проводнике).

**Microsoft Edge** (если будете им пользоваться): пройдитесь по странице «Параметры → Конфиденциальность, поиск и службы» и выключите то, что не нужно. Главное скрипт уже закрыл политиками — такие пункты будут серыми, с пометкой «управляется организацией».

- **Значок Copilot в Edge** политикой на домашнем ПК не убрать (см. строку «боковая панель» в таблице Edge). По описанию Microsoft, у пользователя есть свой переключатель «Показывать Copilot» в настройках Edge — выключите его руками.
- Если входите в Edge с личной учётной записью Microsoft — выключите руками ещё и покупки, рекомендации, Rewards, ленту новой вкладки и включите «Не отслеживать»: политики для них в таком профиле не действуют.

---

## 7. Четыре вещи, которые полезно понимать

### Точки восстановления

- Скрипты перед первым изменением пробуют создать точку восстановления командой `Checkpoint-Computer`.
- **Защита системы может быть выключена** — тогда точку создать нельзя. Скрипт напишет об этом и продолжит работу (откат через `Undo-Privacy.ps1` от точки не зависит).
- **Windows не создаёт больше одной точки за 24 часа.** Если точка уже была сделана сегодня, новая не появится, причём команда ошибку не выдаёт — только предупреждение. Поэтому скрипт проверяет по факту: появилась новая точка или нет — и честно пишет результат.
- Ограничение частоты задаётся параметром `SystemRestorePointCreationFrequency` в `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore` (минуты; 0 — без ограничения). Скрипт его не меняет.
- Команда `Checkpoint-Computer` есть только в Windows PowerShell 5.1. В PowerShell 7 её нет — ещё одна причина запускать скрипты в 5.1.

### Как устроен откат

- Перед каждым изменением скрипт записывает в `privacy-state.json`, что было раньше: значение и тип параметра (или «параметра не было»), состояние задачи, тип запуска службы, прежнюю схему питания. Запись делается один раз: повторный запуск `Set-Privacy.ps1` её не перезаписывает. Файл пишется с принудительным сбросом на диск.
- `.\Undo-Privacy.ps1` возвращает всё по этим записям; `.\Undo-Privacy.ps1 -Id Edge.*` — только часть. Параметры, которых раньше не было, удаляются; ключи реестра, созданные скриптом, удаляются, только если остались пустыми.
- **Если после настройки значение кто-то менял** (вы сами в «Параметрах», другая программа), откат его не трогает и пишет «пропуск» — чтобы не затереть чужую правку. Вернуть прежнее значение всё равно: `.\Undo-Privacy.ps1 -Force`.
- **Личные настройки (раздел `HKCU`) возвращаются той учётной записи, у которой менялись.** Для этого она должна быть в системе: её раздел реестра загружен, только пока она вошла. Если нет — откат напишет «пропуск» и оставит запись на потом.
- **Преграда от подмены файла.** Откат работает с правами администратора, а файл состояния лежит в обычной папке. Поэтому откат выполняет только те записи, у которых имя и место (ключ и параметр, задача, служба) совпадают с перечнем настроек. Остальное он пропускает и просит явного разрешения: `-IncludeUnlisted`. Этот ключ понадобится и вам самому, если настройку из перечня убрали или перенесли: сначала посмотрите `.\Undo-Privacy.ps1 -WhatIf -IncludeUnlisted`, потом разрешайте. Почему так, а не «спрятать файл в `ProgramData`»: файл остаётся рядом со скриптами, как и задумано, и его можно носить вместе с папкой.
- **Чего преграда не закрывает — честно.** Откат проверяет, *куда* писать (место из перечня, учётная запись — обычная), но *что* вернуть — прежнее значение и его тип — берёт из файла: прежнее значение могло быть любым, сверить его не с чем. Тот, кто может править файл состояния, может подсунуть свои значения настройкам из перечня (в том числе политикам). Поэтому файл надо беречь от чужой правки; сам откат ему доверяет в пределах мест перечня.
- В путь реестра подставляется только идентификатор обычной учётной записи (локальной, доменной или Microsoft Entra). Запись со служебным или искажённым идентификатором делает файл состояния негодным целиком — скрипты откажутся с ним работать.
- Ключи реестра удаляются только в тех ветках, где скрипт их создаёт (`…\Policies\Microsoft\…` и несколько названных поимённо), и только пустые. В остальных ветках ключ останется, даже пустой, — откат об этом напишет.
- **Учётную запись удалили.** Её личные настройки вернуть некуда, и запись осталась бы в файле навсегда. Снять такие записи: `.\Undo-Privacy.ps1 -DropMissingUsers` — скрипт покажет, что именно снял и какое прежнее значение там хранилось.
- Если в перечне у настройки поменяли ключ или имя параметра, для нового места заводится своя запись, а старая остаётся — откат вернёт оба места.
- Файл состояния имеет номер формата (сейчас 2). Файл другого формата скрипты не читают и прямо об этом говорят.
- Файл привязан к установленной Windows (по её внутреннему идентификатору), а не к имени компьютера: переименовать ПК можно, перенести файл на другой ПК — нельзя.
- С ключом `-Confirm` скрипты спрашивают про каждое изменение один раз; итог («изменено», «возвращено») пишется по факту, после проверки.
- Точку восстановления сам откат не создаёт.
- Удалённые приложения откат не возвращает (см. `OPTIMIZE.md`).

### Почему не файл hosts

Часто советуют вписать адреса телеметрии в файл `hosts`. Мы так не делаем:

- **Microsoft Defender считает изменённый hosts угрозой.** У Microsoft есть статья о срабатывании `SettingsModifier:Win32/PossibleHostsFileHijack` на изменённый файл hosts. То, что современный Defender помечает именно адреса телеметрии в hosts, — сведения из сторонних сообщений (*по документации не подтверждено*).
- **В hosts нет масок.** Адреса вида `*-umwatsonc.events.data.microsoft.com` туда не записать, а Microsoft использует именно такие.
- **Часть компонентов Windows может обходить hosts** — *по документации не подтверждено*, но об этом пишут давно, и проверить это на своём ПК трудно.
- Нет журнала: не видно, что заблокировано и когда.

У ESET этих недостатков нет: в списке заблокированных адресов есть маски, у правил есть журнал и выключатель (куда что вводить — раздел 8).

### PowerShell 5.1 и 7 — что важно для этих скриптов

- В Windows 11 встроен **Windows PowerShell 5.1** (`powershell.exe`). PowerShell 7 (`pwsh.exe`) ставится отдельно. Скрипты рассчитаны на 5.1.
- В 5.1 нет операторов `??`, `?.`, `a ? b : c`, `&&`, `||` и ключа `ConvertFrom-Json -AsHashtable` — в скриптах они не используются.
- **Кодировка.** PowerShell 5.1 читает файл без метки BOM как текст в старой кодировке Windows, и русские буквы превращаются в мусор (а иногда и ломают скрипт). Поэтому все `.ps1` и `.psd1` сохранены в **UTF-8 с BOM**. Если будете править — сохраняйте так же (в VS Code: «UTF-8 with BOM»).
- **Реестр.** `HKLM` — общий для компьютера, `HKCU` — личный раздел того, кто запустил скрипт. 32-разрядная программа на 64-разрядной Windows видит часть `HKLM\SOFTWARE` в «зеркале» `WOW6432Node`, и политика, записанная туда, не действует. Скрипты всегда открывают 64-разрядное представление и отказываются работать из 32-разрядной оболочки.
- **`-WhatIf`.** Скрипты объявлены с `SupportsShouldProcess`: с ключом `-WhatIf` каждое изменение только показывается. Проверка стоит в самих скриптах, потому что некоторые команды Windows (`Checkpoint-Computer`, `Disable-ScheduledTask`) сами `-WhatIf` не понимают.
- **`#Requires -RunAsAdministrator`** в начале скрипта: без прав администратора PowerShell его просто не запустит и объяснит почему.

---

## 8. Адреса для брандмауэра ESET

### Сначала главное: куда в ESET вводятся адреса

По справке ESET:

- **Правило брандмауэра** («Расширенные параметры → Защита → Защита доступа к сети → Брандмауэр → Правила») принимает в поле «Удалённый узел» только **IP-адреса, диапазоны и подсети** — не имена. Зато правило можно привязать к **программе** или к **службе Windows**.
- **Имена сайтов с масками** (`*` и `?`) вводятся в другом месте: «Расширенные параметры → Защита → Защита доступа в интернет → Управление списком URL-адресов → **Список заблокированных адресов**». Можно вставить сразу много адресов («Ввести несколько значений»).

IP-адреса серверов Microsoft постоянно меняются (Microsoft сама пишет про балансировщики), поэтому список IP я не даю: он устареет за недели.

**Главная оговорка — читать обязательно.** Список заблокированных адресов работает через проверку трафика, а для защищённых соединений (HTTPS) — через проверку SSL/TLS. По справке ESET, режим проверки SSL/TLS по умолчанию («Автоматический») проверяет **только подходящие программы — браузеры и почтовые клиенты**. Служба телеметрии DiagTrack, отчёты об ошибках и поиск в «Пуске» (`SearchHost.exe`) — не браузеры, а части Windows. Значит, **при настройках ESET по умолчанию список адресов телеметрию Windows, скорее всего, не остановит**: он сработает в Edge и других браузерах, но не для служб. Проверить это на этом компьютере я не мог.

Поэтому рабочая схема такая:

| Способ | Что вводить | Что это даёт |
| --- | --- | --- |
| **Б. Правило брандмауэра для программы** — основной | Запретить исходящие соединения для `C:\Windows\SystemApps\MicrosoftWindows.Client.CBS_cw5n1h2txyewy\SearchHost.exe` | Способ из инструкции Microsoft (там он описан для брандмауэра Windows): поиск в «Пуске» перестаёт ходить в интернет, поиск по компьютеру работает. Файл в ESET выбирайте **кнопкой обзора**, а не вписывайте путь с `%windir%`: поймёт ли ESET переменную, я не проверял. |
| **В. Правило брандмауэра для службы** — если нужна строгость | Запретить исходящие соединения для службы **DiagTrack** («Функциональные возможности для подключённых пользователей и телеметрия») | ESET умеет выбирать службу в правиле. У Microsoft такого совета нет — *по документации не подтверждено*. Закрывает телеметрию Windows независимо от имён и адресов. Побочные эффекты те же, что у отключения службы (см. группу `DiagTrackService` в разделе 5). |
| **А. Список заблокированных адресов** — дополнение | Имена из списков 1 и 2 ниже | Работает для браузеров (реклама и лента MSN в Edge, страницы сбора данных). Для служб Windows при настройках по умолчанию, скорее всего, не действует — см. оговорку выше. |

Отчёты об ошибках Windows правилом для службы DiagTrack не закрываются — их отправляет другой компонент. Для них есть документированная политика: необязательная группа `ErrorReporting` (`.\Set-Privacy.ps1 -Group ErrorReporting`).

**Чего НЕ делать ради способа А.**

- **Не включайте в ESET проверку SSL/TLS «для всех программ»** (режим на основе политики или ручное добавление служб Windows в проверяемые). Microsoft прямо пишет, что вмешательство в защищённые соединения Центра обновления — частая причина сбоев: из-за проверки SSL для адресов `adl.windows.com`, `settings-win.data.microsoft.com` и `settings.data.microsoft.com` на компьютере остаётся устаревшая «задержка обновления версии», и новая версия Windows не предлагается. Про `settings-win.data.microsoft.com` и `adl.windows.com` сказано: нужны для работы Центра обновления.
- Если проверку SSL/TLS для дополнительных программ вы всё же включаете — добавьте адреса обновлений и эти три адреса в **исключения из проверки SSL/TLS** (и, конечно, не блокируйте их). Они есть в списке 4.
- Microsoft пишет, что диагностические данные идут с привязкой сертификата (certificate pinning): соединение, в которое вмешались, служба просто не установит. То есть «подсмотреть и отфильтровать» телеметрию проверкой SSL всё равно нельзя — только оборвать.
- В справке ESET есть ещё настройка «Не проверять трафик с доменами, которым доверяет ESET»: такие домены списку заблокированных адресов не подчиняются. Входят ли туда адреса Microsoft — в справке не сказано.

### Список 1. Телеметрия и отчёты о сбоях — блокировать

В пояснительных таблицах этого раздела адреса записаны коротко (`v10*`, `*.msn.com`, `widget*`). Это сокращения для чтения: **в ESET вводите точные строки из серых блоков**.

Все адреса взяты из документации Microsoft («Настройка диагностических данных Windows» и «Адреса подключения Windows 11»).

```
v10.events.data.microsoft.com
v10c.events.data.microsoft.com
v10.vortex-win.data.microsoft.com
self.events.data.microsoft.com
functional.events.data.microsoft.com
browser.events.data.msn.com
watson.telemetry.microsoft.com
watson.events.data.microsoft.com
umwatsonc.events.data.microsoft.com
*-umwatsonc.events.data.microsoft.com
kmwatsonc.events.data.microsoft.com
*-kmwatsonc.events.data.microsoft.com
oca.telemetry.microsoft.com
oca.microsoft.com
telecommand.telemetry.microsoft.com
www.telecommandsvc.microsoft.com
ceuswatcab01.blob.core.windows.net
ceuswatcab02.blob.core.windows.net
eaus2watcab01.blob.core.windows.net
eaus2watcab02.blob.core.windows.net
weus2watcab01.blob.core.windows.net
weus2watcab02.blob.core.windows.net
```

| Адреса | Что это | Что будет после блокировки |
| --- | --- | --- |
| `v10*`, `self.events…`, `functional.events…`, `browser.events…` | Служба телеметрии и диагностические данные приложений | Диагностические данные (в том числе обязательные) не уходят. Обновления, Магазин и активация, по моему выводу, от этого не зависят: в списках Microsoft у них другие адреса. Прямо так у Microsoft не написано. |
| `watson…`, `*umwatsonc…`, `*kmwatsonc…`, `oca…`, `telecommand…`, `*watcab*.blob…` | Отчёты об ошибках Windows и разбор сбоев | Отчёты о сбоях и дампы не уходят; Windows не ищет «решения» для сбоев. |

Короче можно одной маской `*.events.data.microsoft.com` — но она шире, чем список Microsoft (закроет и телеметрию Teams, Office и других приложений Microsoft). Это допустимо, просто знайте.

Адреса приложений Microsoft (если пользуетесь) — тоже из списков Microsoft:

```
*.pipe.aria.microsoft.com
teams.events.data.microsoft.com
ecs.nel.measure.office.net
edge.nelreports.net
```

`*.pipe.aria.microsoft.com` Microsoft описывает как адрес, с которого **Skype получает свои настройки** (не как адрес телеметрии); второй и третий относятся к Teams и Office, четвёртый — к Edge. Если этими программами не пользуетесь, вреда от блокировки нет. Если пользуетесь — что именно в них перестанет работать, у Microsoft не сказано; при странностях уберите адрес из списка первым.

### Список 2. Реклама, «интересное», лента новостей, виджеты — блокировать

```
arc.msn.com
ris.api.iris.microsoft.com
fd.api.iris.microsoft.com
prod-azurecdn-akamai-iris.azureedge.net
creativecdn.com
api.msn.com
assets.msn.com
c.msn.com
srtb.msn.com
www.msn.com
staticview.msn.com
windows.msn.com
widgetcdn.azureedge.net
widgetservice.azurefd.net
```

| Адреса | Что это | Что будет после блокировки |
| --- | --- | --- |
| `arc.msn.com`, `*.iris.microsoft.com`, `prod-azurecdn-akamai-iris…` | «Windows: интересное», предлагаемые приложения, советы, уведомления учётной записи | По словам Microsoft: картинки экрана блокировки не обновляются, предложения приложений и советы не загружаются. |
| `*.msn.com`, `creativecdn.com` | Лента новостей MSN, погода, реклама | Не работают лента в виджетах и на новой вкладке Edge, сайт msn.com и приложение «Погода». |
| `widget*` | Панель виджетов | Виджеты не загружаются (скрипт их и так выключает). |

**По желанию — с оговорками:**

| Адрес | Что это по Microsoft | Почему не в основном списке |
| --- | --- | --- |
| `activity.windows.com`, `assets.activity.windows.com` | Служба, которая переносит данные между вашими устройствами («несколько сценариев переноса данных между устройствами») | Это не только журнал действий: может перестать работать «Связь с телефоном» и другой обмен между устройствами. Журнал действий скрипт и так выключает политикой. Блокируйте, только если обменом между устройствами не пользуетесь. |
| `ntp.msn.com` | Страница новой вкладки Edge | Если заблокировать, каждая новая вкладка Edge может показывать страницу блокировки ESET. Ленту новостей на новой вкладке уже выключает политика из группы `Edge` (с оговоркой про личную учётную запись — см. раздел 5). |

### Список 3. Поиск Bing из меню «Пуск» — лучше правилом для программы

В списках Microsoft за поиском и «живыми плитками» числятся `www.bing.com`, `c.bing.com`, `r.bing.com`, `th.bing.com`, `business.bing.com`, `tse1.mm.bing.net`, `fp.msedge.net`, `*-ring.msedge.net`, `edgeassetservice.azureedge.net`. **Блокировать их списком адресов не советую:** перестанет открываться сам сайт Bing и всё, что на нём держится (включая Copilot в браузере). Вместо этого сделайте правило брандмауэра для `SearchHost.exe` (способ Б).

### Список 4. НЕ блокировать

Без этих адресов ломается то, что мы решили сохранить.

| Адреса | Для чего нужны |
| --- | --- |
| `*.windowsupdate.com`, `*.update.microsoft.com`, `*.delivery.mp.microsoft.com`, `*.dl.delivery.mp.microsoft.com`, `*.prod.do.dsp.mp.microsoft.com`, `tsfe.trafficshaping.dsp.mp.microsoft.com`, `*.api.cdp.microsoft.com`, `adl.windows.com`, `definitionupdates.microsoft.com` | Обновления Windows и приложений Магазина, базы антивируса Microsoft. Не блокировать **и не проверять SSL/TLS** |
| `ctldl.windowsupdate.com`, `ocsp.digicert.com`, `crl.microsoft.com`, `www.microsoft.com` (в том числе `/pkiops/`) | Проверка сертификатов. Без неё перестают открываться сайты и работать программы; Microsoft пишет, что без обновления списков сертификатов растёт риск атаки |
| `licensing.mp.microsoft.com` и другие `*licensing.mp.microsoft.com`, `activation-v2.sls.microsoft.com` | Активация Windows и лицензии приложений |
| `login.live.com`, `logincdn.msauth.net` | Вход с учётной записью Microsoft и проверка подлинности устройства. Microsoft: без этого адреса «устройство не проходит проверку подлинности», а пользователи «не могут войти с учётной записью Microsoft» |
| `*displaycatalog.mp.microsoft.com`, `storeedgefd.dsx.mp.microsoft.com`, `livetileedge.dsx.mp.microsoft.com`, `storecatalogrevocation.storequality.microsoft.com`, `img-prod-cms-rt-microsoft-com.akamaized.net`, `store-images.s-microsoft.com` | Microsoft Store: каталог, установка, отзыв вредных приложений |
| `cdn.winget.microsoft.com`, `storeedgefd.dsx.mp.microsoft.com` | Источники winget (`winget` и `msstore`) |
| `*.wns.windows.com` | Push-уведомления приложений |
| `www.msftconnecttest.com`, `ipv6.msftconnecttest.com` | Проверка «есть ли интернет». Без неё значок сети показывает предупреждение |
| `settings-win.data.microsoft.com`, `settings.data.microsoft.com` | Служба настроек: приложения получают через неё свою конфигурацию; нужна Центру обновления. Не блокировать **и не проверять SSL/TLS** (см. «Чего НЕ делать» выше) |
| `*.smartscreen.microsoft.com`, `*.smartscreen-prod.microsoft.com`, `checkappexec.microsoft.com` | SmartScreen (решено не трогать) |
| `wdcp.microsoft.com`, `wdcpalt.microsoft.com` | Облачная защита Defender (пока ESET не установлен) |
| `edge.microsoft.com`, `msedge.api.cdp.microsoft.com` | Обновления Edge и его компонента WebView2, на котором работают многие программы |
| `dmd.metaservices.microsoft.com`, `fs.microsoft.com` | Описания устройств и шрифты по запросу |
| `time.windows.com` (UDP 123) | Точное время. В списках адресов его нет, но по документации службы времени это сервер по умолчанию для ПК вне домена. Без точного времени ломаются сертификаты и вход |
| `*.blob.core.windows.net` **маской** | Это общее хранилище Azure: на нём живут тысячи чужих сервисов. Блокировать можно только шесть точных имён из списка 1 |

Все адреса этого списка есть на страницах Microsoft (списки адресов Windows 11 и инструкция по управлению подключениями), кроме `cdn.winget.microsoft.com` (страница об источниках winget) и `time.windows.com` (страница службы времени).

### Как проверить правила ESET

1. В журнале защиты сети ESET появились записи о срабатывании правил брандмауэра (для `SearchHost.exe` и, если делали, для службы DiagTrack). В правиле для этого нужно включить запись в журнал. Наберите что-нибудь в «Пуске»: результатов из интернета быть не должно.
2. В журнале отфильтрованных сайтов видны блокировки адресов из списков 1 и 2 — **скорее всего, только от браузеров**. Если записей от служб Windows там нет, это не поломка, а следствие оговорки из начала раздела. Точные названия журналов зависят от версии ESET.
3. Прошли проверки из раздела 1 («Как проверим, что всё работает»), в том числе проверка обновлений.
4. Если что-то сломалось — выключайте правила по одному: в ESET у каждого списка и правила есть выключатель.

---

## 9. Источники

Microsoft:

- Версии Windows 11: https://learn.microsoft.com/en-us/windows/release-health/windows11-release-information
- Что нового в 26H2: https://learn.microsoft.com/en-us/windows/whats-new/whats-new-windows-11-version-26h2
- Управление подключениями Windows к службам Microsoft (ключи реестра): https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services
- Настройка диагностических данных: https://learn.microsoft.com/en-us/windows/privacy/configure-windows-diagnostic-data-in-your-organization
- Адреса подключения, Windows 11 Enterprise: https://learn.microsoft.com/en-us/windows/privacy/manage-windows-11-endpoints
- Адреса подключения, Windows 11 Home и Pro: https://learn.microsoft.com/en-us/windows/privacy/windows-11-endpoints-non-enterprise-editions
- Базовые службы и подключённые возможности: https://learn.microsoft.com/en-us/windows/privacy/essential-services-and-connected-experiences
- Справочник политик (Policy CSP; в каждой политике есть таблица редакций): https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-configuration-service-provider
- Ограничение журналов и дампов (значения реестра): https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/windows-error-reporting-diagnostics-enablement-guidance
- Обязательные данные служб (идут помимо диагностических): https://learn.microsoft.com/en-us/windows/privacy/required-service-data
- Задержки обновления версии и проверка SSL: https://learn.microsoft.com/en-us/windows/deployment/update/safeguard-holds
- Адреса, нужные Центру обновления: https://learn.microsoft.com/en-us/windows/deployment/update/wufb-reports-configuration-manual
- Режимы оптимизации доставки (режим по умолчанию): https://learn.microsoft.com/en-us/windows/deployment/do/waas-delivery-optimization-reference
- Программа предварительной оценки и необязательные данные: https://learn.microsoft.com/windows-insider/data-settings
- «Защита администратора» Windows 11: https://learn.microsoft.com/en-us/windows/security/application-security/application-control/administrator-protection/
- Значок Copilot в Edge: https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/microsoft365copilotchaticonenabled
- Recall: https://learn.microsoft.com/en-us/windows/client-management/manage-recall
- Copilot: https://learn.microsoft.com/en-us/windows/client-management/manage-windows-copilot
- Политики Microsoft Edge: https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/
- Руководство по настройке виртуальных рабочих столов (задачи и службы): https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration
- Рекомендации и предложения в Windows 11: https://support.microsoft.com/en-us/windows/privacy/privacy-settings-for-recommendations-offers-in-windows-11
- Общие параметры конфиденциальности: https://support.microsoft.com/en-us/windows/privacy/general-privacy-settings-in-windows
- Поиск Windows и конфиденциальность: https://support.microsoft.com/en-us/windows/privacy/windows-search-and-privacy
- Каталог параметров Windows (в нём названы переключатели экрана блокировки и «Пуска»): https://learn.microsoft.com/en-us/windows/configuration/windows-backup/catalog
- Защита системы и точки восстановления: https://support.microsoft.com/en-us/windows/system-protection-e9126e6e-fa64-4f5f-874d-9db90e57645a
- Checkpoint-Computer: https://learn.microsoft.com/powershell/module/microsoft.powershell.management/checkpoint-computer?view=powershell-5.1
- Ограничение частоты точек восстановления: https://learn.microsoft.com/windows/win32/sr/createrestorepoint-systemrestore
- Восстановление на момент времени: https://learn.microsoft.com/en-us/windows/configuration/point-in-time-restore
- Защита от подделки: https://learn.microsoft.com/defender-endpoint/tamper-protection-overview
- Defender и сторонние антивирусы: https://learn.microsoft.com/en-us/defender-endpoint/microsoft-defender-antivirus-compatibility
- Файл hosts и Defender: https://support.microsoft.com/en-sg/help/2764944/hosts-file-is-detected-as-malware-in-windows-defender
- Служба времени Windows: https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings
- Источники winget: https://learn.microsoft.com/en-us/windows/package-manager/winget/source
- Отличия PowerShell 7 от Windows PowerShell 5.1: https://learn.microsoft.com/powershell/scripting/whats-new/differences-from-windows-powershell
- Кодировки в PowerShell: https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_character_encoding?view=powershell-5.1
- `#Requires`: https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_requires
- ShouldProcess и `-WhatIf`: https://learn.microsoft.com/powershell/scripting/learn/deep-dives/everything-about-shouldprocess

ESET (как вводить правила; не Microsoft):

- Правила брандмауэра: https://help.eset.com/esu/20/en-US/idh_dialog_epfw_rule_create_general.html
- Управление списком URL-адресов: https://help.eset.com/esu/20/en-US/idh_config_epfw_scan_http_address_list.html
- Проверка SSL/TLS и её режимы: https://help.eset.com/esu/20/en-US/idh_config_epfw_ssl.html
- Как заблокировать сайт (KB2844): https://support.eset.com/en/kb2844-block-a-website-using-eset-windows-home-products
