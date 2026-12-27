#Requires -Version 5.1
#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Скорость и удобство для рабочего ПК разработчика: длинные пути, режим разработчика,
    Edge без фоновой работы, Проводник, схема питания, отчёт об автозапуске; по желанию —
    копия драйверов, гибернация, драйверы из Центра обновления, удаление лишних приложений.

.DESCRIPTION
    Меняет только документированные настройки. Прежнее состояние пишет в тот же файл
    privacy-state.json, что и Set-Privacy.ps1; откат — Undo-Privacy.ps1.

    Группы по умолчанию:
      LongPaths       — разрешить пути длиннее 260 знаков;
      DeveloperMode   — включить режим разработчика (символические ссылки без прав администратора);
      EdgeBackground  — Edge не держит процессы в памяти и не работает в фоне после закрытия;
      Explorer        — Проводник показывает расширения файлов и скрытые файлы;
      PowerPlan       — включить схему питания «Максимальная производительность» (другая —
                        -PowerScheme Balanced); заодно показать, стоит ли драйвер чипсета AMD;
      Startup         — показать, что стоит в автозапуске. ТОЛЬКО отчёт: ничего не отключается и не удаляется.

    Группы по желанию (выполняются, только если назвать их в -Group):
      DriverBackup    — сохранить копию сторонних драйверов в папку. Систему не меняет;
      Hibernation     — выключить гибернацию (пропадают гибридный сон и быстрый запуск);
      WUDrivers       — не получать драйверы вместе с обновлениями Windows;
      LogonBackground — фон экрана входа без размытия;
      Apps            — удалить предустановленные приложения по осторожному списку.
                        ВНИМАНИЕ: удаление приложений Undo-Privacy.ps1 не возвращает;
      RemoveEdge      — удалить браузер Edge его же программой удаления. WebView2 остаётся.
                        Способ не документирован Microsoft; вернуть Edge — с сайта Microsoft;
      RemoveOneDrive  — удалить OneDrive (файлы в его папке остаются).

    Личные настройки (группа Explorer) и приложения «у пользователя» относятся к тому, кто вошёл
    в Windows, даже если скрипт запущен от имени другой учётной записи администратора.

    Dev Drive скрипт не создаёт — что это и нужно ли, описано в docs\OPTIMIZE.md.

    С ключом -WhatIf только показывает, что было бы сделано.

.PARAMETER Group
    Какие группы выполнить. Без параметра — группы по умолчанию.

.PARAMETER AppName
    Свой список приложений для группы Apps (точные имена пакетов, без масок).
    Без параметра берётся осторожный список из Privacy.Settings.psd1.
    Магазин, Терминал, Блокнот, Калькулятор, Фотографии, winget и системные части
    не удаляются, даже если их назвать.

.PARAMETER DriverBackupPath
    Папка для копии драйверов (группа DriverBackup). По умолчанию — новая папка
    drivers-backup-<дата> рядом со скриптом. Папка должна быть пустой или ещё не существовать.

.PARAMETER PowerScheme
    Какую схему питания включает группа PowerPlan: Ultimate — «Максимальная производительность»
    или Balanced — «Сбалансированная».

.PARAMETER SkipRestorePoint
    Не пытаться создать точку восстановления.

.PARAMETER StatePath
    Путь к файлу состояния. По умолчанию privacy-state.json рядом со скриптом.

.EXAMPLE
    .\Optimize-Windows.ps1 -WhatIf

.EXAMPLE
    .\Optimize-Windows.ps1

.EXAMPLE
    .\Optimize-Windows.ps1 -Group DriverBackup -DriverBackupPath D:\Drivers

.EXAMPLE
    .\Optimize-Windows.ps1 -Group Apps -WhatIf
    Показать, какие приложения были бы удалены.

.EXAMPLE
    .\Optimize-Windows.ps1 -Group Apps -AppName Microsoft.BingWeather, Microsoft.Todos
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateSet('LongPaths', 'DeveloperMode', 'EdgeBackground', 'Explorer', 'PowerPlan', 'Startup',
        'DriverBackup', 'Hibernation', 'WUDrivers', 'LogonBackground', 'Apps', 'RemoveEdge', 'RemoveOneDrive')]
    [string[]]$Group,

    [string[]]$AppName,

    [string]$DriverBackupPath,

    [ValidateSet('Ultimate', 'Balanced')]
    [string]$PowerScheme = 'Ultimate',

    [switch]$SkipRestorePoint,

    [string]$StatePath
)

$ErrorActionPreference = 'Stop'
# Строгий режим из профиля пользователя сюда не пускаем: код на него не рассчитан.
Set-StrictMode -Off

. (Join-Path $PSScriptRoot 'Privacy.Common.ps1')

if (-not (Test-PcsProcessBitness)) {
    throw 'Скрипт запущен из 32-разрядного PowerShell на 64-разрядной Windows. Откройте обычный «Windows PowerShell» (не x86) от имени администратора и запустите снова.'
}
if ($PSVersionTable.PSEdition -eq 'Core') {
    Write-Warning 'Скрипт запущен в PowerShell 7. Он рассчитан на Windows PowerShell 5.1: в версии 7 нет команды создания точки восстановления.'
}

if ([string]::IsNullOrEmpty($StatePath)) {
    $StatePath = Join-Path $PSScriptRoot 'privacy-state.json'
} else {
    $StatePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($StatePath)
}

$catalog = Import-PcsCatalog -Path (Join-Path $PSScriptRoot 'Privacy.Settings.psd1')

