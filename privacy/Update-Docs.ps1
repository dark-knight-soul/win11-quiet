#Requires -Version 5.1

<#
.SYNOPSIS
    Пересобирает таблицы в docs\PRIVACY.md и docs\OPTIMIZE.md из перечня настроек.

.DESCRIPTION
    Таблицы настроек в документах не пишутся руками: они собираются из Privacy.Settings.psd1,
    чтобы документ и скрипты не расходились. Скрипт заменяет в документах только то, что лежит
    между метками вида <!-- BEGIN TABLES --> и <!-- END TABLES --> (в готовой странице они не видны).

    Систему не меняет и прав администратора не требует: читает перечень, пишет два файла .md.
    Запускать после любой правки Privacy.Settings.psd1.

.PARAMETER Root
    Папка проекта (в ней лежат privacy и docs). По умолчанию — папка над этим скриптом.

.EXAMPLE
    .\Update-Docs.ps1
#>
[CmdletBinding()]
param([string]$Root)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Off

if ([string]::IsNullOrEmpty($Root)) { $Root = Split-Path -Parent $PSScriptRoot }
$cat = Import-PowerShellDataFile -LiteralPath (Join-Path $Root 'privacy\Privacy.Settings.psd1')

# Разделы большой инструкции Microsoft (у страницы нет надёжных якорей, поэтому называем номер раздела).
$sections = @{
    'Telemetry.DoNotShowFeedbackNotifications' = 'раздел 18.16'
    'Telemetry.FeedbackPeriod'                 = 'раздел 18.16'
    'Telemetry.FeedbackCount'                  = 'раздел 18.16'
    'Telemetry.ImplicitText'                   = 'раздел 18.21'
    'Telemetry.ImplicitInk'                    = 'раздел 18.21'
    'Ads.TrackAppLaunches'                     = 'раздел 18.1'
    'Search.DisableWebSearch'                  = 'раздел 2.1'
    'Sync.ActivityFeed'                        = 'раздел 18.22'
    'Sync.PublishUserActivities'               = 'раздел 18.22'
    'Sync.UploadUserActivities'                = 'раздел 18.22'
    'Sync.DisableSettingSync'                  = 'раздел 21'
    'Sync.DisableSettingSyncUserOverride'      = 'раздел 21'
}

function Get-DocWhere($s) {
    if ($s.Kind -eq 'Registry') { return ('`{0}\{1}`<br>`{2}` = `{3}`' -f $s.Hive, $s.Key, $s.Name, $s.Value) }
    if ($s.Kind -eq 'Task') { return ('Планировщик заданий:<br>`{0}{1}`<br>→ отключить' -f $s.TaskPath, $s.TaskName) }
    return ('Служба `{0}`<br>→ остановить, тип запуска «Отключена»' -f $s.ServiceName)
}

function Get-DocPro($s) {
    if ($s.Editions -eq 'EnterpriseOnly') { return '**Нет** — только Enterprise и Education' }
    if ($s.Doc -eq 'Unconfirmed') { return 'Не подтверждено' }
    if ($s.Kind -ne 'Registry') { return 'Да (от редакции не зависит)' }
    return 'Да'
}

function Get-DocSource($s) {
    $link = '[Microsoft]({0})' -f $s.Url
    if ($sections.ContainsKey($s.Id)) { $link = $link + ', ' + $sections[$s.Id] }
    $text = ''
    if ($s.Doc -eq 'Confirmed') {
        $text = $link + ' — подтверждено'
        if ($s.Editions -eq 'EnterpriseOnly') { $text = $text + ', включая то, что в Pro не действует' }
        if (-not [string]::IsNullOrEmpty($s.DocNote)) { $text = $text + ': ' + $s.DocNote }
    } elseif ($s.Doc -eq 'Partial') {
        $text = $link + ' — **с оговоркой:** ' + $s.DocNote
    } else {
        $text = $link + ' — **не подтверждено:** ' + $s.DocNote
    }
    if (-not [string]::IsNullOrEmpty($s.Url2)) {
        $text = $text + '<br>[Microsoft, вторая страница]({0}) — {1}' -f $s.Url2, $s.Url2Note
    }
    return $text
}

function Get-DocTable($settings) {
    $lines = @()
    $lines += '| Что это | Что меняем | Где | В Pro | Плюсы | Минусы и что сломается | Источник |'
    $lines += '| --- | --- | --- | --- | --- | --- | --- |'
    foreach ($s in $settings) {
        $lines += ('| {0} | {1} | {2} | {3} | {4} | {5} | {6} |' -f $s.What, $s.Title, (Get-DocWhere $s), (Get-DocPro $s), $s.Plus, $s.Minus, (Get-DocSource $s))
    }
    return $lines
}

function Get-DocGroupTables([string]$area, [string]$script) {
    $out = @()
    $all = @($cat.Settings | Where-Object { $_.Area -eq $area })
    foreach ($g in @($cat.Groups | Where-Object { $_.Area -eq $area })) {
        $items = @($all | Where-Object { $_.Group -eq $g.Name })
        if ($items.Count -eq 0) { continue }
        $out += ''
        $out += ('### Группа `{0}` — {1}' -f $g.Name, $g.Title)
        $out += ''
        if ($g.Default) {
            $out += 'Применяется по умолчанию.'
        } else {
            $out += ('**Необязательная:** применяется, только если назвать её явно — `.\{0} -Group {1}`.' -f $script, $g.Name)
        }
        $out += ''
        $out += Get-DocTable $items
    }
    return $out
}

