#Requires -Version 5.1
#Requires -RunAsAdministrator

<#
.SYNOPSIS
    Возвращает всё, что изменили Set-Privacy.ps1 и Optimize-Windows.ps1, по файлу состояния.

.DESCRIPTION
    Читает privacy-state.json и для каждой записи возвращает прежнее состояние:
      - параметр реестра: прежнее значение и тип; если параметра раньше не было — удаляет его;
      - ключи реестра, которых раньше не было, удаляет, если они остались пустыми;
      - задачу планировщика включает обратно, если она была включена;
      - службе возвращает прежний тип запуска и запускает её, если она работала;
      - схему питания возвращает прежнюю;
      - гибернацию включает обратно, если она была включена.

    Удалённые приложения автоматически НЕ возвращаются — скрипт только напомнит их список.

    Возвращённые записи убираются из файла состояния. Когда записей не остаётся,
    файл переименовывается в privacy-state.undone-<дата>.json (на память).

    С ключом -WhatIf только показывает, что было бы сделано.

.PARAMETER Id
    Вернуть только указанные настройки (можно с маской, например Edge.* или Tasks.*).
    Без параметра возвращается всё.

.PARAMETER Force
    Возвращать прежнее значение, даже если после настройки его кто-то менял
    (вы сами, другая программа или политика). Без ключа такие записи пропускаются:
    скрипт не затирает то, что поставил не он.

.PARAMETER IncludeUnlisted
    Выполнять и те записи файла состояния, которых нет в нынешнем перечне настроек
    (Privacy.Settings.psd1) или у которых там другое место.
    Зачем эта преграда: откат работает с правами администратора, а файл состояния лежит
    в обычной папке. Без ключа скрипт выполняет только записи, совпадающие с перечнем, —
    подложенная в файл чужая запись не сработает. Ключ нужен, если настройку из перечня
    убрали или перенесли: сначала посмотрите на запись глазами (-WhatIf), потом разрешайте.

.PARAMETER DropMissingUsers
    Снять записи о личных настройках учётных записей, которых на компьютере больше нет
    (профиль удалён). Вернуть им нечего и некуда, а без этого ключа такие записи остаются
    в файле состояния навсегда. Скрипт покажет, что именно снял.

.PARAMETER StatePath
    Путь к файлу состояния. По умолчанию privacy-state.json рядом со скриптом.

.EXAMPLE
    .\Undo-Privacy.ps1 -WhatIf

.EXAMPLE
    .\Undo-Privacy.ps1

.EXAMPLE
    .\Undo-Privacy.ps1 -Id Widgets.*, Search.Highlights

.NOTES
    Точку восстановления откат не создаёт: он сам возвращает систему к прежнему состоянию.

    ФАЙЛ СОСТОЯНИЯ НАДО БЕРЕЧЬ ОТ ЧУЖОЙ ПРАВКИ. Откат выполняет только записи, чьё место совпадает
    с перечнем настроек, и только для обычных учётных записей. Но ЧТО вернуть в это место (прежнее
    значение и его тип), он берёт из файла: прежнее значение могло быть любым, проверить его нечем.
    То есть тот, кто может править файл, может подсунуть свои значения настройкам из перечня.
    Держите папку со скриптами там, куда не пишут посторонние, и запускайте набор с диска NTFS.
    Личные настройки (HKCU) возвращаются той учётной записи, у которой они менялись, —
    для этого она должна быть в системе (её раздел реестра должен быть загружен).
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [string[]]$Id,

    [switch]$Force,

    [switch]$IncludeUnlisted,

    [switch]$DropMissingUsers,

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
    Write-Warning 'Скрипт запущен в PowerShell 7. Он рассчитан на Windows PowerShell 5.1: в версии 7 файл состояния читается иначе (строки, похожие на дату, превращаются в дату). Лучше запустить откат в Windows PowerShell 5.1.'
}

if ([string]::IsNullOrEmpty($StatePath)) {
    $StatePath = Join-Path $PSScriptRoot 'privacy-state.json'
} else {
    $StatePath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($StatePath)
}

if (-not (Test-Path -LiteralPath $StatePath)) {
    Write-Host ('Файл состояния не найден: {0}' -f $StatePath)
    Write-Host 'Откатывать нечего: либо скрипты ещё ничего не меняли, либо откат уже сделан.'
    return
}

$context = New-PcsContext -Cmdlet $PSCmdlet -StatePath $StatePath -ScriptName 'Undo-Privacy' -SkipRestorePoint $true
$context.Windows = Get-PcsWindowsInfo
$context.User = Get-PcsUserInfo
$context.State = Read-PcsState -Path $StatePath
$state = $context.State