$context = New-PcsContext -Cmdlet $PSCmdlet -StatePath $StatePath -ScriptName 'Optimize-Windows' -SkipRestorePoint $SkipRestorePoint.IsPresent
$context.Windows = Get-PcsWindowsInfo
$context.User = Get-PcsUserInfo
if ($SkipRestorePoint) { $context.RestorePointNote = 'не создавалась (указан ключ -SkipRestorePoint).' }
$context.State = Read-PcsState -Path $StatePath

# По умолчанию: группы перечня, помеченные «по умолчанию», плюс проверка схемы питания и отчёт об автозапуске.
$selected = @($catalog.Groups | Where-Object { $_.Area -eq 'Optimize' -and $_.Default } | ForEach-Object { $_.Name }) + @('PowerPlan', 'Startup')
if ($null -ne $Group -and $Group.Count -gt 0) { $selected = @($Group) }

# Идентификатор схемы «Сбалансированная» — один и тот же на всех Windows.
$balancedGuid = '381b4222-f694-41f0-9685-ff5bb260df2e'
# Скрытый образец «Максимальной производительности» и постоянный идентификатор нашей копии.
$ultimateTemplateGuid = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
$ultimateGuid = '5b1d7c40-6e2f-4a93-9c58-1f7a0e3d2b64'
$guidPattern = '([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})'

# ───────── Вспомогательные функции ─────────

function Get-OptAmdChipsetSoftware {
    # Ищет «AMD Chipset Software» среди установленных программ (только чтение).
    $found = @()
    $roots = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
    )
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($key in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
            $properties = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
            if ($null -ne $properties -and [string]$properties.DisplayName -like 'AMD Chipset Software*') {
                $found += ('{0} {1}' -f [string]$properties.DisplayName, [string]$properties.DisplayVersion)
            }
        }
    }
    return $found
}

function Invoke-OptPowerPlan {
    # Схема питания: включить выбранную (-PowerScheme), запомнив прежнюю.
    # «Максимальную производительность» Windows скрывает: её сначала копируют из встроенного образца.
    # Копии даём постоянный идентификатор, чтобы повторный запуск её узнал и не плодил новые.
    $wantedGuid = $balancedGuid
    $wantedName = 'Сбалансированная'
    if ($PowerScheme -eq 'Ultimate') {
        $wantedGuid = $ultimateGuid
        $wantedName = 'Максимальная производительность'
    }
    $title = 'Схема питания «{0}»' -f $wantedName
    $target = 'powercfg'
    $common = @{ Context = $context; Id = 'Optimize.PowerScheme'; Group = 'PowerPlan'; Title = $title; Target = $target }

    $raw = (& powercfg.exe /getactivescheme) -join ' '
    if ($LASTEXITCODE -ne 0 -or $raw -notmatch $guidPattern) {
        Add-PcsResult @common -Result 'Failed' -Detail 'не удалось узнать активную схему питания'
        return
    }
    $activeGuid = $Matches[1].ToLower()

    if ($activeGuid -eq $wantedGuid) {
        Add-PcsResult @common -Result 'AlreadySet' -Detail $raw.Trim()
    } elseif (-not $context.Cmdlet.ShouldProcess('Схема питания', ('Включить «{0}» (сейчас: {1})' -f $wantedName, $raw.Trim()))) {
        Add-PcsResult @common -Result 'WouldChange' -Detail ('сейчас: {0}' -f $raw.Trim())
    } else {
        $ready = ((& powercfg.exe /list) -join ' ') -match $wantedGuid
        if (-not $ready -and $PowerScheme -eq 'Ultimate') {
            & powercfg.exe /duplicatescheme $ultimateTemplateGuid $ultimateGuid | Out-Null
            $ready = ((& powercfg.exe /list) -join ' ') -match $wantedGuid
        }
        if (-not $ready) {
            Add-PcsResult @common -Result 'Skipped' -Detail ('этой схемы на ПК нет, и создать её Windows не дала; активна: {0}' -f $raw.Trim())
        } else {
            Invoke-PcsRestorePoint -Context $context
            $item = $null
            if ($null -eq (Find-PcsStateItem -State $context.State -Id 'Optimize.PowerScheme')) {
                $item = [pscustomobject][ordered]@{
                    Id       = 'Optimize.PowerScheme'
                    Kind     = 'PowerScheme'
                    PrevGuid = $activeGuid
                    PrevText = $raw.Trim()
                    NewGuid  = $wantedGuid
                    Script   = $context.ScriptName
                    SavedAt  = (Get-Date).ToString('s')
                }
                Add-PcsStateRecord -Context $context -Item $item
            }
            & powercfg.exe /setactive $wantedGuid | Out-Null
            if ($LASTEXITCODE -ne 0) {
                $exitCode = $LASTEXITCODE
                if ($null -ne $item) { Remove-PcsStateRecord -Context $context -Item $item }
                Add-PcsResult @common -Result 'Failed' -Detail ('powercfg вернул код {0}' -f $exitCode)
            } else {
                Add-PcsResult @common -Result 'Changed' -Detail ('было: {0}' -f $raw.Trim())
            }
        }
    }

    # Сведения о процессоре и драйвере чипсета — только показываем.
    try {
        $cpuName = [string](@(Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop)[0].Name)
        if ($cpuName -match 'AMD') {
            $chipset = @(Get-OptAmdChipsetSoftware)
            if ($chipset.Count -gt 0) {
                Add-PcsResult -Context $context -Group 'PowerPlan' -Title 'Драйвер чипсета AMD' -Result 'Info' -Detail ('установлен: {0}; процессор: {1}' -f ($chipset -join ', '), $cpuName.Trim())
            } else {
                Add-PcsResult -Context $context -Group 'PowerPlan' -Title 'Драйвер чипсета AMD' -Result 'Manual' -Detail ('не найден. Поставьте свежий «AMD Chipset Drivers» с amd.com — в нём настройки питания процессора для Windows. Процессор: {0}' -f $cpuName.Trim())
            }
        }
    } catch {
        Add-PcsResult -Context $context -Group 'PowerPlan' -Title 'Драйвер чипсета AMD' -Result 'Info' -Detail ('не удалось проверить: {0}' -f $_.Exception.Message)
    }
}