function Set-DocBlock([string]$path, [string]$name, [string[]]$lines) {
    $begin = '<!-- BEGIN {0} -->' -f $name
    $end = '<!-- END {0} -->' -f $name
    $text = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
    $i = $text.IndexOf($begin)
    $j = $text.IndexOf($end)
    if ($i -lt 0 -or $j -lt $i) { throw "В файле $path нет меток $begin и $end" }
    $new = $text.Substring(0, $i + $begin.Length) + "`n" + ($lines -join "`n") + "`n" + $text.Substring($j)
    [System.IO.File]::WriteAllText($path, $new, (New-Object System.Text.UTF8Encoding($false)))
}

function Get-DocCountRow([string]$label, $settings) {
    return ('| {0} | {1} |' -f $label, @($settings).Count)
}

# ───────── PRIVACY.md ─────────
$privacyDoc = Join-Path $Root 'docs\PRIVACY.md'
$priv = @($cat.Settings | Where-Object { $_.Area -eq 'Privacy' })
$out = @(Get-DocGroupTables 'Privacy' 'Set-Privacy.ps1')

$defaultGroups = @($cat.Groups | Where-Object { $_.Default } | ForEach-Object { $_.Name })
$defaultPriv = @($priv | Where-Object { $defaultGroups -contains $_.Group })
$out += ''
$out += '### Сводка по набору'
$out += ''
$out += '| Показатель | Сколько |'
$out += '| --- | --- |'
$out += Get-DocCountRow 'Всего настроек приватности в перечне' $priv
$out += ('| из них параметров реестра / задач планировщика / служб | {0} / {1} / {2} |' -f @($priv | Where-Object { $_.Kind -eq 'Registry' }).Count, @($priv | Where-Object { $_.Kind -eq 'Task' }).Count, @($priv | Where-Object { $_.Kind -eq 'Service' }).Count)
$out += Get-DocCountRow 'Подтверждено документацией Microsoft' ($priv | Where-Object { $_.Doc -eq 'Confirmed' })
$out += Get-DocCountRow '— из них действуют в Pro' ($priv | Where-Object { $_.Doc -eq 'Confirmed' -and $_.Editions -eq 'All' })
$out += Get-DocCountRow '— из них только Enterprise и Education (в Pro пропускаются)' ($priv | Where-Object { $_.Doc -eq 'Confirmed' -and $_.Editions -eq 'EnterpriseOnly' })
$out += Get-DocCountRow 'В документации есть, но с оговоркой' ($priv | Where-Object { $_.Doc -eq 'Partial' })
$out += Get-DocCountRow 'По документации не подтверждено (только с ключом `-IncludeUnconfirmed`)' ($priv | Where-Object { $_.Doc -eq 'Unconfirmed' })
$out += Get-DocCountRow 'В группах по умолчанию' $defaultPriv
$out += Get-DocCountRow 'Реально применится в Pro при запуске без ключей' ($defaultPriv | Where-Object { $_.Editions -eq 'All' -and $_.Doc -ne 'Unconfirmed' })
$out += ''
Set-DocBlock $privacyDoc 'TABLES' $out

# ───────── OPTIMIZE.md ─────────
$optimizeDoc = Join-Path $Root 'docs\OPTIMIZE.md'
$opt = @($cat.Settings | Where-Object { $_.Area -eq 'Optimize' })
$out = @(Get-DocGroupTables 'Optimize' 'Optimize-Windows.ps1')
$out += ''
$out += ('Всего в перечне {0} настроек этого раздела: подтверждено документацией Microsoft — {1}, с оговоркой — {2}, не подтверждено — {3}.' -f $opt.Count, @($opt | Where-Object { $_.Doc -eq 'Confirmed' }).Count, @($opt | Where-Object { $_.Doc -eq 'Partial' }).Count, @($opt | Where-Object { $_.Doc -eq 'Unconfirmed' }).Count)
$out += ''
Set-DocBlock $optimizeDoc 'TABLES' $out

$out = @('')
$out += '| Приложение | Имя пакета | Откуда имя |'
$out += '| --- | --- | --- |'
foreach ($a in $cat.DefaultApps) {
    $source = 'имя пакета взято с Windows 11 26H2; способ удаления документирован'
    if ($a.Source -eq 'MicrosoftDocs') { $source = 'удаление этого пакета описано в документации Microsoft' }
    $out += ('| {0} | `{1}` | {2} |' -f $a.Title, $a.Name, $source)
}
$out += ''
Set-DocBlock $optimizeDoc 'APPS' $out

$out = @('', '```')
$out += $cat.ProtectedApps
$out += '```'
$out += ''
Set-DocBlock $optimizeDoc 'PROTECTED' $out

Write-Host ('Таблицы обновлены: настроек приватности {0}, скорости и удобства {1}.' -f $priv.Count, $opt.Count)
