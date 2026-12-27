# Что ест ресурсы в Windows 11 — и что с этим делает набор

**Главное:** на ПК с 32 ГБ сама Windows не проблема. Больше всего памяти забирают WSL с Docker и программы-сайты: Teams, новый Outlook, Copilot, виджеты.
Собрано 23.12.2026 по документации Microsoft и замерам изданий. Свои замеры — [RESULTS.md](RESULTS.md).

## Сколько занимает система

| Условия замера | Занято |
| --- | --- |
| Виртуальная машина 8 ГБ: чистая 25H2 → 26H2 | 4,1 → 2,8–3,2 ГБ [1] |
| ПК 32 ГБ: 25H2 → 26H2, сообщение одного пользователя | 9,1 → 7,5 ГБ [2] |

Кэш в «занято» не считать: Windows отдаёт его программам сразу, как попросят [3]. Поэтому «очистители памяти» вредны — они выбрасывают полезный кэш.

## Кто сколько ест

| Потребитель | Сколько | Что делаем |
| --- | --- | --- |
| WSL и Docker (процесс `vmmem`) | по умолчанию до половины памяти, здесь 16 ГБ [4] | `wsl\.wslconfig`: предел 12 ГБ |
| Teams | 963 МБ в простое [5] | удаляется (`Apps`) |
| Новый Outlook | 490–636 МБ в простое [5] | удаляется (`Apps`) |
| Copilot | до 500 МБ в фоне [5] | удаляется (`Apps`) |
| Виджеты | около 200 МБ [1] | выключены политикой |
| Edge и OneDrive в фоне | надёжного замера нет | удаляются (`RemoveEdge`, `RemoveOneDrive`) |
| Антивирус | нагрузка по тесту: ESET 9,5, Defender 13,5; меньше — лучше [6] | ставим ESET |
| Поиск | до 400 тысяч файлов нормально, дальше тормозит [7] | исключить папки с проектами (OPTIMIZE.md, раздел 9) |
| Целостность памяти (HVCI) | около 5 % кадров в играх на 7800X3D, 1080p [8] | оставляем: это защита |
| «Связь с телефоном» | замера нет, сообщали о всплесках процессора | оставлена |

## Что сделать на новом ПК

1. Ставить сразу Windows 11 **26H2**.
2. Скопировать `wsl\.wslconfig` в папку пользователя, выполнить `wsl --shutdown`. Цена: очень тяжёлая сборка может упереться в 12 ГБ. Числа 12 ГБ и 12 потоков — наш расчёт, Microsoft их не советует.
3. В Docker Desktop не включать запуск при входе в Windows.
4. После ESET проверить Defender: `Get-MpComputerStatus | Select-Object AMRunningMode`. Если включён Smart App Control, Defender останется в пассивном режиме [9] — это не поломка.

## Чего не трогать

Службы Defender (`WinDefend`, `wscsvc`), WebView2, SysMain, файл подкачки, сжатие памяти, службу поиска, фоновую работу всех приложений разом. Выигрыш не подтверждён, а сбои описаны.

## Чего не нашли

Строгого сравнения с Windows 10; замера чистой Windows на 32 ГБ; надёжных цифр по Edge, OneDrive, прозрачности и анимациям, телеметрии. Замер HVCI сделан на 24H2, а цифры программ — почти все от одного издания.

## Источники

1. https://www.windowslatest.com/2026/10/21/microsoft-says-its-optimizing-windows-11-for-8gb-pcs-so-i-tested-26h2-on-an-8gb-laptop/
2. https://windowslatest.com/2026/10/05/windows-11-26h2-quietly-shipped-with-a-major-performance-boost-and-heres-why
3. https://learn.microsoft.com/windows-hardware/test/assessments/results-for-the-memory-footprint-assessment
4. https://learn.microsoft.com/en-us/windows/wsl/wsl-config
5. https://www.windowslatest.com/2026/10/02/windows-11s-winui-just-got-basic-features-and-less-ram-hogging-after-years-of-losing-apps-to-the-web/
6. https://av-comparatives.org/tests/performance-test-september-2026/
7. https://learn.microsoft.com/troubleshoot/windows-client/shell-experience/windows-search-performance-issues
8. https://www.purepc.pl/test-procesora-amd-ryzen-7-7800x3d-na-windows-10-22h2-vs-windows-11-23h2-vs-windows-11-24h2-analiza-wydajnosci-hvci?page=0,13
9. https://learn.microsoft.com/defender-endpoint/microsoft-defender-antivirus-compatibility