function Show-OptStartupReport {
    # Автозапуск: только показываем. Ничего не отключаем и не удаляем.
    $entries = @()
    try {
        $entries = @(Get-CimInstance -ClassName Win32_StartupCommand -ErrorAction Stop | Sort-Object -Property Location, Name)
    } catch {
        Add-PcsResult -Context $context -Group 'Startup' -Title 'Автозапуск' -Result 'Info' -Detail ('не удалось прочитать список: {0}' -f $_.Exception.Message)
        return
    }
    if ($entries.Count -eq 0) {
        Add-PcsResult -Context $context -Group 'Startup' -Title 'Автозапуск' -Result 'Info' -Detail 'в автозапуске ничего нет'
        return
    }
    foreach ($entry in $entries) {
        Write-Host ('  {0}' -f [string]$entry.Name)
        Write-Host ('      команда: {0}' -f [string]$entry.Command) -ForegroundColor DarkGray
        Write-Host ('      откуда:  {0}; для кого: {1}' -f [string]$entry.Location, [string]$entry.User) -ForegroundColor DarkGray
    }
    Add-PcsResult -Context $context -Group 'Startup' -Title 'Автозапуск' -Result 'Info' -Detail ('записей: {0}. Скрипт ничего не отключает. Лишнее выключайте сами: Параметры > Приложения > Автозагрузка (или Диспетчер задач > Автозагрузка приложений)' -f $entries.Count)
}

function Get-OptFolderSize {
    # Размер папки в байтах (только чтение). Недоступные файлы пропускаются.
    param([string]$Path)

    $total = [int64]0
    foreach ($file in @(Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue)) {
        $total += [int64]$file.Length
    }
    return $total
}

function Get-OptDriverBackupEstimate {
    # Сколько места понадобится копии драйверов (только чтение).
    # Точнее всего — сложить папки сторонних драйверов в хранилище драйверов Windows.
    # Если их список получить не удалось — берём размер всего хранилища: это заведомо больше, чем нужно.
    $store = Join-Path $env:windir 'System32\DriverStore\FileRepository'
    try {
        $folders = @(Get-WindowsDriver -Online -ErrorAction Stop | ForEach-Object { Split-Path -Parent ([string]$_.OriginalFileName) } | Where-Object { $_ -ne '' } | Sort-Object -Unique)
        $bytes = [int64]0
        foreach ($folder in $folders) {
            if (Test-Path -LiteralPath $folder) { $bytes += Get-OptFolderSize -Path $folder }
        }
        return [pscustomobject]@{ Bytes = $bytes; Exact = $true }
    } catch {
        return [pscustomobject]@{ Bytes = (Get-OptFolderSize -Path $store); Exact = $false }
    }
}

function Invoke-OptDriverBackup {
    # Копия сторонних драйверов в папку. Систему не меняет: только читает и пишет файлы в указанную папку.
    $title = 'Копия драйверов'
    $destination = $DriverBackupPath
    if ([string]::IsNullOrEmpty($destination)) {
        $destination = Join-Path $PSScriptRoot ('drivers-backup-{0}' -f (Get-Date).ToString('yyyyMMdd-HHmm'))
    } else {
        $destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($destination)
    }

    if (Test-Path -LiteralPath $destination) {
        if (@(Get-ChildItem -LiteralPath $destination -Force -ErrorAction SilentlyContinue).Count -gt 0) {
            Add-PcsResult -Context $context -Group 'DriverBackup' -Title $title -Target $destination -Result 'Skipped' -Detail 'папка не пуста — укажите пустую или новую папку ключом -DriverBackupPath'
            return
        }
    }

    # До начала проверяем, хватит ли места: недописанная копия хуже, чем никакой.
    $estimate = Get-OptDriverBackupEstimate
    $needMb = [int][math]::Ceiling(($estimate.Bytes * 1.1 + 100MB) / 1MB)
    $spaceNote = ('нужно около {0} МБ' -f $needMb)
    if (-not $estimate.Exact) { $spaceNote = $spaceNote + ' (оценка с запасом: по всему хранилищу драйверов)' }
    $freeMb = -1
    try {
        $drive = New-Object System.IO.DriveInfo([System.IO.Path]::GetPathRoot($destination))
        $freeMb = [int64][math]::Floor($drive.AvailableFreeSpace / 1MB)
    } catch {
        $freeMb = -1
    }
    if ($freeMb -ge 0 -and $freeMb -lt $needMb) {
        Add-PcsResult -Context $context -Group 'DriverBackup' -Title $title -Target $destination -Result 'Skipped' -Detail ('на диске назначения мало места: свободно {0} МБ, {1}. Освободите место или укажите другую папку ключом -DriverBackupPath' -f $freeMb, $spaceNote)
        return
    }
    if ($freeMb -lt 0) { $spaceNote = $spaceNote + '; свободное место на диске назначения узнать не удалось (сетевая папка?) — проверьте сами' }

    if (-not $context.Cmdlet.ShouldProcess($destination, ('Сохранить копию сторонних драйверов (Export-WindowsDriver), {0}' -f $spaceNote))) {
        Add-PcsResult -Context $context -Group 'DriverBackup' -Title $title -Target $destination -Result 'WouldChange' -Detail ('в эту папку была бы сохранена копия драйверов; {0}' -f $spaceNote)
        return
    }
    if (-not (Test-Path -LiteralPath $destination)) {
        New-Item -ItemType Directory -Path $destination -Force -Confirm:$false | Out-Null
    }
    $exported = @()
    try {
        $exported = @(Export-WindowsDriver -Online -Destination $destination -ErrorAction Stop)
    } catch {
        Add-PcsResult -Context $context -Group 'DriverBackup' -Title $title -Target $destination -Result 'Failed' -Detail ('копия не завершена: {0} В папке могла остаться недописанная часть — пользоваться ею нельзя; удалите папку и повторите' -f $_.Exception.Message)
        return
    }
    $folders = @(Get-ChildItem -LiteralPath $destination -Directory -ErrorAction SilentlyContinue).Count
    if ($folders -eq 0) {
        Add-PcsResult -Context $context -Group 'DriverBackup' -Title $title -Target $destination -Result 'Failed' -Detail 'команда прошла, но папка осталась пустой'
        return
    }
    Add-PcsResult -Context $context -Group 'DriverBackup' -Title $title -Target $destination -Result 'Info' -Detail ('сохранено драйверов: {0} (папок: {1}). Это копия на случай переустановки: поставить из неё драйвер — «Диспетчер устройств → Обновить драйвер → Найти на этом компьютере»' -f $exported.Count, $folders)
}

