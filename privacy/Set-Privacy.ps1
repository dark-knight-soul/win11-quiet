#Requires -Version 5.1
#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Умеренная настройка приватности Windows 11 Pro: меньше телеметрии, рекламы и «рекомендаций».

.DESCRIPTION
    Скрипт меняет только документированные настройки (политики и параметры реестра,
    задачи планировщика, по желанию — одну службу). Полный перечень с пояснениями —
    в docs\PRIVACY.md, сам перечень — в файле Privacy.Settings.psd1 рядом со скриптом.

    Чего скрипт НЕ делает (намеренно):
      - не трогает Microsoft Defender, SmartScreen и брандмауэр Windows;
      - не мешает обновлениям Windows, Магазину, winget, активации и входу в приложения;
      - не правит файл hosts.

    Как он работает:
      - перед первым изменением пробует создать точку восстановления
        (не вышло — напишет почему и продолжит);
      - перед КАЖДЫМ изменением записывает прежнее состояние в privacy-state.json
        рядом со скриптом; откат — Undo-Privacy.ps1;
      - повторный запуск безопасен: то, что уже настроено, пропускается,
        а запись «как было» не перезаписывается;
      - с ключом -WhatIf только показывает, что было бы сделано, и ничего не меняет
        (файл состояния тоже не создаётся).

    Запускать в Windows PowerShell 5.1 от имени администратора, под той учётной записью,
    которой пользуетесь каждый день (часть настроек лежит в разделе реестра пользователя).

.PARAMETER Group
    Какие группы настроек применить. Если не указать — применяются группы по умолчанию:
    Telemetry, Advertising, Search, AI, Widgets, Sync, Edge, DeliveryOptimization, Tasks.
    Необязательные группы (только если назвать явно или с ключом -All):
    AppExperienceTasks, DiagTrackService, ErrorReporting, Speech.

.PARAMETER All
    Применить все группы, включая необязательные.

.PARAMETER IncludeEnterpriseOnly
    Записать и те политики, которые по документации Microsoft действуют только
    в Enterprise и Education. В Pro они бесполезны, поэтому по умолчанию пропускаются.

.PARAMETER IncludeUnconfirmed
    Применить и настройки, действие которых документацией Microsoft не подтверждено.

.PARAMETER SkipRestorePoint
    Не пытаться создать точку восстановления.

.PARAMETER StatePath
    Путь к файлу состояния. По умолчанию privacy-state.json рядом со скриптом.

.EXAMPLE
    .\Set-Privacy.ps1 -WhatIf
    Показать, что было бы изменено. Ничего не меняется.

.EXAMPLE
    .\Set-Privacy.ps1
    Применить умеренный набор.

.EXAMPLE
    .\Set-Privacy.ps1 -Group Telemetry, Edge
    Применить только две группы.

.EXAMPLE
    .\Set-Privacy.ps1 -Group DiagTrackService
    Дополнительно остановить и отключить службу телеметрии.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateSet('Telemetry', 'Advertising', 'Search', 'AI', 'Widgets', 'Sync', 'Edge',
        'DeliveryOptimization', 'Tasks', 'AppExperienceTasks', 'DiagTrackService', 'ErrorReporting', 'Speech')]
    [string[]]$Group,

    [switch]$All,

    [switch]$IncludeEnterpriseOnly,

    [switch]$IncludeUnconfirmed,

    [switch]$SkipRestorePoint,

    [string]$StatePath
)

$ErrorActionPreference = 'Stop'
# Строгий режим из профиля пользователя сюда не пускаем: код на него не рассчитан.
Set-StrictMode -Off

. (Join-Path $PSScriptRoot 'Privacy.Common.ps1')

# ───────── Проверки перед началом ─────────

if (-not (Test-PcsProcessBitness)) {
    throw 'Скрипт запущен из 32-разрядного PowerShell на 64-разрядной Windows. Откройте обычный «Windows PowerShell» (не x86) от имени администратора и запустите снова.'
}
if ($PSVersionTable.PSEdition -eq 'Core') {
    Write-Warning 'Скрипт запущен в PowerShell 7. Он рассчитан на Windows PowerShell 5.1: в версии 7 нет команды создания точки восстановления, поэтому точка создана не будет.'
}