# Перечень настроек нужен для двух вещей: понятные названия и проверка, что запись файла состояния
# указывает на место из перечня (см. описание ключа -IncludeUnlisted).
$titles = @{}
$listedPlaces = @{}
$listedKeys = New-Object System.Collections.ArrayList
try {
    $catalog = Import-PcsCatalog -Path (Join-Path $PSScriptRoot 'Privacy.Settings.psd1')
    foreach ($entry in $catalog.Settings) {
        $entryId = [string]$entry.Id
        $titles[$entryId] = [string]$entry.Title
        if (-not $listedPlaces.ContainsKey($entryId)) { $listedPlaces[$entryId] = New-Object System.Collections.ArrayList }
        [void]$listedPlaces[$entryId].Add((Get-PcsPlace -Object $entry))
        if ($entry.Kind -eq 'Registry') {
            [void]$listedKeys.Add((([string]$entry.Hive) + '\' + ([string]$entry.Key).Trim('\')).ToLowerInvariant())
        }
    }
} catch {
    Write-Warning ('Не удалось прочитать перечень настроек: {0}. Без него ни одна запись не считается проверенной — откат возможен только с ключом -IncludeUnlisted.' -f $_.Exception.Message)
    $titles = @{}
    $listedPlaces = @{}
}
# Записи, которые делает не перечень, а сам Optimize-Windows.ps1.
$listedPlaces['Optimize.PowerScheme'] = @('powerscheme')
$listedPlaces['Optimize.Hibernation'] = @('hibernation')

# ───────── Вспомогательные функции отката ─────────

function Get-UndoTitle {
    # Название настройки для вывода на экран.
    param([string]$ItemId, [string]$Fallback)

    if ($titles.ContainsKey($ItemId)) { return ('Вернуть: ' + $titles[$ItemId]) }
    return $Fallback
}

function Test-UndoSelected {
    # Попадает ли запись под фильтр -Id.
    param([string]$ItemId)

    if ($null -eq $Id -or $Id.Count -eq 0) { return $true }
    foreach ($mask in $Id) {
        if ($ItemId -like $mask) { return $true }
    }
    return $false
}

function Test-UndoListed {
    # Указывает ли запись на то же место, что и настройка с таким именем в перечне.
    param($Item)

    $places = $listedPlaces[[string]$Item.Id]
    if ($null -eq $places) { return $false }
    return (@($places) -contains (Get-PcsPlace -Object $Item))
}

function Test-UndoListedKey {
    # Лежит ли ключ на пути к какому-нибудь ключу из перечня (сам ключ или его предок).
    # Сравнение без масок: знаки * ? [ ] из файла состояния — обычные знаки.
    param([string]$HiveAndKey)

    foreach ($known in $listedKeys) {
        if (Test-PcsPathUnder -Path $known -Root $HiveAndKey) { return $true }
    }
    return $false
}

function Complete-UndoItem {
    # Убирает возвращённую запись из файла состояния (не в режиме -WhatIf).
    param($Item)

    if ($WhatIfPreference) { return }
    $state.Items.Remove($Item)
    Save-PcsState -State $state -Path $StatePath
}

function Get-UndoItemSid {
    # Чей личный раздел реестра затрагивает запись. Пусто — запись не про HKCU.
    # У записей HKCU идентификатор есть всегда и проверен при чтении файла состояния.
    param($Item)

    if ([string]$Item.Hive -ne 'HKCU') { return '' }
    return [string]$Item.UserSid
}

function Get-UndoMissingUserNote {
    # Для записи о личной настройке: если учётной записи на компьютере больше нет — текст об этом, иначе ''.
    param([string]$Sid)

    if ($Sid -eq '' -or (Test-PcsUserHiveLoaded -Sid $Sid) -or (Test-PcsProfileExists -Sid $Sid)) { return '' }
    return ('учётной записи {0} на этом компьютере больше нет (профиль удалён)' -f $Sid)
}

function Undo-RegistryItem {
    param($Item)

    $sid = Get-UndoItemSid -Item $Item
    $target = '{0}\{1}\{2}' -f $Item.Hive, $Item.Key, $Item.Name
    if ($sid -ne '' -and $sid -ne $context.User.Sid) { $target = $target + ' [' + (ConvertTo-PcsAccountName -Sid $sid) + ']' }
    $title = Get-UndoTitle -ItemId ([string]$Item.Id) -Fallback ('Параметр реестра ' + $Item.Id)

    if ($sid -ne '' -and -not (Test-PcsUserHiveLoaded -Sid $sid)) {
        $missingNote = Get-UndoMissingUserNote -Sid $sid
        if ($missingNote -ne '') {
            # Учётной записи больше нет: вернуть нечего и некуда.
            $saved = 'параметра не было'
            if ($Item.Existed) { $saved = ('{0} = {1}' -f [string]$Item.PrevType, (Format-PcsValue -Exists $true -Kind ([string]$Item.PrevType) -Value $Item.PrevValue)) }
            if (-not $DropMissingUsers) {
                Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Skipped' -Detail ($missingNote + ' — вернуть настройку некуда; снять такую запись: ключ -DropMissingUsers')
                return
            }
            if (-not $context.Cmdlet.ShouldProcess($target, ('Снять запись из файла состояния: ' + $missingNote))) {
                Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'WouldChange' -Detail ('запись была бы снята: ' + $missingNote)
                return
            }
            Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Info' -Detail ('запись снята без возврата: {0}. В записи хранилось прежнее значение: {1}' -f $missingNote, $saved)
            $script:droppedCount++
            Complete-UndoItem -Item $Item
            return
        }
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Skipped' -Detail 'раздел реестра этой учётной записи не загружен; войдите под ней (или запустите откат, пока она в системе)'
        return
    }

    $current = Get-PcsRegValue -Hive $Item.Hive -Key $Item.Key -Name $Item.Name -UserSid $sid
    $now = Format-PcsValue -Exists $current.Exists -Kind ([string]$current.Kind) -Value $current.Value

    # Стоит ли сейчас то самое значение, которое поставил скрипт. Сведения о нём в записи есть всегда
    # (без них файл состояния не читается). Если значение уже другое или параметра нет вовсе —
    # без ключа -Force ничего не трогаем.
    $newType = [string]$Item.NewType
    $stillOurs = ($current.Exists -and $current.Kind -eq $newType -and (Test-PcsValueEqual -Kind $newType -A $current.Value -B $Item.NewValue))
    $changedLater = ('после настройки значение меняли (сейчас: {0}, скрипт ставил: {1}) — не трогаю; вернуть прежнее всё равно: ключ -Force' -f $now, [string]$Item.NewValue)

    if ($Item.Existed) {
        $previousType = [string]$Item.PrevType
        if ($current.Exists -and $current.Kind -eq $previousType -and (Test-PcsValueEqual -Kind $previousType -A $current.Value -B $Item.PrevValue)) {
            Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'AlreadySet' -Detail 'уже прежнее значение'
            Complete-UndoItem -Item $Item
            return
        }
        if (-not $stillOurs -and -not $Force) {
            Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Skipped' -Detail $changedLater
            return
        }
        $previousText = Format-PcsValue -Exists $true -Kind $previousType -Value $Item.PrevValue
        if (-not $context.Cmdlet.ShouldProcess($target, ('Вернуть прежнее значение {0} = {1} (сейчас: {2})' -f $previousType, $previousText, $now))) {
            Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'WouldChange' -Detail ('вернулось бы {0}, сейчас: {1}' -f $previousText, $now)
            return
        }
        Set-PcsRegValue -Hive $Item.Hive -Key $Item.Key -Name $Item.Name -Type $previousType -Value $Item.PrevValue -UserSid $sid
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Restored' -Detail ('было у нас: {0}, вернули: {1}' -f $now, $previousText)
        Complete-UndoItem -Item $Item
    } else {
        if (-not $current.Exists) {
            Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'AlreadySet' -Detail 'параметра нет, как и было до настройки'
            Complete-UndoItem -Item $Item
            return
        }
        if (-not $stillOurs -and -not $Force) {
            Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Skipped' -Detail $changedLater
            return
        }
        if (-not $context.Cmdlet.ShouldProcess($target, ('Удалить параметр: до настройки его не было (сейчас: {0})' -f $now))) {
            Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'WouldChange' -Detail ('был бы удалён, сейчас: {0}' -f $now)
            return
        }
        Remove-PcsRegValue -Hive $Item.Hive -Key $Item.Key -Name $Item.Name -UserSid $sid
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Restored' -Detail 'параметр удалён (до настройки его не было)'
        Complete-UndoItem -Item $Item
    }
}

function Undo-TaskItem {
    param($Item)

    $target = 'Задача {0}{1}' -f $Item.TaskPath, $Item.TaskName
    $title = Get-UndoTitle -ItemId ([string]$Item.Id) -Fallback ('Задача планировщика ' + $Item.Id)
    $task = Get-PcsTask -TaskPath $Item.TaskPath -TaskName $Item.TaskName
    if ($null -eq $task) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'NotFound' -Detail 'задачи больше нет — возвращать нечего'
        Complete-UndoItem -Item $Item
        return
    }
    $now = [string]$task.State
    if ([string]$Item.PrevState -eq 'Disabled' -or $now -ne 'Disabled') {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'AlreadySet' -Detail ('сейчас: {0}, до настройки: {1}' -f $now, $Item.PrevState)
        Complete-UndoItem -Item $Item
        return
    }
    if (-not $context.Cmdlet.ShouldProcess($target, 'Включить задачу планировщика обратно')) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'WouldChange' -Detail 'была бы включена'
        return
    }
    Enable-ScheduledTask -TaskPath $Item.TaskPath -TaskName $Item.TaskName -ErrorAction Stop | Out-Null
    # Проверяем по факту: команда могла пройти, а задача остаться отключённой.
    $after = Get-PcsTask -TaskPath $Item.TaskPath -TaskName $Item.TaskName
    if ($null -eq $after -or [string]$after.State -eq 'Disabled') {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Failed' -Detail 'команда прошла, но задача осталась отключённой'
        return
    }
    Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Restored' -Detail 'задача включена'
    Complete-UndoItem -Item $Item
}