function Invoke-OptHibernationOff {
    # Гибернация: запомнить, была ли включена, и выключить (powercfg /hibernate off).
    $title = 'Выключить гибернацию'
    $target = 'powercfg /hibernate off'
    $hiberFile = $env:SystemDrive + '\hiberfil.sys'

    # Признак включённой гибернации — файл гибернации на системном диске.
    $enabled = [System.IO.File]::Exists($hiberFile)
    if (-not $enabled) {
        Add-PcsResult -Context $context -Id 'Optimize.Hibernation' -Group 'Hibernation' -Title $title -Target $target -Result 'AlreadySet' -Detail 'файла гибернации нет — гибернация уже выключена'
        return
    }
    $sizeMb = 0
    try { $sizeMb = [int][math]::Round((New-Object System.IO.FileInfo($hiberFile)).Length / 1MB) } catch { $sizeMb = 0 }

    if (-not $context.Cmdlet.ShouldProcess('Гибернация', ('Выключить гибернацию и удалить файл гибернации ({0} МБ). Пропадут гибридный сон и быстрый запуск' -f $sizeMb))) {
        Add-PcsResult -Context $context -Id 'Optimize.Hibernation' -Group 'Hibernation' -Title $title -Target $target -Result 'WouldChange' -Detail ('гибернация была бы выключена, файл {0} МБ удалён' -f $sizeMb)
        return
    }

    Invoke-PcsRestorePoint -Context $context
    $item = $null
    if ($null -eq (Find-PcsStateItem -State $context.State -Id 'Optimize.Hibernation')) {
        $available = ''
        try { $available = ((& powercfg.exe /a) -join ' ').Trim() } catch { $available = '' }
        $item = [pscustomobject][ordered]@{
            Id             = 'Optimize.Hibernation'
            Kind           = 'Hibernation'
            PrevEnabled    = $true
            PrevFileSizeMb = $sizeMb
            PrevStates     = $available
            Script         = $context.ScriptName
            SavedAt        = (Get-Date).ToString('s')
        }
        Add-PcsStateRecord -Context $context -Item $item
    }
    & powercfg.exe /hibernate off | Out-Null
    if ($LASTEXITCODE -ne 0) {
        $exitCode = $LASTEXITCODE
        if ($null -ne $item) { Remove-PcsStateRecord -Context $context -Item $item }
        Add-PcsResult -Context $context -Id 'Optimize.Hibernation' -Group 'Hibernation' -Title $title -Target $target -Result 'Failed' -Detail ('powercfg вернул код {0}' -f $exitCode)
        return
    }
    if ([System.IO.File]::Exists($hiberFile)) {
        Add-PcsResult -Context $context -Id 'Optimize.Hibernation' -Group 'Hibernation' -Title $title -Target $target -Result 'Failed' -Detail 'команда прошла, но файл гибернации остался (возможно, исчезнет после перезагрузки)'
        return
    }
    Add-PcsResult -Context $context -Id 'Optimize.Hibernation' -Group 'Hibernation' -Title $title -Target $target -Result 'Changed' -Detail ('гибернация выключена, освобождено около {0} МБ. Гибридный сон и быстрый запуск больше не работают' -f $sizeMb)
}

function Test-OptProtectedApp {
    # Истина, если приложение удалять нельзя (Магазин, Терминал, Блокнот, Калькулятор, Фотографии, системные части).
    param([string]$Name)

    foreach ($mask in $catalog.ProtectedApps) {
        if ($Name -like $mask) { return $true }
    }
    return $false
}

function Get-OptUserPackages {
    # Пакеты приложения у того, кто вошёл в Windows.
    param([string]$Name)

    if ($context.User.TargetDiffers) {
        return @(Get-AppxPackage -Name $Name -User $context.User.TargetSid -ErrorAction SilentlyContinue)
    }
    return @(Get-AppxPackage -Name $Name -ErrorAction SilentlyContinue)
}

