#Requires -Version 5.1

<#
.SYNOPSIS
    Показывает текущее состояние всех настроек из набора. Ничего не меняет.

.DESCRIPTION
    Только читает: реестр, задачи планировщика, службы, схему питания.
    Права администратора не нужны. Без них Windows показывает не все задачи планировщика:
    такие задачи помечаются [не видно], а не «нет на ПК».

    По каждой настройке показано:
      [как в наборе]  — значение совпадает с тем, что ставит Set-Privacy / Optimize-Windows;
      [не задано]     — параметра нет (или задача/служба включена): действует поведение Windows по умолчанию;
      [другое]        — параметр есть, но значение иное;
      [нет на ПК]     — такой задачи или службы в этой версии Windows нет;
      [не видно]      — задача есть, но без прав администратора её состояние не прочитать;
      [не прочитано]  — прочитать не удалось.

    Личные настройки (раздел HKCU) показываются для того, кто вошёл в Windows.

.PARAMETER Area
    Что показывать: Privacy (приватность), Optimize (скорость) или All (всё, по умолчанию).

.PARAMETER Group
    Показать только указанные группы.

.PARAMETER OnlyDifferent
    Показать только то, что отличается от набора.

.PARAMETER PassThru
    Вернуть объекты (для Export-Csv, Format-Table), а не печатать отчёт.

.PARAMETER StatePath
    Путь к файлу состояния, если он лежит не рядом со скриптом. Отчёт его только читает.

.EXAMPLE
    .\Get-PrivacyReport.ps1

.EXAMPLE
    .\Get-PrivacyReport.ps1 -OnlyDifferent

.EXAMPLE
    .\Get-PrivacyReport.ps1 -PassThru | Export-Csv .\report.csv -NoTypeInformation -Encoding UTF8
#>
[CmdletBinding()]
param(
    [ValidateSet('All', 'Privacy', 'Optimize')]
    [string]$Area = 'All',

    [string[]]$Group,

    [switch]$OnlyDifferent,

    [switch]$PassThru,

    [string]$StatePath
)

$ErrorActionPreference = 'Stop'
# Строгий режим из профиля пользователя сюда не пускаем: код на него не рассчитан.
Set-StrictMode -Off

. (Join-Path $PSScriptRoot 'Privacy.Common.ps1')

if (-not (Test-PcsProcessBitness)) {
    Write-Warning 'Отчёт запущен из 32-разрядного PowerShell: задачи и службы могут показываться неточно. Лучше открыть обычный «Windows PowerShell».'
}

$catalog = Import-PcsCatalog -Path (Join-Path $PSScriptRoot 'Privacy.Settings.psd1')
$windows = Get-PcsWindowsInfo
$user = Get-PcsUserInfo

# ───────── Собираем состояние настроек ─────────

$rows = New-Object System.Collections.ArrayList
foreach ($setting in $catalog.Settings) {
    if ($Area -ne 'All' -and $setting.Area -ne $Area) { continue }
    if ($null -ne $Group -and $Group.Count -gt 0 -and ($Group -notcontains $setting.Group)) { continue }

    $row = Get-PcsSettingStatus -Setting $setting -UserSid $user.TargetSid

    # Пометка: политика есть, но в этой редакции Windows она не действует.
    $effective = $true
    if ($setting.Editions -eq 'EnterpriseOnly' -and -not $windows.IsEnterprise) { $effective = $false }
    $row | Add-Member -NotePropertyName 'WorksInThisEdition' -NotePropertyValue $effective

    if ($OnlyDifferent -and $row.Status -eq 'Applied') { continue }
    [void]$rows.Add($row)
}

if ($PassThru) {
    $rows.ToArray()
    return
}

# ───────── Общие сведения ─────────

Write-Host ''
Write-Host 'Отчёт о настройках приватности и скорости (только чтение)'
Write-Host ('Windows: редакция {0}, версия {1}, сборка {2}' -f $windows.EditionId, $windows.Version, $windows.Build)
Write-Host ('Учётная запись: {0}' -f $user.Name)
if ($user.TargetDiffers) {
    Write-Host ('В Windows вошёл {0}: личные настройки (HKCU) показаны для этой учётной записи.' -f $user.TargetName) -ForegroundColor Yellow
}
if (-not (Test-PcsIsAdmin)) {
    Write-Host 'Отчёт запущен без прав администратора: состояние части задач планировщика может быть не видно.' -ForegroundColor DarkGray
}
if (-not $windows.IsEnterprise) {
    Write-Host 'Редакция не Enterprise/Education: обязательные диагностические данные политикой не отключаются; политики с пометкой «только Enterprise» не действуют.' -ForegroundColor DarkGray
}