function Undo-ServiceItem {
    param($Item)

    $target = 'Служба ' + $Item.ServiceName
    $title = Get-UndoTitle -ItemId ([string]$Item.Id) -Fallback ('Служба ' + $Item.Id)
    $service = Get-Service -Name $Item.ServiceName -ErrorAction SilentlyContinue
    if ($null -eq $service) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'NotFound' -Detail 'службы больше нет — возвращать нечего'
        Complete-UndoItem -Item $Item
        return
    }
    $previousStart = [string]$Item.PrevStartType
    if (@('Automatic', 'Manual', 'Disabled') -notcontains $previousStart) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Manual' -Detail ('прежний тип запуска «{0}» вернуть командой нельзя; поставьте его руками в оснастке «Службы». Запись из файла состояния снята' -f $previousStart)
        Complete-UndoItem -Item $Item
        return
    }
    $currentStart = [string]$service.StartType
    $now = '{0}, {1}' -f $currentStart, [string]$service.Status
    $was = '{0}, {1}' -f $previousStart, [string]$Item.PrevStatus
    $wasRunning = ([string]$Item.PrevStatus -eq 'Running')

    if ($currentStart -eq $previousStart -and $previousStart -eq 'Disabled') {
        # Запуск был запрещён и до настройки. Если служба тогда всё же работала — запустить отключённую
        # службу нельзя, а включать её ради этого было бы не «как было».
        $note = 'запуск был запрещён и до настройки'
        if ($wasRunning -and [string]$service.Status -ne 'Running') { $note = $note + '; служба тогда работала, но запустить отключённую службу нельзя — оставлена остановленной' }
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'AlreadySet' -Detail $note
        Complete-UndoItem -Item $Item
        return
    }
    if ($currentStart -eq $previousStart -and (-not $wasRunning -or [string]$service.Status -eq 'Running')) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'AlreadySet' -Detail ('сейчас: {0}, до настройки: {1}' -f $now, $was)
        Complete-UndoItem -Item $Item
        return
    }
    if ($currentStart -ne 'Disabled' -and $currentStart -ne $previousStart -and -not $Force) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Skipped' -Detail ('после настройки запуск службы меняли (сейчас: {0}, скрипт ставил: Disabled) — не трогаю; вернуть прежнее всё равно: ключ -Force' -f $now)
        return
    }
    if (-not $context.Cmdlet.ShouldProcess($target, ('Вернуть службе прежний запуск: {0} (сейчас: {1})' -f $was, $now))) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'WouldChange' -Detail ('вернулось бы: {0}, сейчас: {1}' -f $was, $now)
        return
    }

    # -Confirm:$false: согласие уже получено выше. Без этого при запуске с -Confirm команды спросили бы
    # второй раз, а на ответ «Нет» молча ничего бы не сделали.
    Set-Service -Name $Item.ServiceName -StartupType $previousStart -Confirm:$false -ErrorAction Stop
    if ($Item.PrevDelayed -and $previousStart -eq 'Automatic') {
        # «Автоматически (отложенный запуск)» в PowerShell 5.1 задаётся только через sc.exe.
        & sc.exe config $Item.ServiceName start= delayed-auto | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Warning ('Не удалось вернуть службе {0} отложенный запуск (sc.exe вернул {1}); служба оставлена с обычным автоматическим запуском.' -f $Item.ServiceName, $LASTEXITCODE)
        }
    }
    $startProblem = ''
    if ($wasRunning -and $previousStart -ne 'Disabled') {
        try {
            Start-Service -Name $Item.ServiceName -Confirm:$false -ErrorAction Stop
        } catch {
            $startProblem = $_.Exception.Message
        }
    }

    # Проверяем по факту, а не по тому, что команды не выдали ошибок.
    $after = Get-Service -Name $Item.ServiceName -ErrorAction SilentlyContinue
    if ($null -eq $after -or [string]$after.StartType -ne $previousStart) {
        $afterText = 'служба не найдена'
        if ($null -ne $after) { $afterText = [string]$after.StartType }
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Failed' -Detail ('тип запуска не вернулся: сейчас {0}, нужен {1}' -f $afterText, $previousStart)
        return
    }
    if ($wasRunning -and $previousStart -ne 'Disabled' -and [string]$after.Status -ne 'Running') {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Restored' -Detail ('тип запуска возвращён ({0}), но служба пока не работает (сейчас: {1}); она запустится после перезагрузки. {2}' -f $previousStart, [string]$after.Status, $startProblem)
    } else {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Restored' -Detail ('возвращено: {0}' -f $was)
    }
    Complete-UndoItem -Item $Item
}