function Add-OptRemovedApp {
    # Запись об удалённом приложении: вернуть его скрипт не сможет, но список останется.
    param([string]$Name, [string]$PackageName, [string]$Scope)

    $record = [pscustomobject][ordered]@{
        Name        = $Name
        PackageName = $PackageName
        Scope       = $Scope
        UserSid     = [string]$context.User.TargetSid
        Script      = $context.ScriptName
        RemovedAt   = (Get-Date).ToString('s')
    }
    [void]$context.State.RemovedApps.Add($record)
    try {
        Save-PcsState -State $context.State -Path $context.StatePath
    } catch {
        $context.State.RemovedApps.Remove($record)
        throw ('Не удалось сохранить файл состояния, поэтому приложение не удалялось. Причина: ' + $_.Exception.Message)
    }
    return $record
}

function Remove-OptRemovedApp {
    # Убирает запись об удалении, которое не состоялось.
    param($Record)

    $context.State.RemovedApps.Remove($Record)
    try {
        Save-PcsState -State $context.State -Path $context.StatePath
    } catch {
        Write-Warning ('Не удалось обновить файл состояния: ' + $_.Exception.Message + ' В списке удалённых осталась лишняя запись.')
    }
}

function Invoke-OptRemoveApps {
    # Удаление предустановленных приложений: у того, кто вошёл в Windows, и из набора для новых учётных записей.
    $names = @()
    if ($null -ne $AppName -and $AppName.Count -gt 0) {
        $names = @($AppName)
    } else {
        $names = @($catalog.DefaultApps | ForEach-Object { $_.Name })
    }

    Write-Host 'Удаление приложений нельзя отменить через Undo-Privacy.ps1: вернуть приложение можно только из Microsoft Store.' -ForegroundColor Yellow
    Write-Host ('Приложения «у пользователя» удаляются у учётной записи: {0}' -f $context.User.TargetName) -ForegroundColor Yellow

    $provisionedAll = @()
    try {
        $provisionedAll = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop)
    } catch {
        Write-Warning ('Не удалось прочитать набор приложений для новых учётных записей: {0}. Удаляю только у пользователя.' -f $_.Exception.Message)
        $provisionedAll = @()
    }

    foreach ($name in $names) {
        $title = 'Приложение ' + $name
        if ($name -match '[\*\?\[\]]') {
            Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Result 'Skipped' -Detail 'маски не принимаются — укажите точное имя пакета'
            continue
        }
        if (Test-OptProtectedApp -Name $name) {
            Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Result 'Skipped' -Detail 'в списке неприкосновенных (Магазин, Терминал, Блокнот, Калькулятор, Фотографии, winget, игры и телефон, системные части)'
            continue
        }

        $packages = @()
        try {
            $packages = @(Get-OptUserPackages -Name $name)
        } catch {
            Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Result 'Failed' -Detail ('не удалось прочитать пакеты пользователя: {0}' -f $_.Exception.Message)
            continue
        }
        $provisioned = @($provisionedAll | Where-Object { $_.DisplayName -eq $name })
        if ($packages.Count -eq 0 -and $provisioned.Count -eq 0) {
            Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Result 'NotFound' -Detail 'не установлено'
            continue
        }

        # Если Windows сама помечает пакет системным, неудаляемым или библиотекой — не трогаем его нигде.
        $systemPackage = $false
        foreach ($package in $packages) {
            if ($package.IsFramework -or $package.NonRemovable -or ([string]$package.SignatureKind -eq 'System')) { $systemPackage = $true }
        }
        if ($systemPackage) {
            Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Result 'Skipped' -Detail 'Windows помечает этот пакет как системный, неудаляемый или библиотеку — не трогаю'
            continue
        }

        foreach ($package in $packages) {
            $fullName = [string]$package.PackageFullName
            try {
                if (-not $context.Cmdlet.ShouldProcess($fullName, ('Удалить приложение у учётной записи {0} (без отката)' -f $context.User.TargetName))) {
                    Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Target $fullName -Result 'WouldChange' -Detail ('было бы удалено у учётной записи {0}' -f $context.User.TargetName)
                    continue
                }
                Invoke-PcsRestorePoint -Context $context
                $record = Add-OptRemovedApp -Name $name -PackageName $fullName -Scope 'User'
                try {
                    # -Confirm:$false: согласие уже получено выше, второй раз спрашивать незачем.
                    if ($context.User.TargetDiffers) {
                        Remove-AppxPackage -Package $fullName -User $context.User.TargetSid -Confirm:$false -ErrorAction Stop
                    } else {
                        Remove-AppxPackage -Package $fullName -Confirm:$false -ErrorAction Stop
                    }
                } catch {
                    Remove-OptRemovedApp -Record $record
                    throw
                }
                # Проверяем по факту: пакет действительно пропал у пользователя.
                $left = @(Get-OptUserPackages -Name $name | Where-Object { [string]$_.PackageFullName -eq $fullName })
                if ($left.Count -gt 0) {
                    Remove-OptRemovedApp -Record $record
                    Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Target $fullName -Result 'Failed' -Detail 'команда прошла, но приложение осталось на месте'
                    continue
                }
                Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Target $fullName -Result 'Changed' -Detail ('удалено у учётной записи {0}' -f $context.User.TargetName)
            } catch {
                Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Target $fullName -Result 'Failed' -Detail $_.Exception.Message
            }
        }

        foreach ($provisionedPackage in $provisioned) {
            $packageName = [string]$provisionedPackage.PackageName
            try {
                if (-not $context.Cmdlet.ShouldProcess($packageName, 'Убрать из набора приложений для новых учётных записей (без отката)')) {
                    Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Target $packageName -Result 'WouldChange' -Detail 'было бы убрано из набора для новых учётных записей'
                    continue
                }
                Invoke-PcsRestorePoint -Context $context
                $record = Add-OptRemovedApp -Name $name -PackageName $packageName -Scope 'Provisioned'
                try {
                    # У этой команды нет ключа -Confirm: второй вопрос она задать не может.
                    Remove-AppxProvisionedPackage -Online -PackageName $packageName -ErrorAction Stop | Out-Null
                } catch {
                    Remove-OptRemovedApp -Record $record
                    throw
                }
                Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Target $packageName -Result 'Changed' -Detail 'убрано из набора для новых учётных записей'
            } catch {
                Add-PcsResult -Context $context -Id $name -Group 'Apps' -Title $title -Target $packageName -Result 'Failed' -Detail $_.Exception.Message
            }
        }
    }
}