if ([string]::IsNullOrEmpty($StatePath)) {
    $StatePath = Join-Path $PSScriptRoot 'privacy-state.json'
} else {
    # Методы .NET не знают о текущей папке PowerShell — превращаем путь в полный.
    $StatePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($StatePath)
}

$catalog = Import-PcsCatalog -Path (Join-Path $PSScriptRoot 'Privacy.Settings.psd1')

$context = New-PcsContext -Cmdlet $PSCmdlet -StatePath $StatePath -ScriptName 'Set-Privacy' -SkipRestorePoint $SkipRestorePoint.IsPresent
$context.Windows = Get-PcsWindowsInfo
$context.User = Get-PcsUserInfo
if ($SkipRestorePoint) { $context.RestorePointNote = 'не создавалась (указан ключ -SkipRestorePoint).' }

# Файл состояния читаем ДО любых изменений: если он повреждён или с другого ПК — останавливаемся.
$context.State = Read-PcsState -Path $StatePath

# ───────── Какие группы применяем ─────────

$privacyGroups = @($catalog.Groups | Where-Object { $_.Area -eq 'Privacy' })
$selected = @()
if ($All) {
    $selected = @($privacyGroups | ForEach-Object { $_.Name })
} elseif ($null -ne $Group -and $Group.Count -gt 0) {
    $selected = @($Group)
} else {
    $selected = @($privacyGroups | Where-Object { $_.Default } | ForEach-Object { $_.Name })
}

# ───────── Шапка ─────────

Write-Host ''
Write-Host 'Настройка приватности Windows (умеренный набор)'
Write-Host ('Windows: редакция {0}, версия {1}, сборка {2}' -f $context.Windows.EditionId, $context.Windows.Version, $context.Windows.Build)
Write-Host ('Учётная запись: {0}' -f $context.User.Name)
Write-Host ('Группы: {0}' -f ($selected -join ', '))
if ($WhatIfPreference) {
    Write-Host 'Режим -WhatIf: ничего не меняется, файл состояния не создаётся.' -ForegroundColor Cyan
}
if (-not $context.Windows.IsEnterprise) {
    Write-Host 'Редакция не Enterprise и не Education: политики «только Enterprise» пропускаются, обязательные диагностические данные отключить политикой нельзя.' -ForegroundColor DarkGray
}
Write-PcsUserNotice -User $context.User
if ($context.State.FileExists) {
    Write-Host ('Найден файл состояния ({0} записей): прежние значения из него сохраняются как есть.' -f $context.State.Items.Count) -ForegroundColor DarkGray
}

# ───────── Применение ─────────

foreach ($groupInfo in $privacyGroups) {
    if ($selected -notcontains $groupInfo.Name) { continue }

    Write-Host ''
    Write-Host ('── {0} ({1})' -f $groupInfo.Title, $groupInfo.Name)

    $groupSettings = @($catalog.Settings | Where-Object { $_.Area -eq 'Privacy' -and $_.Group -eq $groupInfo.Name })
    foreach ($setting in $groupSettings) {
        Invoke-PcsSetting -Context $context -Setting $setting -IncludeEnterpriseOnly $IncludeEnterpriseOnly.IsPresent -IncludeUnconfirmed $IncludeUnconfirmed.IsPresent
    }
}

# ───────── Итог ─────────

Write-PcsSummary -Context $context

$changed = @($context.Results | Where-Object { $_.Result -eq 'Changed' }).Count
if ($changed -gt 0) {
    Write-Host ''
    Write-Host 'Перезагрузите компьютер: часть политик (в том числе Recall, виджеты, Edge) начинает действовать только после перезагрузки.'
}
Write-Host 'Проверить состояние в любой момент (права администратора не нужны): .\Get-PrivacyReport.ps1'
Write-Host 'Что осталось сделать руками (переключатели в Параметрах, правила ESET): docs\PRIVACY.md'
