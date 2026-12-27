# Win11Quiet

Тихая Windows 11 Pro: меньше отчётов в Microsoft, без рекламы, Edge, OneDrive и Copilot. Обновления, Магазин и вход в программы работают как обычно.

Только документированные настройки, у каждой — ссылка на Microsoft. Всё, кроме удаления приложений, возвращается одной командой. И честные замеры: что чистка даёт, а чего нет.

## Что это дало

Ryzen 7 7800X3D, 32 ГБ, Windows 11 Pro 26H2. По три замера до и после, каждый после перезагрузки.

| | До | После |
| --- | --- | --- |
| Занято памяти | 4,34 ГБ | 3,99 ГБ |
| Процессов | 146 | 134 |
| Загрузка Windows | 26,8 с | 25,5 с — в пределах погрешности |
| Настроек приватности на месте | — | 51 из 69; ещё 9 в Pro не действуют или не подтверждены Microsoft |

ПК быстрее **не стал**: польза — в приватности и тишине. Полный разбор, включая то, что не получилось, — [docs/RESULTS.md](docs/RESULTS.md).

## Как применить

Нужны Windows 11 Pro и Windows PowerShell 5.1 (встроен). Откройте его от имени администратора в папке `privacy`:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\Get-PrivacyReport.ps1        # как настроено сейчас; ничего не меняет
.\Set-Privacy.ps1 -WhatIf      # что изменится; ничего не меняет
.\Set-Privacy.ps1              # приватность
.\Optimize-Windows.ps1         # длинные пути, схема питания, Проводник
```

Удаление приложений — отдельно, по желанию. **Отката у него нет**, сначала поставьте другой браузер:

```powershell
.\Optimize-Windows.ps1 -Group Apps,RemoveEdge,RemoveOneDrive -WhatIf
```

Вернуть настройки: `.\Undo-Privacy.ps1`. Файл `privacy-state.json` рядом со скриптами не удаляйте — в нём прежние значения.

## Чего здесь нет

- Defender, брандмауэр, SmartScreen, UAC и обновления безопасности скрипты не трогают.
- Нет «твиков» без подтверждения: отключения файла подкачки, SysMain, защит процессора.
- Нет обещаний прироста FPS: замеров в играх мы не делали.

## Замерить у себя

```powershell
.\measure\Measure-Pc.ps1 -Label before
.\measure\Measure-Pc.ps1 -Label after
.\measure\Measure-Pc.ps1 -Compare before,after
```

Каждый замер — три раза: перезагрузка, пять минут тишины, запуск от администратора. Имён ПК и пользователя в файлах нет. Наши исходные цифры — в [measure/data](measure/data).

## Подробнее

- [PRIVACY.md](docs/PRIVACY.md) — каждая настройка: что даёт, чего стоит, источник; адреса для правил брандмауэра.
- [OPTIMIZE.md](docs/OPTIMIZE.md) — скорость, приложения, BIOS.
- [RESOURCES.md](docs/RESOURCES.md) — что ест память в Windows 11.

Проверено на одном ПК и одной сборке (26300.10251). Используйте на свой риск. Лицензия — [MIT](LICENSE).

## English

Quiet Windows 11 Pro: privacy and debloat scripts that use only documented settings, with a one-command rollback and honest before/after measurements (it frees about 0.35 GB of RAM and does **not** make the PC noticeably faster). Docs and script output are in Russian. Start with `privacy\Set-Privacy.ps1 -WhatIf`, which changes nothing.