function Undo-PowerSchemeItem {
    param($Item)

    $target = 'Схема питания'
    $title = 'Вернуть прежнюю схему питания'
    $guidPattern = '([0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})'
    $previousGuid = [string]$Item.PrevGuid
    if ($previousGuid -notmatch ('^' + $guidPattern + '$')) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Failed' -Detail 'в файле состояния нет правильного идентификатора прежней схемы'
        return
    }
    $activeRaw = (& powercfg.exe /getactivescheme) -join ' '
    $activeGuid = ''
    if ($LASTEXITCODE -eq 0 -and $activeRaw -match $guidPattern) { $activeGuid = $Matches[1].ToLower() }
    if ($activeGuid -ne '' -and $activeGuid -eq $previousGuid.ToLower()) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'AlreadySet' -Detail 'уже прежняя схема'
        Complete-UndoItem -Item $Item
        return
    }
    $newGuid = ([string]$Item.NewGuid).ToLower()
    if ($newGuid -ne '' -and $activeGuid -ne '' -and $activeGuid -ne $newGuid -and -not $Force) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Skipped' -Detail ('после настройки схему питания меняли (сейчас: {0}) — не трогаю; вернуть прежнюю всё равно: ключ -Force' -f $activeRaw.Trim())
        return
    }
    $schemeList = (& powercfg.exe /list) -join ' '
    if ($LASTEXITCODE -eq 0 -and $schemeList -notmatch [regex]::Escape($previousGuid)) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Manual' -Detail ('прежней схемы питания ({0}) на компьютере больше нет — возвращать нечего. Запись из файла состояния снята' -f [string]$Item.PrevText)
        Complete-UndoItem -Item $Item
        return
    }
    if (-not $context.Cmdlet.ShouldProcess($target, ('Вернуть прежнюю схему питания {0}' -f $previousGuid))) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'WouldChange' -Detail ('вернулась бы схема {0}' -f $previousGuid)
        return
    }
    & powercfg.exe /setactive $previousGuid | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Failed' -Detail ('powercfg вернул код {0}' -f $LASTEXITCODE)
        return
    }
    Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Restored' -Detail ('включена схема {0}' -f $previousGuid)
    Complete-UndoItem -Item $Item
}