function Get-OptEdgeInfo {
    # Что известно об Edge и WebView2. Программа удаления Edge — 32-разрядная ветка реестра.
    $info = @{ Installed = $false; Setup = ''; Arguments = ''; WebView2 = '' }
    $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry32)
    try {
        $key = $root.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge')
        if ($null -ne $key) {
            $line = [string]$key.GetValue('UninstallString')
            $key.Close()
            if ($line -match '^"([^"]+)"\s*(.*)$') {
                $info.Setup = $Matches[1]
                $info.Arguments = $Matches[2].Trim()
            }
        }
        $key = $root.OpenSubKey('SOFTWARE\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}')
        if ($null -ne $key) {
            $info.WebView2 = [string]$key.GetValue('pv')
            $key.Close()
        }
    } finally {
        $root.Close()
    }
    $info.Installed = Test-Path -LiteralPath (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe')
    return $info
}

function Test-OptOtherBrowser {
    # Есть ли браузер кроме Edge: без него после удаления нечем будет открыть сайт.
    foreach ($path in 'HKLM:\SOFTWARE\Clients\StartMenuInternet', 'HKCU:\SOFTWARE\Clients\StartMenuInternet') {
        foreach ($key in @(Get-ChildItem -LiteralPath $path -ErrorAction SilentlyContinue)) {
            if ($key.PSChildName -notmatch '^(Microsoft Edge|IEXPLORE)') { return $true }
        }
    }
    return $false
}

function Start-OptUninstaller {
    # Запускает программу удаления и ждёт её, но не дольше трёх минут.
    # Ключ -Wait не годится: он ждёт и всех «внуков», например открывшийся браузер.
    # Ключа -Confirm у Start-Process в PowerShell 5.1 нет: из-за него удаление падало (поймано 25.12.2026).
    param([string]$Path, [string]$Arguments)

    $process = Start-Process -FilePath $Path -ArgumentList $Arguments -PassThru
    if (-not $process.WaitForExit(180000)) { Write-Warning ('Программа удаления не закончила за 3 минуты: ' + $Path) }
}

function Invoke-OptRemoveEdge {
    # Удаляет Edge его же собственной программой удаления. Вне Европы она отказывается работать;
    # приём, который снимает отказ, взят из открытого кода Win11Debloat и WinUtil (лицензия MIT):
    # на время удаления создаётся пустой файл старого Edge и разрешающая запись в реестре.
    # И то, и другое сразу убирается. WebView2 и служба обновлений Edge (она обновляет и WebView2) остаются.
    $id = 'Optimize.RemoveEdge'
    $title = 'Удалить Microsoft Edge'
    $edge = Get-OptEdgeInfo
    if (-not $edge.Installed) {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveEdge' -Title $title -Result 'AlreadySet' -Detail 'Edge не установлен'
        return
    }
    if (-not (Test-OptOtherBrowser)) {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveEdge' -Title $title -Result 'Skipped' -Detail 'другого браузера нет. Сначала поставьте Chrome и сделайте его браузером по умолчанию'
        return
    }
    $folder = Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\'
    if (-not $edge.Setup.StartsWith($folder, [StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path -LiteralPath $edge.Setup -PathType Leaf)) {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveEdge' -Title $title -Result 'Failed' -Detail 'не нашёл программу удаления Edge в обычном месте (возможно, Edge поставлен через winget) — не трогаю'
        return
    }
    $signature = Get-AuthenticodeSignature -LiteralPath $edge.Setup
    if ([string]$signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveEdge' -Title $title -Target $edge.Setup -Result 'Failed' -Detail 'подпись программы удаления не принадлежит Microsoft — не запускаю'
        return
    }
    if (-not $context.Cmdlet.ShouldProcess('Microsoft Edge', 'Удалить браузер (WebView2 остаётся; вернуть — установщиком с сайта Microsoft)')) {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveEdge' -Title $title -Target $edge.Setup -Result 'WouldChange' -Detail ('Edge был бы удалён; WebView2 {0} остался бы' -f $edge.WebView2)
        return
    }

    Invoke-PcsRestorePoint -Context $context
    $record = Add-OptRemovedApp -Name 'Microsoft Edge' -PackageName $edge.Setup -Scope 'Program'
    $stubFolder = Join-Path $env:SystemRoot 'SystemApps\Microsoft.MicrosoftEdge_8wekyb3d8bbwe'
    $stubFile = Join-Path $stubFolder 'MicrosoftEdge.exe'
    # Убираем за собой только то, что создали сами.
    $madeFolder = $false
    $madeFile = $false
    $madeKey = $false
    $madeValue = $false
    $devPath = 'SOFTWARE\Microsoft\EdgeUpdateDev'
    $root = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry32)
    $dev = $null
    try {
        if (-not (Test-Path -LiteralPath $stubFolder)) { [void](New-Item -ItemType Directory -Path $stubFolder -Confirm:$false); $madeFolder = $true }
        if (-not (Test-Path -LiteralPath $stubFile)) { [void](New-Item -ItemType File -Path $stubFile -Confirm:$false); $madeFile = $true }
        $dev = $root.OpenSubKey($devPath, $true)
        if ($null -eq $dev) { $dev = $root.CreateSubKey($devPath); $madeKey = $true }
        if ($null -eq $dev.GetValue('AllowUninstall')) { $dev.SetValue('AllowUninstall', ''); $madeValue = $true }

        Start-OptUninstaller -Path $edge.Setup -Arguments ($edge.Arguments + ' --force-uninstall')
        # Судим не по коду выхода, а по факту: файл браузера должен исчезнуть.
        for ($i = 0; $i -lt 30 -and (Get-OptEdgeInfo).Installed; $i++) { Start-Sleep -Seconds 2 }
    } finally {
        try {
            if ($madeFile) { Remove-Item -LiteralPath $stubFile -Force -Confirm:$false }
            if ($madeFolder) { Remove-Item -LiteralPath $stubFolder -Force -Confirm:$false }
            if ($madeValue) { $dev.DeleteValue('AllowUninstall', $false) }
            if ($null -ne $dev) { $dev.Close() }
            if ($madeKey) { $root.DeleteSubKey($devPath, $false) }
        } catch {
            Write-Warning ('Не удалось убрать временные следы удаления Edge ({0} и HKLM\{1}): {2}' -f $stubFolder, $devPath, $_.Exception.Message)
        }
        $root.Close()
    }

    $after = Get-OptEdgeInfo
    if ($after.Installed) {
        Remove-OptRemovedApp -Record $record
        Add-PcsResult -Context $context -Id $id -Group 'RemoveEdge' -Title $title -Result 'Failed' -Detail 'программа удаления отработала, но Edge остался: Microsoft могла закрыть этот способ. Браузер цел; остаются настройки групп Edge и EdgeBackground'
        return
    }
    $note = 'WebView2 на месте: ' + $after.WebView2
    if ($edge.WebView2 -and -not $after.WebView2) { $note = 'ВНИМАНИЕ: пропал WebView2 — поставьте его: winget install --id Microsoft.EdgeWebView2Runtime' }
    Add-PcsResult -Context $context -Id $id -Group 'RemoveEdge' -Title $title -Result 'Changed' -Detail ('Edge удалён. ' + $note)
}

