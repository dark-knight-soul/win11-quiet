#
# Перечень настроек для Set-Privacy.ps1, Undo-Privacy.ps1, Get-PrivacyReport.ps1 и Optimize-Windows.ps1.
# Это файл ДАННЫХ (не скрипт): его читают через Import-PowerShellDataFile, код из него не выполняется.
#
# Поля записи:
#   Id        — уникальное имя настройки (по нему ведётся файл состояния);
#   Area      — Privacy (приватность) или Optimize (скорость и удобство);
#   Group     — группа, которую включают параметром -Group;
#   Kind      — Registry (параметр реестра), Task (задача планировщика), Service (служба);
#   Hive/Key/Name/Type/Value — куст, ключ, имя, тип и значение, которое ставит скрипт;
#   Editions  — All (действует и в Pro) или EnterpriseOnly (Microsoft пишет: только Enterprise/Education);
#   Doc       — Confirmed (ключ и значение есть в документации Microsoft),
#               Partial (в документации есть, но с оговоркой — она в DocNote),
#               Unconfirmed (по документации не подтверждено; применяется только с -IncludeUnconfirmed);
#   Title     — что делает скрипт (коротко, выводится на экран);
#   What/Plus/Minus — пояснения для docs\PRIVACY.md и docs\OPTIMIZE.md;
#   Url       — страница Microsoft, по которой сверено;
#   Url2, Url2Note — вторая страница (необязательно) и что именно по ней сверено.
#
# У настройки с пометкой Confirmed поле DocNote может уточнять, по чему именно она сверена.
#
@{
    SchemaVersion = 1

    Groups = @(
        @{ Name = 'Telemetry';            Area = 'Privacy';  Default = $true;  Title = 'Диагностические данные и отзывы' }
        @{ Name = 'Advertising';          Area = 'Privacy';  Default = $true;  Title = 'Реклама и «рекомендации»' }
        @{ Name = 'Search';               Area = 'Privacy';  Default = $true;  Title = 'Поиск в меню «Пуск»' }
        @{ Name = 'AI';                   Area = 'Privacy';  Default = $true;  Title = 'Recall, Click to Do, ИИ в Paint и Блокноте' }
        @{ Name = 'Widgets';              Area = 'Privacy';  Default = $true;  Title = 'Виджеты и лента новостей' }
        @{ Name = 'Sync';                 Area = 'Privacy';  Default = $true;  Title = 'Журнал действий и облачная синхронизация' }
        @{ Name = 'Edge';                 Area = 'Privacy';  Default = $true;  Title = 'Microsoft Edge' }
        @{ Name = 'DeliveryOptimization'; Area = 'Privacy';  Default = $true;  Title = 'Раздача обновлений другим компьютерам' }
        @{ Name = 'Tasks';                Area = 'Privacy';  Default = $true;  Title = 'Задачи планировщика (программа улучшения качества)' }
        @{ Name = 'AppExperienceTasks';   Area = 'Privacy';  Default = $false; Title = 'Задача оценки совместимости (по желанию)' }
        @{ Name = 'DiagTrackService';     Area = 'Privacy';  Default = $false; Title = 'Служба телеметрии DiagTrack (по желанию)' }
        @{ Name = 'ErrorReporting';       Area = 'Privacy';  Default = $false; Title = 'Отчёты об ошибках Windows (по желанию)' }
        @{ Name = 'Speech';               Area = 'Privacy';  Default = $false; Title = 'Распознавание речи в облаке (по желанию)' }
        @{ Name = 'LongPaths';            Area = 'Optimize'; Default = $true;  Title = 'Длинные пути к файлам' }
        @{ Name = 'DeveloperMode';        Area = 'Optimize'; Default = $true;  Title = 'Режим разработчика' }
        @{ Name = 'EdgeBackground';       Area = 'Optimize'; Default = $true;  Title = 'Edge не работает в фоне' }
        @{ Name = 'Explorer';             Area = 'Optimize'; Default = $true;  Title = 'Проводник: расширения и скрытые файлы' }
        @{ Name = 'WUDrivers';            Area = 'Optimize'; Default = $false; Title = 'Драйверы не через Центр обновления (по желанию)' }
        @{ Name = 'LogonBackground';      Area = 'Optimize'; Default = $false; Title = 'Экран входа без размытия (по желанию)' }
    )

    Settings = @(

        # ───────────── Telemetry: диагностические данные и отзывы ─────────────
        @{
            Id = 'Telemetry.AllowTelemetry'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Диагностические данные: только обязательные'
            What  = 'Уровень данных о работе Windows, которые уходят в Microsoft: обязательные или ещё и необязательные (посещённые сайты в Edge, использование программ, расширенные отчёты о сбоях)'
            Plus  = 'Необязательные данные больше не отправляются; переключатель в Параметрах блокируется'
            Minus = 'В Параметрах появится надпись «Некоторыми параметрами управляет организация». Программа предварительной оценки Windows (Insider) работать не будет. Значение 0 («выключено») в Pro не действует — Windows считает его как 1'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-system#allowtelemetry'
        }
        @{
            Id = 'Telemetry.LimitDiagnosticLogCollection'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'LimitDiagnosticLogCollection'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не отправлять дополнительные журналы диагностики'
            What  = 'Иногда Microsoft запрашивает с компьютера дополнительные журналы, чтобы разобрать проблему'
            Plus  = 'Журналы не собираются и не уходят'
            Minus = 'Поддержке Microsoft будет труднее разбирать редкие сбои на вашем ПК'
            Url   = 'https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/windows-error-reporting-diagnostics-enablement-guidance'
        }
        @{
            Id = 'Telemetry.LimitDumpCollection'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'LimitDumpCollection'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Ограничить отправку дампов памяти'
            What  = 'Дамп — снимок памяти программы в момент сбоя; в полном дампе могут оказаться куски ваших документов'
            Plus  = 'Уходят только короткие дампы (мини-дамп ядра и краткий дамп программы)'
            Minus = 'Меньше сведений для исправления ошибок на стороне Microsoft'
            Url   = 'https://learn.microsoft.com/en-us/troubleshoot/windows-client/system-management-components/windows-error-reporting-diagnostics-enablement-guidance'
        }
        @{
            Id = 'Telemetry.DoNotShowFeedbackNotifications'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'DoNotShowFeedbackNotifications'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не показывать просьбы оставить отзыв'
            What  = 'Всплывающие вопросы «Оцените Windows» от Центра отзывов'
            Plus  = 'Просьбы об отзывах не появляются'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Telemetry.FeedbackPeriod'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Microsoft\Siuf\Rules'; Name = 'PeriodInNanoSeconds'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано'
            Title = 'Частота отзывов: «Никогда» (период)'
            What  = 'Как часто Windows может спрашивать отзыв (настройка пользователя)'
            Plus  = 'То же, что «Никогда» в Параметрах'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Telemetry.FeedbackCount'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Microsoft\Siuf\Rules'; Name = 'NumberOfSIUFInPeriod'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано'
            Title = 'Частота отзывов: «Никогда» (число запросов)'
            What  = 'Вторая половина той же настройки частоты отзывов'
            Plus  = 'То же, что «Никогда» в Параметрах'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Telemetry.LinguisticData'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\TextInput'; Name = 'AllowLinguisticDataCollection'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не отправлять образцы набранного и написанного текста'
            What  = '«Улучшение рукописного ввода и набора»: в Microsoft уходят образцы того, что вы печатаете и пишете пером'
            Plus  = 'Образцы текста не отправляются'
            Minus = 'Нет заметных'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-textinput#allowlinguisticdatacollection'
        }
        @{
            Id = 'Telemetry.ImplicitText'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitTextCollection'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано'
            Title = 'Не накапливать набранный текст для личного словаря'
            What  = 'Windows запоминает слова, которые вы печатаете, чтобы подсказывать их при наборе'
            Plus  = 'Набранный текст не накапливается'
            Minus = 'Подсказки слов на экранной клавиатуре перестают подстраиваться под вас'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Telemetry.ImplicitInk'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitInkCollection'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано'
            Title = 'Не накапливать рукописный ввод для личного словаря'
            What  = 'То же для письма пером'
            Plus  = 'Рукописный ввод не накапливается'
            Minus = 'Распознавание почерка перестаёт подстраиваться под вас'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }

        # ───────────── Advertising: реклама и «рекомендации» ─────────────
        @{
            Id = 'Telemetry.DisablePrivacyExperience'; Area = 'Privacy'; Group = 'Telemetry'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\OOBE'; Name = 'DisablePrivacyExperience'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не показывать экран «Выберите параметры конфиденциальности» при входе'
            What  = 'При первом входе новой учётной записи и после некоторых обновлений Windows показывает экран с переключателями приватности'
            Plus  = 'Экран не появляется и не предлагает заново включить отправку данных'
            Minus = 'Новая учётная запись этого экрана не увидит: её переключатели останутся такими, как задала Windows, — их выставляют руками или этим же скриптом'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy#disableprivacyexperience'
        }
        @{
            Id = 'Ads.AdvertisingId'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; Name = 'DisabledByGroupPolicy'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Выключить рекламный идентификатор'
            What  = 'Рекламный идентификатор — номер, по которому приложения узнают вас и подбирают рекламу'
            Plus  = 'Приложения не получают этот номер'
            Minus = 'Рекламы меньше не станет (так пишет сама Microsoft) — она просто перестанет быть «подобранной под вас»'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy#disableadvertisingid'
        }
        @{
            Id = 'Ads.TrackAppLaunches'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackProgs'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Ключ и значение названы в инструкции Microsoft, но она написана для Windows 11 Enterprise; действует ли то же в Pro, там не сказано'
            Title = 'Не отслеживать запуски приложений'
            What  = 'Windows записывает, какие программы вы запускаете, чтобы «улучшать Пуск и поиск»'
            Plus  = 'Запуски не записываются'
            Minus = 'В меню «Пуск» пропадёт список «Часто используемые». Возможно, перестанет запоминаться и история окна «Выполнить» (Win+R) — в документации этого нет, проверьте на своём ПК'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Ads.TailoredExperiences'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableTailoredExperiencesWithDiagnosticData'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не подбирать советы и рекламу по диагностическим данным'
            What  = '«Персонализированные предложения»: Windows подбирает советы, рекламу и рекомендации по вашим диагностическим данным'
            Plus  = 'Диагностические данные не используются для подбора рекламы'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowtailoredexperienceswithdiagnosticdata'
        }
        @{
            Id = 'Ads.ThirdPartySuggestions'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableThirdPartySuggestions'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не предлагать приложения и сервисы сторонних фирм'
            What  = 'Windows показывает предложения не только от Microsoft, но и от сторонних издателей'
            Plus  = 'Сторонние предложения не показываются'
            Minus = 'Предложения самой Microsoft остаются (их полностью убирают только политики Enterprise)'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowthirdpartysuggestionsinwindowsspotlight'
        }
        @{
            Id = 'Ads.StartPersonalizedSites'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\Explorer'; Name = 'HideRecommendedPersonalizedSites'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Убрать «рекомендованные сайты» из меню «Пуск»'
            What  = 'В разделе «Рекомендуем» меню «Пуск» Windows показывает сайты, подобранные по истории браузера'
            Plus  = 'Сайты в «Пуске» не показываются'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-start#hiderecommendedpersonalizedsites'
        }
        @{
            Id = 'Ads.ConsumerFeatures'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsConsumerFeatures'; Type = 'DWord'; Value = 1
            Editions = 'EnterpriseOnly'; Doc = 'Confirmed'; DocNote = 'Только Enterprise и Education; в Pro не действует'
            Title = 'Выключить «потребительские возможности» (установка рекламных приложений)'
            What  = 'Windows сама ставит и предлагает приложения и игры из Магазина'
            Plus  = 'В Enterprise и Education рекламные приложения не ставятся'
            Minus = 'В Pro НЕ действует: Microsoft оставила эту политику только для Enterprise и Education'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowwindowsconsumerfeatures'
        }
        @{
            Id = 'Ads.SoftLanding'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableSoftLanding'; Type = 'DWord'; Value = 1
            Editions = 'EnterpriseOnly'; Doc = 'Confirmed'; DocNote = 'Только Enterprise и Education; в Pro не действует'
            Title = 'Выключить советы Windows'
            What  = 'Всплывающие советы и подсказки по Windows'
            Plus  = 'В Enterprise и Education советы не показываются'
            Minus = 'В Pro НЕ действует; в Pro советы выключаются только руками в Параметрах'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowwindowstips'
        }
        @{
            Id = 'Ads.SpotlightFeatures'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableWindowsSpotlightFeatures'; Type = 'DWord'; Value = 1
            Editions = 'EnterpriseOnly'; Doc = 'Confirmed'; DocNote = 'Только Enterprise и Education; в Pro не действует'
            Title = 'Выключить «Windows: интересное» целиком'
            What  = '«Интересное» (Spotlight) — картинки, советы и предложения на экране блокировки и в системе'
            Plus  = 'В Enterprise и Education выключает всё разом'
            Minus = 'В Pro НЕ действует; в Pro фон экрана блокировки меняется руками в Параметрах'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#allowwindowsspotlight'
        }
        @{
            Id = 'Ads.CloudOptimizedContent'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableCloudOptimizedContent'; Type = 'DWord'; Value = 1
            Editions = 'EnterpriseOnly'; Doc = 'Confirmed'; DocNote = 'Только Enterprise и Education; в Pro не действует'
            Title = 'Выключить содержимое, подбираемое из облака (значки на панели задач)'
            What  = 'Microsoft может менять закреплённые значки и подсказки через облако'
            Plus  = 'В Enterprise и Education панель задач не меняется извне'
            Minus = 'В Pro НЕ действует'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#disablecloudoptimizedcontent'
        }
        @{
            Id = 'Ads.ConsumerAccountState'; Area = 'Privacy'; Group = 'Advertising'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\CloudContent'; Name = 'DisableConsumerAccountStateContent'; Type = 'DWord'; Value = 1
            Editions = 'EnterpriseOnly'; Doc = 'Confirmed'; DocNote = 'Только Enterprise и Education; в Pro не действует'
            Title = 'Выключить напоминания о подписках и учётной записи Microsoft'
            What  = 'Сообщения вида «закончилось место в OneDrive», «продлите Microsoft 365»'
            Plus  = 'В Enterprise и Education такие сообщения не показываются'
            Minus = 'В Pro НЕ действует'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-experience#disableconsumeraccountstatecontent'
        }

        # ───────────── Search: поиск в меню «Пуск» ─────────────
        @{
            Id = 'Search.Location'; Area = 'Privacy'; Group = 'Search'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowSearchToUseLocation'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Поиску не давать местоположение'
            What  = 'Поиск Windows может использовать ваше местоположение'
            Plus  = 'Местоположение в поиск не передаётся'
            Minus = 'Нет заметных'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#allowsearchtouselocation'
        }
        @{
            Id = 'Search.Highlights'; Area = 'Privacy'; Group = 'Search'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'EnableDynamicContentInWSB'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Выключить «главное в поиске» (картинки и новости в окне поиска)'
            What  = 'В окне поиска Windows показывает картинки, «события дня» и ссылки из интернета'
            Plus  = 'Окно поиска становится чистым и не тянет содержимое из сети'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#allowsearchhighlights'
        }
        @{
            Id = 'Search.CloudSearch'; Area = 'Privacy'; Group = 'Search'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowCloudSearch'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = 'политика и ключ — на странице Microsoft; имя параметра AllowCloudSearch и значения 0, 1, 2 сверены по шаблону политик Windows (Search.admx)'
            Title = 'Не искать в облаке (OneDrive, Outlook)'
            What  = 'Поиск Windows может показывать письма и файлы из облачной учётной записи'
            Plus  = 'Запросы не уходят в облачные сервисы'
            Minus = 'В поиске не будет писем и файлов из облака (с локальной учётной записью их и так нет)'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#allowcloudsearch'
        }
        @{
            Id = 'Search.DisableWebSearch'; Area = 'Privacy'; Group = 'Search'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'DisableWebSearch'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Unconfirmed'; DocNote = 'По документации не подтверждено для Windows 11: в шаблоне политик Windows (Search.admx) у этой политики указано «поддерживается: Windows XP и Windows Server 2003 с Windows Search 3.01». В инструкции Microsoft для Enterprise ключ назван, но в Windows 11 он, скорее всего, ничего не делает'
            Title = 'Политика «Не разрешать поиск в интернете»'
            What  = 'Меню «Пуск» отправляет набранный текст в Bing и показывает результаты из интернета'
            Plus  = 'Скорее всего, никакого: политика осталась от старого поиска Windows'
            Minus = 'Вреда нет, но и пользы, вероятно, тоже. Рабочий способ в Pro — правило брандмауэра для SearchHost.exe (см. раздел про ESET)'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Search.ConnectedSearchUseWeb'; Area = 'Privacy'; Group = 'Search'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'ConnectedSearchUseWeb'; Type = 'DWord'; Value = 0
            Editions = 'EnterpriseOnly'; Doc = 'Confirmed'; DocNote = 'Только Enterprise и Education; в Pro не действует'
            Title = 'Политика «Не искать в интернете и не показывать результаты из интернета»'
            What  = 'Главная политика, которая убирает результаты из интернета в поиске Windows'
            Plus  = 'В Enterprise и Education результаты из интернета пропадают'
            Minus = 'В Pro НЕ действует — так указано в таблице редакций на странице политики'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-search#donotusewebresults'
        }
        @{
            Id = 'Search.SearchBoxSuggestions'; Area = 'Privacy'; Group = 'Search'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Unconfirmed'; DocNote = 'По документации не подтверждено: Microsoft описывает эту политику только как «не показывать недавние запросы в поле поиска Проводника». То, что она убирает результаты Bing из «Пуска», — сведения из сторонних источников'
            Title = 'Выключить подсказки в поле поиска (не подтверждено для «Пуска»)'
            What  = 'Политика Проводника «Отключить показ недавних поисковых запросов»; по сторонним сведениям заодно убирает результаты Bing из «Пуска»'
            Plus  = 'Возможно, уберёт результаты из интернета в «Пуске» в Pro'
            Minus = 'Проводник перестанет подсказывать прошлые запросы. Действие на «Пуск» Microsoft не обещает — может перестать работать после обновления'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-windowsexplorer#disablesearchboxsuggestions'
        }

        # ───────────── AI: Recall и Click to Do ─────────────
        @{
            Id = 'AI.RecallEnablement'; Area = 'Privacy'; Group = 'AI'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'AllowRecallEnablement'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Запретить включение Recall'
            What  = 'Recall («Вспомнить») делает снимки экрана каждые несколько секунд и строит по ним поиск. Работает только на компьютерах Copilot+ с нейропроцессором — на Ryzen 7 7800X3D его нет'
            Plus  = 'Recall нельзя включить, его части удаляются. На этом ПК — страховка на будущее'
            Minus = 'Нужна перезагрузка. Recall будет недоступен, даже если когда-нибудь захочется его попробовать (вернуть — через Undo)'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#allowrecallenablement'
        }
        @{
            Id = 'AI.RecallSnapshots'; Area = 'Privacy'; Group = 'AI'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Запретить сохранение снимков экрана для Recall'
            What  = 'Вторая политика Recall: запрещает сохранять снимки экрана'
            Plus  = 'Снимки не сохраняются, уже сделанные удаляются'
            Minus = 'Нет (на этом ПК Recall и так недоступен)'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableaidataanalysis'
        }
        @{
            Id = 'AI.ClickToDo'; Area = 'Privacy'; Group = 'AI'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableClickToDo'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Политика описана и отмечена как работающая в Pro, но в графе «версия Windows» у неё стоит Windows Insider Preview'
            Title = 'Выключить Click to Do'
            What  = 'Click to Do разбирает содержимое экрана и предлагает действия с текстом и картинками (тоже функция Copilot+)'
            Plus  = 'Содержимое экрана не разбирается'
            Minus = 'Функция пропадёт; на ПК без нейропроцессора её и так нет'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableclicktodo'
        }
        @{
            Id = 'AI.PaintCocreator'; Area = 'Privacy'; Group = 'AI'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Name = 'DisableCocreator'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Paint: выключить Cocreator'
            What  = 'Рисует картинку по наброску и описанию'
            Plus  = 'Кнопка исчезает, текст и картинки не уходят в облако Microsoft'
            Minus = 'Нет этой функции в Paint; сам Paint работает'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disablecocreator'
        }
        @{
            Id = 'AI.PaintImageCreator'; Area = 'Privacy'; Group = 'AI'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Name = 'DisableImageCreator'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Paint: выключить создание картинок'
            What  = 'Создаёт картинку по описанию через облако Microsoft'
            Plus  = 'Кнопка исчезает, текст и картинки не уходят в облако Microsoft'
            Minus = 'Нет этой функции в Paint; сам Paint работает'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disableimagecreator'
        }
        @{
            Id = 'AI.PaintGenerativeFill'; Area = 'Privacy'; Group = 'AI'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint'; Name = 'DisableGenerativeFill'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Paint: выключить дорисовку'
            What  = 'Дорисовывает выделенное место по описанию'
            Plus  = 'Кнопка исчезает, текст и картинки не уходят в облако Microsoft'
            Minus = 'Нет этой функции в Paint; сам Paint работает'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-windowsai#disablegenerativefill'
        }
        @{
            Id = 'AI.Notepad'; Area = 'Privacy'; Group = 'AI'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\WindowsNotepad'; Name = 'DisableAIFeatures'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Блокнот: выключить ИИ'
            What  = 'Переписывает и сокращает текст через облако Microsoft'
            Plus  = 'Кнопка исчезает, текст и картинки не уходят в облако Microsoft'
            Minus = 'Нет переписывания и сокращения текста; сам Блокнот работает'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/manage-notepad'
        }

        # ───────────── Widgets: виджеты и лента новостей ─────────────
        @{
            Id = 'Widgets.AllowNewsAndInterests'; Area = 'Privacy'; Group = 'Widgets'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Dsh'; Name = 'AllowNewsAndInterests'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Выключить виджеты'
            What  = 'Панель виджетов (Win+W) с погодой и лентой новостей MSN, в ленте — реклама'
            Plus  = 'Нет ленты MSN, нет фоновых запросов к ней, значок погоды уходит с панели задач'
            Minus = 'Виджеты пропадают целиком, включая погоду на панели задач'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-newsandinterests#allownewsandinterests'
        }

        # ───────────── Sync: журнал действий и облачная синхронизация ─────────────
        @{
            Id = 'Sync.ActivityFeed'; Area = 'Privacy'; Group = 'Sync'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Выключить журнал действий'
            What  = 'Журнал действий — запись о том, какие приложения и файлы вы открывали'
            Plus  = 'Журнал не ведётся'
            Minus = 'Нет заметных (временной шкалы в Windows 11 уже нет)'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Sync.PublishUserActivities'; Area = 'Privacy'; Group = 'Sync'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не сохранять журнал действий на этом компьютере'
            What  = 'Вторая политика журнала действий: запись на самом ПК'
            Plus  = 'Действия не записываются'
            Minus = 'Нет заметных'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Sync.UploadUserActivities'; Area = 'Privacy'; Group = 'Sync'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'UploadUserActivities'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не отправлять журнал действий в Microsoft'
            What  = 'Третья политика журнала действий: отправка в облако'
            Plus  = 'Журнал не уходит в Microsoft'
            Minus = 'Нет заметных'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Sync.CrossDeviceClipboard'; Area = 'Privacy'; Group = 'Sync'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'AllowCrossDeviceClipboard'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не синхронизировать буфер обмена между устройствами'
            What  = 'Скопированное может уходить в облако, чтобы вставить на другом устройстве'
            Plus  = 'Содержимое буфера (в том числе пароли) не покидает компьютер'
            Minus = 'Нельзя скопировать на ПК и вставить на телефоне. Локальный журнал буфера (Win+V) продолжает работать'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy#allowcrossdeviceclipboard'
        }
        @{
            Id = 'Sync.DisableSettingSync'; Area = 'Privacy'; Group = 'Sync'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Name = 'DisableSettingSync'; Type = 'DWord'; Value = 2
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Выключить синхронизацию параметров Windows с облаком'
            What  = 'Windows копирует в учётную запись Microsoft настройки, пароли Wi-Fi, список приложений'
            Plus  = 'Настройки не уходят в облако, даже если позже войти в Windows с учётной записью Microsoft'
            Minus = 'Настройки не переедут на другой ПК сами; «Резервное копирование Windows» в облако не сработает'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }
        @{
            Id = 'Sync.DisableSettingSyncUserOverride'; Area = 'Privacy'; Group = 'Sync'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\SettingSync'; Name = 'DisableSettingSyncUserOverride'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не давать включить синхронизацию обратно из Параметров'
            What  = 'Вторая половина той же политики синхронизации'
            Plus  = 'Синхронизация не включится случайно'
            Minus = 'Чтобы включить, придётся вернуть настройку (Undo)'
            Url   = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'
        }

        # ───────────── Edge: браузер Microsoft Edge ─────────────
        @{
            Id = 'Edge.DiagnosticData'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'DiagnosticData'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Edge: только обязательные диагностические данные'
            What  = 'Данные о работе браузера, которые Edge отправляет в Microsoft (0 — выключено, 1 — обязательные, 2 — и необязательные)'
            Plus  = 'Не отправляются сведения о посещённых сайтах и использовании функций'
            Minus = 'В Edge появится «Управляется вашей организацией». Значение 0 Microsoft называет нерекомендуемым, поэтому ставим 1'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/diagnosticdata'
        }
        @{
            Id = 'Edge.PersonalizationReporting'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'PersonalizationReportingEnabled'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Edge: не использовать историю просмотра для рекламы'
            What  = 'Edge передаёт историю просмотра для подбора рекламы, новостей и поиска'
            Plus  = 'История не используется для рекламы'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/personalizationreportingenabled'
        }
        @{
            Id = 'Edge.UserFeedback'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'UserFeedbackAllowed'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Edge: выключить отзывы и опросы'
            What  = 'Кнопка «Отправить отзыв» и всплывающие опросы в Edge'
            Plus  = 'Опросы не появляются'
            Minus = 'Нельзя отправить отзыв из браузера'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/userfeedbackallowed'
        }
        @{
            Id = 'Edge.Shopping'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'EdgeShoppingAssistantEnabled'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано'
            Title = 'Edge: выключить «покупки» (купоны, сравнение цен)'
            What  = 'На страницах магазинов Edge отправляет сведения о товаре и показывает купоны и сравнение цен'
            Plus  = 'Страницы магазинов не разбираются'
            Minus = 'Нет купонов и истории цен'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/edgeshoppingassistantenabled'
        }
        @{
            Id = 'Edge.Recommendations'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'ShowRecommendationsEnabled'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано'
            Title = 'Edge: выключить рекомендации и рекламу функций'
            What  = 'Всплывающие «попробуйте эту функцию Edge»'
            Plus  = 'Подсказки-реклама не появляются'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/showrecommendationsenabled'
        }
        @{
            Id = 'Edge.Spotlight'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'SpotlightExperiencesAndRecommendationsEnabled'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Edge: выключить подборки и рекомендации Microsoft'
            What  = 'Настраиваемые фоны, подсказки и рекомендации служб Microsoft в Edge'
            Plus  = 'Рекомендации не показываются'
            Minus = 'Нет'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/spotlightexperiencesandrecommendationsenabled'
        }
        @{
            Id = 'Edge.Rewards'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'ShowMicrosoftRewards'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано'
            Title = 'Edge: убрать Microsoft Rewards'
            What  = 'Программа баллов Microsoft Rewards и её уведомления'
            Plus  = 'Нет значка и уведомлений Rewards'
            Minus = 'Нельзя копить баллы из Edge'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/showmicrosoftrewards'
        }
        @{
            Id = 'Edge.NewTabContent'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'NewTabPageContentEnabled'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано'
            Title = 'Edge: убрать ленту новостей с новой вкладки'
            What  = 'Лента MSN с новостями и рекламой на странице новой вкладки'
            Plus  = 'Новая вкладка без ленты и без запросов к MSN'
            Minus = 'Нет новостей на новой вкладке'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/newtabpagecontentenabled'
        }
        @{
            Id = 'Edge.DoNotTrack'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'ConfigureDoNotTrack'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Partial'; DocNote = 'По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано'
            Title = 'Edge: отправлять сайтам просьбу «не отслеживать»'
            What  = 'Заголовок Do Not Track — просьба к сайтам не следить за вами'
            Plus  = 'Сайты, которые уважают просьбу, следят меньше'
            Minus = 'Большинство сайтов эту просьбу не выполняет'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/configuredonottrack'
        }
        @{
            Id = 'Edge.HideFirstRun'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'HideFirstRunExperience'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Edge: не показывать мастер первого запуска'
            What  = 'Экран первого запуска и заставка, где Edge предлагает войти и перенести данные'
            Plus  = 'Нет экрана первого запуска и заставки'
            Minus = 'Про синхронизацию Edge всё равно спросит при запуске (так написано у Microsoft); перенос закладок из другого браузера придётся запускать из настроек Edge'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/hidefirstrunexperience'
        }
        @{
            Id = 'Edge.Sidebar'; Area = 'Privacy'; Group = 'Edge'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'HubsSidebarEnabled'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'По странице Microsoft политика не действует в профиле Edge, в который вошли с личной учётной записью Microsoft. В профиле без входа должна действовать, но отдельно это там не сказано'
            Title = 'Edge: выключить боковую панель'
            What  = 'Боковая панель Edge — полоса справа с мини-приложениями'
            Plus  = 'Нет боковой панели и её фоновых запросов'
            Minus = 'Мини-приложения боковой панели недоступны. Значок Copilot на панели инструментов эта политика НЕ убирает: начиная с Edge 141 им управляет только политика Microsoft365CopilotChatIconEnabled, а она по описанию Microsoft действует лишь в рабочих профилях (Entra ID) — на домашнем ПК её ставить бесполезно, поэтому в наборе её нет'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/hubssidebarenabled'
        }

        # ───────────── DeliveryOptimization: раздача обновлений ─────────────
        @{
            Id = 'DO.DownloadMode'; Area = 'Privacy'; Group = 'DeliveryOptimization'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'; Name = 'DODownloadMode'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Обновления качать только с серверов Microsoft (без обмена с другими ПК)'
            What  = 'Оптимизация доставки: части обновлений и приложений Магазина могут скачиваться с других компьютеров и раздаваться им. По документации Microsoft, по умолчанию обмен идёт только между компьютерами одной домашней сети'
            Plus  = 'ПК ничего не раздаёт и ничего не берёт у других компьютеров; обновления идут как обычно, напрямую с серверов Microsoft'
            Minus = 'Компьютеры в домашней сети перестают делиться обновлениями друг с другом — каждый качает своё сам'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-deliveryoptimization#dodownloadmode'
            Url2  = 'https://learn.microsoft.com/en-us/windows/privacy/manage-connections-from-windows-operating-system-components-to-microsoft-services'; Url2Note = 'имя параметра DODownloadMode, раздел 28'
        }

        # ───────────── Tasks: задачи планировщика ─────────────
        @{
            Id = 'Tasks.Consolidator'; Area = 'Privacy'; Group = 'Tasks'; Kind = 'Task'
            TaskPath = '\Microsoft\Windows\Customer Experience Improvement Program\'; TaskName = 'Consolidator'
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Microsoft советует отключать эту задачу только в руководстве по настройке виртуальных рабочих столов (VDI), не для домашних ПК'
            Title = 'Отключить задачу Consolidator'
            What  = 'Задача программы улучшения качества. По описанию Microsoft, собирает и отправляет данные об использовании, только если пользователь согласился участвовать в программе'
            Plus  = 'Задача не запускается вовсе — даже если участие в программе когда-нибудь окажется включённым'
            Minus = 'Нет заметных'
            Url   = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
        }
        @{
            Id = 'Tasks.UsbCeip'; Area = 'Privacy'; Group = 'Tasks'; Kind = 'Task'
            TaskPath = '\Microsoft\Windows\Customer Experience Improvement Program\'; TaskName = 'UsbCeip'
            Editions = 'All'; Doc = 'Unconfirmed'; DocNote = 'По документации не подтверждено: в руководстве Microsoft этой задачи нет, назначение известно только из описания самой задачи в Windows'
            Title = 'Отключить задачу UsbCeip'
            What  = 'Задача программы улучшения качества для USB: собирает сведения о USB-устройствах'
            Plus  = 'Задача не запускается'
            Minus = 'Нет заметных'
            Url   = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
        }
        @{
            Id = 'Tasks.AutochkProxy'; Area = 'Privacy'; Group = 'Tasks'; Kind = 'Task'
            TaskPath = '\Microsoft\Windows\Autochk\'; TaskName = 'Proxy'
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Microsoft советует отключать эту задачу только в руководстве по настройке виртуальных рабочих столов (VDI)'
            Title = 'Отключить задачу Autochk\Proxy'
            What  = 'Собирает и отправляет данные о проверках диска (если включена программа улучшения качества)'
            Plus  = 'Задача не запускается'
            Minus = 'Нет заметных; сама проверка диска работает как прежде'
            Url   = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
        }
        @{
            Id = 'Tasks.DiskDiagnosticDataCollector'; Area = 'Privacy'; Group = 'Tasks'; Kind = 'Task'
            TaskPath = '\Microsoft\Windows\DiskDiagnostic\'; TaskName = 'Microsoft-Windows-DiskDiagnosticDataCollector'
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Microsoft советует отключать эту задачу только в руководстве по настройке виртуальных рабочих столов (VDI)'
            Title = 'Отключить задачу DiskDiagnosticDataCollector'
            What  = 'Отправляет в Microsoft общие сведения о дисках и системе'
            Plus  = 'Задача не запускается'
            Minus = 'Нет заметных; предупреждения о сбоях диска (SMART) от неё не зависят'
            Url   = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
        }

        # ───────────── Необязательные группы ─────────────
        @{
            Id = 'AppExp.Appraiser'; Area = 'Privacy'; Group = 'AppExperienceTasks'; Kind = 'Task'
            TaskPath = '\Microsoft\Windows\Application Experience\'; TaskName = 'Microsoft Compatibility Appraiser'
            Editions = 'All'; Doc = 'Partial'; DocNote = 'В руководстве Microsoft по VDI задача названа «Compatibility»; это старое имя, в Windows 11 26H2 задача называется иначе (см. следующую строку)'
            Title = 'Отключить задачу оценки совместимости (старое имя)'
            What  = 'Собирает сведения о программах и устройствах, чтобы оценить готовность к новой версии Windows'
            Plus  = 'Меньше сведений о составе программ уходит в Microsoft; нет фоновой нагрузки на диск'
            Minus = 'Windows Update хуже знает, готов ли ПК к новой версии Windows: крупное обновление может задержаться'
            Url   = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
        }
        @{
            Id = 'AppExp.AppraiserExp'; Area = 'Privacy'; Group = 'AppExperienceTasks'; Kind = 'Task'
            TaskPath = '\Microsoft\Windows\Application Experience\'; TaskName = 'Microsoft Compatibility Appraiser Exp'
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Точное имя задачи взято с Windows 11 26H2 (сборка 26300); в руководстве Microsoft по VDI она названа «Compatibility»'
            Title = 'Отключить задачу оценки совместимости (имя в Windows 11 26H2)'
            What  = 'Та же задача под именем, которое она носит в Windows 11 26H2'
            Plus  = 'Меньше сведений о составе программ уходит в Microsoft; нет фоновой нагрузки на диск'
            Minus = 'Windows Update хуже знает, готов ли ПК к новой версии Windows: крупное обновление может задержаться'
            Url   = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
        }
        @{
            Id = 'Service.DiagTrack'; Area = 'Privacy'; Group = 'DiagTrackService'; Kind = 'Service'
            ServiceName = 'DiagTrack'
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Microsoft упоминает отключение этой службы только в руководстве по VDI, со словами «можно отключить в сети без интернета». Для домашних ПК такого совета нет'
            Title = 'Остановить и отключить службу DiagTrack'
            What  = 'Служба «Функциональные возможности для подключённых пользователей и телеметрия» — именно она собирает и отправляет диагностические данные'
            Plus  = 'Диагностические данные Windows, в том числе обязательные, эта служба больше не собирает и не отправляет'
            Minus = 'Это не «ноль данных»: отчёты об ошибках, Edge, служба настроек и «обязательные данные служб» (обновления, лицензии, Магазин) идут своими путями. Способ не поддерживается Microsoft: крупное обновление может включить службу обратно. Не работает программа предварительной оценки Windows (Insider) — ей нужны необязательные данные; Центр отзывов может не приложить диагностику к отзыву; могут хуже работать средства устранения неполадок и оценка совместимости обновлений. Более мягкая замена — правила ESET'
            Url   = 'https://learn.microsoft.com/en-us/windows-server/remote/remote-desktop-services/remote-desktop-services-vdi-optimize-configuration'
            Url2  = 'https://learn.microsoft.com/en-us/windows/privacy/required-service-data'; Url2Note = 'какие данные идут помимо диагностических'
        }
        @{
            Id = 'WER.Disabled'; Area = 'Privacy'; Group = 'ErrorReporting'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting'; Name = 'Disabled'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Выключить отчёты об ошибках Windows'
            What  = 'После сбоя программы Windows отправляет отчёт (а иногда и дамп памяти) в Microsoft'
            Plus  = 'Отчёты о сбоях не уходят'
            Minus = 'Windows перестанет искать решения для сбоев; разработчикам программ не придут ваши отчёты'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-errorreporting#disablewindowserrorreporting'
        }
        @{
            Id = 'Speech.OnlineRecognition'; Area = 'Privacy'; Group = 'Speech'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\InputPersonalization'; Name = 'AllowInputPersonalization'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Выключить распознавание речи в облаке'
            What  = 'Голос отправляется в Microsoft для распознавания (голосовой ввод Win+H, диктовка)'
            Plus  = 'Голос не уходит в облако'
            Minus = 'Перестаёт работать голосовой ввод (Win+H) и диктовка в приложениях, которые используют облако Microsoft'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-privacy#allowinputpersonalization'
        }

        # ───────────── Optimize: скорость и удобство (Optimize-Windows.ps1) ─────────────
        @{
            Id = 'Optimize.LongPaths'; Area = 'Optimize'; Group = 'LongPaths'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SYSTEM\CurrentControlSet\Control\FileSystem'; Name = 'LongPathsEnabled'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Разрешить пути длиннее 260 знаков'
            What  = 'Старое ограничение Windows: полный путь к файлу не длиннее 260 знаков. В проектах с node_modules оно ломает сборку'
            Plus  = 'Git, Node, .NET и другие программы, которые это умеют, работают с длинными путями'
            Minus = 'Действует только на программы, которые сами заявили поддержку; Проводник и часть старых программ по-прежнему ограничены. Может понадобиться перезагрузка'
            Url   = 'https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation'
        }
        @{
            Id = 'Optimize.DeveloperMode'; Area = 'Optimize'; Group = 'DeveloperMode'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'; Name = 'AllowDevelopmentWithoutDevLicense'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Включить режим разработчика'
            What  = 'Режим разработчика разрешает создавать символические ссылки без прав администратора и ставить свои пакеты приложений'
            Plus  = 'Работают символические ссылки (нужны Flutter, pnpm и другим инструментам) без запуска от администратора'
            Minus = 'Чуть слабее защита: любая программа пользователя может создавать ссылки и ставить непроверенные пакеты приложений. Microsoft пишет, что для обычной работы режим не нужен'
            Url   = 'https://learn.microsoft.com/en-us/windows/advanced-settings/developer-mode'
            Url2  = 'https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-createsymboliclinkw'; Url2Note = 'символические ссылки без прав администратора: флаг SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE'
        }
        @{
            Id = 'Optimize.EdgeStartupBoost'; Area = 'Optimize'; Group = 'EdgeBackground'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'StartupBoostEnabled'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Edge: выключить «ускорение запуска»'
            What  = 'Edge держит свои процессы запущенными с входа в Windows, чтобы открываться быстрее'
            Plus  = 'Edge не висит в памяти, пока вы им не пользуетесь'
            Minus = 'Первый запуск Edge чуть медленнее'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/startupboostenabled'
        }
        @{
            Id = 'Optimize.EdgeBackgroundMode'; Area = 'Optimize'; Group = 'EdgeBackground'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Edge'; Name = 'BackgroundModeEnabled'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Edge: не работать в фоне после закрытия'
            What  = 'После закрытия окна Edge продолжает работать в фоне ради расширений и уведомлений'
            Plus  = 'Закрыли Edge — он действительно закрылся'
            Minus = 'Уведомления сайтов и фоновые расширения Edge не работают при закрытом браузере'
            Url   = 'https://learn.microsoft.com/en-us/deployedge/microsoft-edge-browser-policies/backgroundmodeenabled'
        }
        @{
            Id = 'Explorer.ShowFileExt'; Area = 'Optimize'; Group = 'Explorer'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideFileExt'; Type = 'DWord'; Value = 0
            Editions = 'All'; Doc = 'Partial'; DocNote = 'Переключатель «Показывать расширения файлов» описан у Microsoft (Параметры, раздел «Дополнительно»), а имя параметра реестра в документации не названо'
            Title = 'Проводник: показывать расширения файлов'
            What  = 'По умолчанию Проводник прячет расширения (.exe, .ps1, .txt), и файл «отчёт.pdf.exe» выглядит как документ'
            Plus  = 'Видно, что за файл перед вами; удобнее работать с кодом'
            Minus = 'При переименовании можно случайно стереть расширение (Windows предупредит)'
            Url   = 'https://learn.microsoft.com/en-us/windows/advanced-settings/'
        }
        @{
            Id = 'Explorer.ShowHidden'; Area = 'Optimize'; Group = 'Explorer'; Kind = 'Registry'
            Hive = 'HKCU'; Key = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Hidden'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Partial'; DocNote = 'У Microsoft описан переключатель «Показывать скрытые и системные файлы», имя параметра реестра не названо. Скрипт включает показ только скрытых файлов; защищённые системные остаются скрытыми'
            Title = 'Проводник: показывать скрытые файлы и папки'
            What  = 'Папки вроде .git, .vscode, AppData помечены скрытыми и в Проводнике не видны'
            Plus  = 'Видны служебные папки проектов и AppData'
            Minus = 'В папках появятся полупрозрачные служебные файлы (desktop.ini и подобные)'
            Url   = 'https://learn.microsoft.com/en-us/windows/advanced-settings/'
        }
        @{
            Id = 'Update.ExcludeDrivers'; Area = 'Optimize'; Group = 'WUDrivers'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'ExcludeWUDriversInQualityUpdate'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Confirmed'; DocNote = ''
            Title = 'Не получать драйверы вместе с обновлениями Windows'
            What  = 'Центр обновления вместе с обновлениями Windows ставит драйверы устройств и может заменить драйвер производителя своим, более старым'
            Plus  = 'Драйверы видеокарты и чипсета, поставленные с сайта производителя, Windows не подменяет'
            Minus = 'Это политика Центра обновления: обновления Windows и безопасности идут как раньше, но драйверы придётся обновлять самому с сайтов производителей. Новое устройство может остаться без драйвера, пока вы не поставите его руками'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-update#excludewudriversinqualityupdate'
        }
        @{
            Id = 'Logon.ClearBackground'; Area = 'Optimize'; Group = 'LogonBackground'; Kind = 'Registry'
            Hive = 'HKLM'; Key = 'SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'DisableAcrylicBackgroundOnLogon'; Type = 'DWord'; Value = 1
            Editions = 'All'; Doc = 'Partial'; DocNote = 'На странице Microsoft есть ключ и имя параметра (политика «Показывать чёткий фон входа»), но нет ни описания, ни значения; 1 — обычное значение включённой политики, оно же стоит в шаблоне Logon.admx'
            Title = 'Экран входа: фон без размытия'
            What  = 'На экране ввода пароля Windows размывает фоновую картинку'
            Plus  = 'Картинка на экране входа чёткая; на слабой графике экран рисуется чуть быстрее'
            Minus = 'Чисто внешнее изменение; на скорость работы ПК не влияет'
            Url   = 'https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-admx-logon#disableacrylicbackgroundonlogon'
        }
    )

    # Приложения, которые Optimize-Windows.ps1 удаляет по умолчанию в группе Apps (осторожный список).
    # Source: MicrosoftDocs — удаление именно этого пакета описано в документации Microsoft;
    #         Observed — имя пакета взято с Windows 11 26H2, сам способ удаления (Remove-AppxPackage) документирован.
    DefaultApps = @(
        @{ Name = 'Microsoft.BingNews';                     Title = 'Новости (MSN)';                 Source = 'MicrosoftDocs' }
        @{ Name = 'Microsoft.MicrosoftOfficeHub';           Title = 'Microsoft 365 Copilot (бывш. «Office»)'; Source = 'MicrosoftDocs' }
        @{ Name = 'Microsoft.Copilot';                      Title = 'Copilot';                       Source = 'MicrosoftDocs' }
        @{ Name = 'Microsoft.MicrosoftSolitaireCollection'; Title = 'Solitaire (с рекламой)';        Source = 'Observed' }
        @{ Name = 'Clipchamp.Clipchamp';                    Title = 'Clipchamp (видеоредактор)';     Source = 'Observed' }
        @{ Name = 'MSTeams';                                Title = 'Microsoft Teams';               Source = 'Observed' }
        @{ Name = 'Microsoft.WindowsFeedbackHub';           Title = 'Центр отзывов';                 Source = 'Observed' }
        @{ Name = 'Microsoft.Windows.DevHome';              Title = 'Dev Home (поддержка прекращена)'; Source = 'Observed' }
        # Добавлено 23.12.2026.
        @{ Name = 'Microsoft.BingSearch';                  Title = 'Поиск Bing';                    Source = 'Observed' }
        @{ Name = 'Microsoft.BingWeather';                 Title = 'Погода';                        Source = 'Observed' }
        @{ Name = 'Microsoft.OutlookForWindows';           Title = 'Новый Outlook';                 Source = 'Observed' }
        @{ Name = 'Microsoft.Todos';                       Title = 'To Do';                         Source = 'Observed' }
        @{ Name = 'Microsoft.M365Companions';              Title = 'Помощники Microsoft 365';       Source = 'Observed' }
        @{ Name = 'Microsoft.PowerAutomateDesktop';        Title = 'Power Automate';                Source = 'Observed' }
        @{ Name = 'MicrosoftCorporationII.QuickAssist';    Title = 'Быстрая помощь (Quick Assist)'; Source = 'Observed' }
        @{ Name = 'Microsoft.ZuneMusic';                   Title = 'Проигрыватель (вместо него VLC)';Source = 'Observed' }
    )

    # Что удалять НЕЛЬЗЯ, даже если имя передали в -AppName. Маски сравниваются через -like.
    ProtectedApps = @(
        'Microsoft.WindowsStore'
        'Microsoft.StorePurchaseApp'
        'Microsoft.DesktopAppInstaller'
        'Microsoft.Winget.Source'
        'Microsoft.WindowsTerminal'
        'Microsoft.WindowsNotepad'
        'Microsoft.WindowsCalculator'
        'Microsoft.Windows.Photos'
        'Microsoft.SecHealthUI'
        'Microsoft.MicrosoftEdge*'
        'Microsoft.Win32WebViewHost'
        'MicrosoftWindows.*'
        'Microsoft.Windows.ShellExperienceHost'
        'Microsoft.Windows.StartMenuExperienceHost'
        'Microsoft.AAD.BrokerPlugin'
        'Microsoft.AccountsControl'
        'Microsoft.VCLibs*'
        'Microsoft.UI.Xaml*'
        'Microsoft.NET.*'
        'Microsoft.WindowsAppRuntime*'
        'Microsoft.Services.Store.Engagement*'
        'Microsoft.WidgetsPlatformRuntime'
        'Microsoft.ApplicationCompatibilityEnhancements'
        'Microsoft.LanguageExperiencePack*'
        'Microsoft.*Extension*'
        'MicrosoftCorporationII.WindowsSubsystemForLinux'
        'windows.immersivecontrolpanel'
        'Microsoft.StartExperiencesApp'
        'Microsoft.Ink.*'
        'Microsoft.XboxIdentityProvider'
        'Microsoft.Xbox.TCUI'
        'Microsoft.OneDriveSync'
        'WindowsWorkload.*'
        'aimgr'
        'Microsoft.ScreenSketch'
        'Microsoft.Paint'
        'Microsoft.XboxGamingOverlay'
        'Microsoft.GamingApp'
        'Microsoft.GamingServices'
        'Microsoft.YourPhone'
        'Microsoft.GetHelp'
        'Microsoft.WindowsCamera'
    )
}