function Undo-HibernationItem {
    param($Item)

    $target = 'powercfg /hibernate on'
    $title = 'Вернуть гибернацию'
    $hiberFile = $env:SystemDrive + '\hiberfil.sys'
    if (-not $Item.PrevEnabled) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'AlreadySet' -Detail 'до настройки гибернация была выключена'
        Complete-UndoItem -Item $Item
        return
    }
    if ([System.IO.File]::Exists($hiberFile)) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'AlreadySet' -Detail 'гибернация уже включена (файл гибернации есть)'
        Complete-UndoItem -Item $Item
        return
    }
    if (-not $context.Cmdlet.ShouldProcess('Гибернация', 'Включить гибернацию обратно (powercfg /hibernate on)')) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'WouldChange' -Detail 'гибернация была бы включена'
        return
    }
    & powercfg.exe /hibernate on | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Failed' -Detail ('powercfg вернул код {0}' -f $LASTEXITCODE)
        return
    }
    if (-not [System.IO.File]::Exists($hiberFile)) {
        Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Failed' -Detail 'команда прошла, но файл гибернации не появился'
        return
    }
    Add-PcsResult -Context $context -Id $Item.Id -Title $title -Target $target -Result 'Restored' -Detail ('гибернация включена. Вид файла Windows выбрала сама; до настройки файл занимал {0} МБ. Полный файл, если нужен: powercfg /h /type full' -f [string]$Item.PrevFileSizeMb)
    Complete-UndoItem -Item $Item
}