function Invoke-OptRemoveOneDrive {
    # Удаляет OneDrive его же установщиком. Файлы в папке OneDrive не трогает.
    $id = 'Optimize.RemoveOneDrive'
    $title = 'Удалить OneDrive'
    if ($context.User.TargetDiffers) {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveOneDrive' -Title $title -Result 'Skipped' -Detail 'скрипт запущен от другой учётной записи, а OneDrive ставится каждому своя. Удалите через «Параметры → Приложения»'
        return
    }
    $line = ''
    foreach ($path in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\OneDriveSetup.exe') {
        $entry = Get-ItemProperty -LiteralPath $path -ErrorAction SilentlyContinue
        if ($null -ne $entry -and $entry.UninstallString) { $line = [string]$entry.UninstallString; break }
    }
    if (-not $line) {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveOneDrive' -Title $title -Result 'AlreadySet' -Detail 'OneDrive не установлен'
        return
    }
    # Если Рабочий стол, Документы или Изображения живут в OneDrive, удаление оставит их в чужой папке.
    foreach ($known in 'Desktop', 'MyDocuments', 'MyPictures') {
        $knownPath = [Environment]::GetFolderPath($known)
        if ($knownPath -match '\\OneDrive[^\\]*(\\|$)') {
            Add-PcsResult -Context $context -Id $id -Group 'RemoveOneDrive' -Title $title -Target $knownPath -Result 'Skipped' -Detail 'папка перенесена в OneDrive. Сначала выключите резервное копирование папок в настройках OneDrive'
            return
        }
    }
    if ($line -notmatch '^\s*"?([^"]+\\OneDriveSetup\.exe)"?\s*(.*)$' -or -not (Test-Path -LiteralPath $Matches[1] -PathType Leaf)) {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveOneDrive' -Title $title -Result 'Failed' -Detail 'не нашёл программу удаления OneDrive'
        return
    }
    $setup = $Matches[1]
    $arguments = $Matches[2].Trim()
    $signature = Get-AuthenticodeSignature -LiteralPath $setup
    if ([string]$signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveOneDrive' -Title $title -Target $setup -Result 'Failed' -Detail 'подпись программы удаления не принадлежит Microsoft — не запускаю'
        return
    }
    if (-not $context.Cmdlet.ShouldProcess('OneDrive', 'Удалить программу (файлы в папке OneDrive остаются)')) {
        Add-PcsResult -Context $context -Id $id -Group 'RemoveOneDrive' -Title $title -Target $setup -Result 'WouldChange' -Detail 'OneDrive был бы удалён'
        return
    }
    Invoke-PcsRestorePoint -Context $context
    $record = Add-OptRemovedApp -Name 'OneDrive' -PackageName $setup -Scope 'Program'
    Start-OptUninstaller -Path $setup -Arguments $arguments
    for ($i = 0; $i -lt 15 -and (Test-Path -LiteralPath $path); $i++) { Start-Sleep -Seconds 2 }
    if (Test-Path -LiteralPath $path) {
        Remove-OptRemovedApp -Record $record
        Add-PcsResult -Context $context -Id $id -Group 'RemoveOneDrive' -Title $title -Result 'Failed' -Detail 'программа удаления отработала, но OneDrive остался. Удалите через «Параметры → Приложения»'
        return
    }
    Add-PcsResult -Context $context -Id $id -Group 'RemoveOneDrive' -Title $title -Result 'Changed' -Detail 'OneDrive удалён, файлы в его папке не тронуты'
}