# Служба телеметрии — показываем всегда, даже если её группа не выбрана.
try {
    $diagTrack = Get-Service -Name 'DiagTrack' -ErrorAction SilentlyContinue
    if ($null -ne $diagTrack) {
        Write-Host ('Служба телеметрии DiagTrack: запуск {0}, состояние {1}' -f [string]$diagTrack.StartType, [string]$diagTrack.Status)
    }
} catch {
    Write-Host ('Служба телеметрии DiagTrack: не удалось прочитать ({0})' -f $_.Exception.Message)
}

# Антивирус, который видит Центр безопасности Windows (после установки ESET здесь должен быть он).
try {
    $products = @(Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName 'AntiVirusProduct' -ErrorAction Stop)
    if ($products.Count -gt 0) {
        Write-Host ('Антивирус по данным Центра безопасности: {0}' -f (($products | ForEach-Object { $_.displayName }) -join ', '))
    }
} catch {
    Write-Host 'Антивирус по данным Центра безопасности: не удалось прочитать.'
}

# Активная схема питания.
try {
    $schemeLine = (& powercfg.exe /getactivescheme) -join ' '
    Write-Host ('Схема питания: {0}' -f $schemeLine.Trim())
} catch {
    Write-Host 'Схема питания: не удалось прочитать.'
}

# Файл состояния: есть ли что откатывать.
if ([string]::IsNullOrEmpty($StatePath)) {
    $StatePath = Join-Path $PSScriptRoot 'privacy-state.json'
} else {
    $StatePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($StatePath)
}
if (Test-Path -LiteralPath $StatePath) {
    try {
        $state = Read-PcsState -Path $StatePath
        Write-Host ('Файл состояния: есть, записей для отката: {0}' -f $state.Items.Count)
    } catch {
        Write-Host ('Файл состояния: есть, но не читается ({0})' -f $_.Exception.Message) -ForegroundColor Yellow
    }
} else {
    Write-Host 'Файл состояния: нет (скрипты ещё ничего не меняли или откат уже сделан).'
}

# ───────── Настройки по группам ─────────

foreach ($groupInfo in $catalog.Groups) {
    $groupRows = @($rows | Where-Object { $_.Group -eq $groupInfo.Name })
    if ($groupRows.Count -eq 0) { continue }

    $defaultNote = ''
    if (-not $groupInfo.Default) { $defaultNote = ' — необязательная группа' }
    Write-Host ''
    Write-Host ('── {0} ({1}){2}' -f $groupInfo.Title, $groupInfo.Name, $defaultNote)

    foreach ($row in $groupRows) {
        $tag = '[не прочитано]'
        $color = 'Red'
        if ($row.Status -eq 'Applied')       { $tag = '[как в наборе]'; $color = 'Green' }
        elseif ($row.Status -eq 'NotSet')    { $tag = '[не задано]';    $color = 'Yellow' }
        elseif ($row.Status -eq 'Different') { $tag = '[другое]';       $color = 'Magenta' }
        elseif ($row.Status -eq 'Absent')    { $tag = '[нет на ПК]';    $color = 'DarkGray' }
        elseif ($row.Status -eq 'Hidden')    { $tag = '[не видно]';     $color = 'DarkYellow' }

        $notes = @()
        if (-not $row.WorksInThisEdition) { $notes += 'в этой редакции не действует' }
        if ($row.Doc -eq 'Partial') { $notes += 'в документации с оговоркой' }
        if ($row.Doc -eq 'Unconfirmed') { $notes += 'документацией не подтверждено' }
        $noteText = ''
        if ($notes.Count -gt 0) { $noteText = '  (' + ($notes -join '; ') + ')' }

        Write-Host ('{0,-15} {1}{2}' -f $tag, $row.Title, $noteText) -ForegroundColor $color
        Write-Host ('                сейчас: {0}; в наборе: {1}; {2}' -f $row.Current, $row.Desired, $row.Target) -ForegroundColor DarkGray
    }
}

# ───────── Итог ─────────

Write-Host ''
Write-Host '──────── Итог ────────'
$labels = [ordered]@{
    Applied   = 'как в наборе'
    NotSet    = 'не задано'
    Different = 'другое значение'
    Absent    = 'нет на этом ПК'
    Hidden    = 'не видно без прав администратора'
    Error     = 'не прочитано'
}
foreach ($code in $labels.Keys) {
    $count = @($rows | Where-Object { $_.Status -eq $code }).Count
    if ($count -gt 0) { Write-Host ('{0,4}  {1}' -f $count, $labels[$code]) }
}
Write-Host ''
Write-Host 'Переключатели, которых нет в наборе (их меняют руками в Параметрах), перечислены в docs\PRIVACY.md.'