# ───────── Шапка ─────────

Write-Host ''
Write-Host 'Откат настроек по файлу состояния'
Write-Host ('Файл: {0}' -f $StatePath)
Write-Host ('Записей: {0}; ключей реестра, созданных скриптами: {1}' -f $state.Items.Count, $state.CreatedKeys.Count)
Write-PcsUserNotice -User $context.User
if ($WhatIfPreference) {
    Write-Host 'Режим -WhatIf: ничего не меняется.' -ForegroundColor Cyan
}
Write-Host ''

# ───────── Откат записей — в обратном порядке ─────────

$items = @($state.Items)
[array]::Reverse($items)

# Пути реестра выбранных записей — чтобы при частичном откате (-Id) убирать только «их» ключи.
$selectedPaths = New-Object System.Collections.ArrayList
$selectedCount = 0
$unlistedCount = 0
$script:droppedCount = 0
# Для режима -WhatIf: сами записи (не их имена), которые настоящий запуск вернул бы или которые уже как раньше.
# Имён мало: у одной настройки может быть две записи — для старого и нового места.
$wouldReturnItems = New-Object System.Collections.ArrayList

foreach ($item in $items) {
    if (-not (Test-UndoSelected -ItemId ([string]$item.Id))) { continue }
    $selectedCount++
    if ($item.Kind -eq 'Registry') { [void]$selectedPaths.Add(([string]$item.Hive + '\' + [string]$item.Key)) }
    $resultsBefore = $context.Results.Count
    try {
        if (-not $IncludeUnlisted -and -not (Test-UndoListed -Item $item)) {
            $unlistedCount++
            Add-PcsResult -Context $context -Id ([string]$item.Id) -Title ('Запись ' + [string]$item.Id) -Target (Get-PcsPlace -Object $item) -Result 'Skipped' -Detail 'такой настройки нет в нынешнем перечне (или у неё там другое место) — без проверки не выполняю; посмотрите запись и разрешите ключом -IncludeUnlisted'
            continue
        }
        if ($item.Kind -eq 'Registry') {
            Undo-RegistryItem -Item $item
        } elseif ($item.Kind -eq 'Task') {
            Undo-TaskItem -Item $item
        } elseif ($item.Kind -eq 'Service') {
            Undo-ServiceItem -Item $item
        } elseif ($item.Kind -eq 'PowerScheme') {
            Undo-PowerSchemeItem -Item $item
        } elseif ($item.Kind -eq 'Hibernation') {
            Undo-HibernationItem -Item $item
        } else {
            Add-PcsResult -Context $context -Id ([string]$item.Id) -Title ('Запись ' + [string]$item.Id) -Result 'Skipped' -Detail ('неизвестный вид записи: {0}' -f $item.Kind)
        }
    } catch {
        Add-PcsResult -Context $context -Id ([string]$item.Id) -Title ('Запись ' + [string]$item.Id) -Result 'Failed' -Detail $_.Exception.Message
    }
    # Итог именно этой записи — последняя строка, добавленная при её обработке.
    if ($context.Results.Count -gt $resultsBefore) {
        $lastResult = [string]$context.Results[$context.Results.Count - 1].Result
        if ($lastResult -eq 'WouldChange' -or $lastResult -eq 'AlreadySet') { [void]$wouldReturnItems.Add($item) }
    }
}

# ───────── Ключи реестра, которых раньше не было ─────────
# Удаляем только пустые и только те, что создали сами. Сначала самые глубокие.
# Ключи из личного раздела записаны как HKU\<SID>\...: трогаем их, только пока раздел этой учётной записи загружен.

$fullUndo = ($null -eq $Id -or $Id.Count -eq 0)
if (-not $fullUndo -and $selectedCount -eq 0) {
    Write-Warning ('Под -Id {0} не подошла ни одна запись файла состояния. Имена записей: {1}' -f ($Id -join ', '), ((@($state.Items | ForEach-Object { [string]$_.Id }) | Sort-Object -Unique) -join ', '))
}

$waitingKeys = 0
$createdKeys = @($state.CreatedKeys | Sort-Object -Property Length -Descending)
foreach ($createdKey in $createdKeys) {
    try {
        $keyPath = Split-PcsKeyPath -FullPath ([string]$createdKey)
        if ($null -eq $keyPath) {
            # Непонятное имя — такой ключ не трогаем и больше за ним не следим.
            if (-not $WhatIfPreference) { $state.CreatedKeys.Remove($createdKey) }
            continue
        }
        # Тот же ключ в виде «куст\ключ», как в записях: HKLM\... или HKCU\...
        $logicalPath = $keyPath.Root + '\' + $keyPath.Relative
        $keySid = ''
        if ($keyPath.Root -eq 'HKU') {
            $logicalPath = 'HKCU\' + $keyPath.Relative
            $keySid = $keyPath.UserSid
            if (-not (Test-PcsUserHiveLoaded -Sid $keySid)) {
                if ($DropMissingUsers -and $fullUndo -and (Get-UndoMissingUserNote -Sid $keySid) -ne '') {
                    # Учётной записи больше нет — её раздела реестра тоже. Следить за ключом незачем.
                    if (-not $WhatIfPreference) { $state.CreatedKeys.Remove($createdKey) }
                    Add-PcsResult -Context $context -Title 'Ключ реестра' -Target ([string]$createdKey) -Result 'Info' -Detail 'снят с учёта: учётной записи на этом компьютере больше нет'
                    continue
                }
                $waitingKeys++
                continue
            }
        }

        # При частичном откате берём только ключи, внутри которых лежат выбранные записи.
        if (-not $fullUndo) {
            $related = $false
            foreach ($path in $selectedPaths) {
                if (Test-PcsPathUnder -Path $path -Root $logicalPath) { $related = $true }
            }
            if (-not $related) { continue }
        }

        if (-not $IncludeUnlisted -and -not (Test-UndoListedKey -HiveAndKey $logicalPath)) {
            Add-PcsResult -Context $context -Title 'Ключ реестра' -Target ([string]$createdKey) -Result 'Skipped' -Detail 'ключ не относится к настройкам нынешнего перечня — без проверки не трогаю (ключ -IncludeUnlisted)'
            $unlistedCount++
            continue
        }

        # Пока в ключе или под ним остаются наши невозвращённые записи — ключ рано убирать.
        # В режиме -WhatIf записи из состояния не убираются, поэтому те, что были бы возвращены,
        # считаем уже возвращёнными; пропущенные и упавшие с ошибкой по-прежнему держат ключ.
        $ours = @($state.Items | Where-Object {
            $_.Kind -eq 'Registry' -and
            (-not ($WhatIfPreference -and $wouldReturnItems.Contains($_))) -and
            ($keySid -eq '' -or (Get-UndoItemSid -Item $_) -eq $keySid) -and
            (Test-PcsPathUnder -Path ([string]$_.Hive + '\' + [string]$_.Key) -Root $logicalPath)
        })
        if ($ours.Count -gt 0) { continue }

        if (-not $context.Cmdlet.ShouldProcess([string]$createdKey, 'Удалить ключ реестра, если он пуст (до настройки его не было)')) {
            continue
        }
        $outcome = Remove-PcsEmptyKey -FullPath ([string]$createdKey)
        if ($outcome -eq 'Removed') {
            Add-PcsResult -Context $context -Title 'Ключ реестра' -Target ([string]$createdKey) -Result 'Restored' -Detail 'пустой ключ удалён (до настройки его не было)'
            $state.CreatedKeys.Remove($createdKey)
        } elseif ($outcome -eq 'NotEmpty') {
            # Наших записей в ключе уже нет, а он не пуст — значит, там чужие данные. Оставляем и больше за ним не следим.
            Add-PcsResult -Context $context -Title 'Ключ реестра' -Target ([string]$createdKey) -Result 'Info' -Detail 'ключ не пуст (в нём есть не наши данные) — оставлен'
            $state.CreatedKeys.Remove($createdKey)
        } elseif ($outcome -eq 'Refused') {
            # Ключ не из тех веток, где скрипт удаляет ключи (см. Get-PcsDeletableRoots). Оставляем как есть.
            Add-PcsResult -Context $context -Title 'Ключ реестра' -Target ([string]$createdKey) -Result 'Info' -Detail 'ключ оставлен: в этой ветке реестра скрипт ключи не удаляет'
            $state.CreatedKeys.Remove($createdKey)
        } else {
            # Missing — ключа уже нет.
            $state.CreatedKeys.Remove($createdKey)
        }
    } catch {
        Add-PcsResult -Context $context -Title 'Ключ реестра' -Target ([string]$createdKey) -Result 'Failed' -Detail $_.Exception.Message
    }
}
if (-not $WhatIfPreference) {
    Save-PcsState -State $state -Path $StatePath
}

# ───────── Удалённые приложения: вернуть автоматически нельзя ─────────

if ($state.RemovedApps.Count -gt 0) {
    Write-Host ''
    Write-Host 'Приложения, удалённые через Optimize-Windows.ps1, автоматически не возвращаются.'
    Write-Host 'Установка из Microsoft Store вернёт приложение только той учётной записи, которая его ставит;'
    Write-Host 'в набор для новых учётных записей оно так не вернётся.'
    foreach ($app in $state.RemovedApps) {
        $where = 'у пользователя'
        if ([string]$app.Scope -eq 'Provisioned') { $where = 'из набора для новых учётных записей' }
        $source = 'из Microsoft Store'
        if ([string]$app.Scope -eq 'Program') { $where = 'с компьютера'; $source = 'установщиком с сайта Microsoft' }
        Add-PcsResult -Context $context -Id ([string]$app.Name) -Title ('Приложение ' + [string]$app.Name) -Result 'Manual' -Detail ('удалено {0} {1}; вернуть — {2}' -f $where, $app.RemovedAt, $source)
    }
}

# ───────── Итог ─────────

Write-Host ''
Write-Host '──────── Итог ────────'
$labels = [ordered]@{
    Restored    = 'возвращено'
    AlreadySet  = 'уже было как до настройки'
    WouldChange = 'было бы возвращено (режим -WhatIf или отказ на вопрос)'
    Skipped     = 'пропущено'
    NotFound    = 'нет на этом ПК'
    Manual      = 'нужно сделать руками'
    Failed      = 'ОШИБОК'
}
foreach ($code in $labels.Keys) {
    $count = @($context.Results | Where-Object { $_.Result -eq $code }).Count
    if ($count -gt 0) { Write-Host ('{0,4}  {1}' -f $count, $labels[$code]) }
}

if (-not $WhatIfPreference) {
    if ($state.Items.Count -eq 0 -and $state.CreatedKeys.Count -eq 0) {
        # Всё возвращено: файл больше не нужен для отката, но оставляем его на память под другим именем.
        $archive = Join-Path (Split-Path -Parent $StatePath) ('privacy-state.undone-{0}.json' -f (Get-Date).ToString('yyyyMMdd-HHmmss'))
        Move-Item -LiteralPath $StatePath -Destination $archive -Force -Confirm:$false
        # Запасная копия прошлого шага больше не нужна и только путала бы.
        $backup = $StatePath + '.bak'
        if (Test-Path -LiteralPath $backup) { Remove-Item -LiteralPath $backup -Force -Confirm:$false -ErrorAction SilentlyContinue }
        Write-Host ''
        Write-Host ('Откат полный. Файл состояния переименован: {0}' -f $archive)
    } else {
        Write-Host ''
        Write-Host ('В файле состояния осталось записей: {0}, ключей: {1}. Файл: {2}' -f $state.Items.Count, $state.CreatedKeys.Count, $StatePath)
        $notLoaded = @($context.Results | Where-Object { $_.Result -eq 'Skipped' -and $_.Detail -like '*не загружен*' }).Count
        if ($notLoaded -gt 0 -or $waitingKeys -gt 0) {
            Write-Host ('Часть относится к учётной записи, которой сейчас нет в системе (записей {0}, ключей {1}). Запустите откат, когда она войдёт.' -f $notLoaded, $waitingKeys)
        }
        if (@($context.Results | Where-Object { $_.Result -eq 'Skipped' -and $_.Detail -like '*-Force*' }).Count -gt 0) {
            Write-Host 'Часть значений меняли после настройки — они оставлены как есть. Вернуть и их: .\Undo-Privacy.ps1 -Force'
        }
        if (@($context.Results | Where-Object { $_.Result -eq 'Skipped' -and $_.Detail -like '*-DropMissingUsers*' }).Count -gt 0) {
            Write-Host 'Есть записи учётных записей, которых на компьютере больше нет. Снять их: .\Undo-Privacy.ps1 -DropMissingUsers'
        }
        if ($unlistedCount -gt 0) {
            Write-Host ('Записей и ключей не из нынешнего перечня: {0}. Посмотрите их (-WhatIf -IncludeUnlisted) и, если всё верно, запустите откат с ключом -IncludeUnlisted.' -f $unlistedCount)
        }
    }
    if ($script:droppedCount -gt 0) {
        Write-Host ('Снято без возврата записей удалённых учётных записей: {0} (что именно — в строках «[сведения]» выше).' -f $script:droppedCount)
    }
    $restored = @($context.Results | Where-Object { $_.Result -eq 'Restored' }).Count
    if ($restored -gt 0) {
        Write-Host 'Перезагрузите компьютер, чтобы Windows перечитала политики.'
    }
}