# ───────── Шапка ─────────

Write-Host ''
Write-Host 'Скорость и удобство Windows'
Write-Host ('Windows: редакция {0}, версия {1}, сборка {2}' -f $context.Windows.EditionId, $context.Windows.Version, $context.Windows.Build)
Write-Host ('Учётная запись: {0}' -f $context.User.Name)
Write-PcsUserNotice -User $context.User
Write-Host ('Группы: {0}' -f ($selected -join ', '))
if ($WhatIfPreference) {
    Write-Host 'Режим -WhatIf: ничего не меняется, файл состояния не создаётся.' -ForegroundColor Cyan
}
if ($null -ne $AppName -and $AppName.Count -gt 0 -and ($selected -notcontains 'Apps')) {
    Write-Warning 'Указан -AppName, но группа Apps не выбрана: приложения удаляться не будут. Добавьте -Group Apps.'
}
if (-not [string]::IsNullOrEmpty($DriverBackupPath) -and ($selected -notcontains 'DriverBackup')) {
    Write-Warning 'Указан -DriverBackupPath, но группа DriverBackup не выбрана: копия драйверов сделана не будет. Добавьте -Group DriverBackup.'
}

# ───────── Группы из перечня настроек (реестр) ─────────

foreach ($groupInfo in @($catalog.Groups | Where-Object { $_.Area -eq 'Optimize' })) {
    if ($selected -notcontains $groupInfo.Name) { continue }

    Write-Host ''
    Write-Host ('── {0} ({1})' -f $groupInfo.Title, $groupInfo.Name)
    foreach ($setting in @($catalog.Settings | Where-Object { $_.Area -eq 'Optimize' -and $_.Group -eq $groupInfo.Name })) {
        Invoke-PcsSetting -Context $context -Setting $setting
    }
}

# ───────── Схема питания ─────────

if ($selected -contains 'PowerPlan') {
    Write-Host ''
    Write-Host '── Схема питания (PowerPlan)'
    try {
        Invoke-OptPowerPlan
    } catch {
        Add-PcsResult -Context $context -Id 'Optimize.PowerScheme' -Group 'PowerPlan' -Title 'Схема питания' -Result 'Failed' -Detail $_.Exception.Message
    }
}

# ───────── Гибернация ─────────

if ($selected -contains 'Hibernation') {
    Write-Host ''
    Write-Host '── Гибернация (Hibernation)'
    try {
        Invoke-OptHibernationOff
    } catch {
        Add-PcsResult -Context $context -Id 'Optimize.Hibernation' -Group 'Hibernation' -Title 'Выключить гибернацию' -Result 'Failed' -Detail $_.Exception.Message
    }
}

# ───────── Автозапуск: только отчёт ─────────

if ($selected -contains 'Startup') {
    Write-Host ''
    Write-Host '── Автозапуск (Startup) — только отчёт'
    Show-OptStartupReport
}

# ───────── Копия драйверов ─────────

if ($selected -contains 'DriverBackup') {
    Write-Host ''
    Write-Host '── Копия драйверов (DriverBackup) — систему не меняет'
    try {
        Invoke-OptDriverBackup
    } catch {
        Add-PcsResult -Context $context -Group 'DriverBackup' -Title 'Копия драйверов' -Result 'Failed' -Detail $_.Exception.Message
    }
}

# ───────── Приложения ─────────

if ($selected -contains 'Apps') {
    Write-Host ''
    Write-Host '── Предустановленные приложения (Apps)'
    try {
        Invoke-OptRemoveApps
    } catch {
        Add-PcsResult -Context $context -Group 'Apps' -Title 'Удаление приложений' -Result 'Failed' -Detail $_.Exception.Message
    }
} else {
    Write-Host ''
    Write-Host 'Группа Apps (удаление предустановленных приложений) не выбрана. Посмотреть, что было бы удалено: .\Optimize-Windows.ps1 -Group Apps -WhatIf' -ForegroundColor DarkGray
}

# ───────── Edge и OneDrive ─────────

if ($selected -contains 'RemoveEdge') {
    Write-Host ''
    Write-Host '── Удаление Edge (RemoveEdge)'
    try {
        Invoke-OptRemoveEdge
    } catch {
        Add-PcsResult -Context $context -Id 'Optimize.RemoveEdge' -Group 'RemoveEdge' -Title 'Удалить Microsoft Edge' -Result 'Failed' -Detail $_.Exception.Message
    }
}

if ($selected -contains 'RemoveOneDrive') {
    Write-Host ''
    Write-Host '── Удаление OneDrive (RemoveOneDrive)'
    try {
        Invoke-OptRemoveOneDrive
    } catch {
        Add-PcsResult -Context $context -Id 'Optimize.RemoveOneDrive' -Group 'RemoveOneDrive' -Title 'Удалить OneDrive' -Result 'Failed' -Detail $_.Exception.Message
    }
}

# ───────── Итог ─────────

Write-PcsSummary -Context $context

$changed = @($context.Results | Where-Object { $_.Result -eq 'Changed' }).Count
if ($changed -gt 0) {
    Write-Host ''
    Write-Host 'Перезагрузите компьютер: длинные пути и политики начинают действовать после перезагрузки (или перезапуска программ), Проводник подхватывает свои настройки после перезапуска.'
}
Write-Host 'Dev Drive скрипт не создаёт; настройки BIOS (обновление, профиль памяти EXPO, виртуализация SVM) — руками. Подробности: docs\OPTIMIZE.md'
