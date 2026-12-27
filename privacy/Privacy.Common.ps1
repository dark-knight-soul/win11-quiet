#
# Общие функции для скриптов этой папки:
#   Set-Privacy.ps1, Undo-Privacy.ps1, Get-PrivacyReport.ps1, Optimize-Windows.ps1.
#
# Файл подключают «через точку»:  . (Join-Path $PSScriptRoot 'Privacy.Common.ps1')
# Сам по себе он ничего не меняет — только объявляет функции.
#
# Написан под Windows PowerShell 5.1 (он есть в любой Windows 11):
# без операторов ??, ?., ?:, && и ||, без ConvertFrom-Json -AsHashtable.
#
# С реестром работаем через .NET и всегда открываем 64-разрядное представление,
# чтобы политика не попала в WOW6432Node, если скрипт запустили из 32-разрядной оболочки.
#

# ───────────────────────── Проверки окружения ─────────────────────────

function Test-PcsProcessBitness {
    # Истина, если разрядность процесса совпадает с разрядностью Windows.
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
        return $false
    }
    return $true
}

function Import-PcsCatalog {
    # Читает перечень настроек из файла данных. Код из файла не выполняется.
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Не найден файл с перечнем настроек: $Path"
    }
    $catalog = Import-PowerShellDataFile -LiteralPath $Path
    if ($null -eq $catalog -or $null -eq $catalog.Settings -or $null -eq $catalog.Groups) {
        throw "Файл с перечнем настроек повреждён (нет разделов Settings или Groups): $Path"
    }
    return $catalog
}

function Get-PcsWindowsInfo {
    # Редакция и версия Windows. Нужна, чтобы не применять политики «только Enterprise» в Pro.
    $key = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $edition = [string](Get-PcsRegValue -Hive 'HKLM' -Key $key -Name 'EditionID').Value
    $version = [string](Get-PcsRegValue -Hive 'HKLM' -Key $key -Name 'DisplayVersion').Value
    $build   = [string](Get-PcsRegValue -Hive 'HKLM' -Key $key -Name 'CurrentBuild').Value
    $ubr     = [string](Get-PcsRegValue -Hive 'HKLM' -Key $key -Name 'UBR').Value

    $isEnterprise = $false
    if ($edition -match '^(Enterprise|Education|IoTEnterprise)') { $isEnterprise = $true }

    return [pscustomobject]@{
        EditionId    = $edition
        Version      = $version
        Build        = ('{0}.{1}' -f $build, $ubr)
        IsEnterprise = $isEnterprise
    }
}

function ConvertTo-PcsAccountName {
    # Имя учётной записи по её идентификатору (SID). Не получилось — возвращает сам SID.
    param([Parameter(Mandatory = $true)][string]$Sid)

    try {
        return ([System.Security.Principal.SecurityIdentifier]$Sid).Translate([System.Security.Principal.NTAccount]).Value
    } catch {
        return $Sid
    }
}

function Test-PcsIsAdmin {
    # Запущен ли процесс с правами администратора.
    $principal = New-Object System.Security.Principal.WindowsPrincipal([System.Security.Principal.WindowsIdentity]::GetCurrent())
    return $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-PcsUserSid {
    # Похож ли идентификатор на SID обычной учётной записи: локальной или доменной (S-1-5-21-…)
    # либо учётной записи Microsoft Entra (S-1-12-1-…).
    # Служебные идентификаторы (S-1-5-18, .DEFAULT) и любые строки с посторонними знаками не подходят:
    # идентификатор подставляется в путь реестра HKEY_USERS\<SID>, и чужое туда попасть не должно.
    param([string]$Sid)

    return ($Sid -cmatch '^S-1-5-21-\d+-\d+-\d+-\d+\z' -or $Sid -cmatch '^S-1-12-1-\d+-\d+-\d+-\d+\z')
}

function Test-PcsPathUnder {
    # Истина, если путь равен корню или лежит под ним. Сравнение без масок и без учёта регистра:
    # знаки * ? [ ] в путях — обычные знаки, а «Edge» не считается частью «EdgeUpdate».
    param([string]$Path, [string]$Root)

    $pathText = $Path.Trim('\')
    $rootText = $Root.Trim('\')
    if ($rootText -eq '') { return $false }
    if ($pathText.Equals($rootText, [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    return $pathText.StartsWith(($rootText + '\'), [System.StringComparison]::OrdinalIgnoreCase)
}

function Test-PcsProfileExists {
    # Есть ли на компьютере профиль учётной записи (по списку профилей Windows). Только чтение.
    param([string]$Sid)

    if (-not (Test-PcsUserSid -Sid $Sid)) { return $false }
    $base = Open-PcsBaseKey -Hive 'HKLM'
    try {
        $sub = $base.OpenSubKey(('SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\' + $Sid), $false)
        if ($null -eq $sub) { return $false }
        $sub.Close()
        return $true
    } finally {
        $base.Close()
    }
}

function Get-PcsUserInfo {
    # Кто запустил скрипт и кто на самом деле вошёл в Windows. Это могут быть разные учётные записи:
    #  - обычный пользователь ввёл пароль другого администратора;
    #  - включена «Защита администратора» Windows 11: программа с правами администратора работает
    #    под скрытой служебной учётной записью со своим профилем и своим разделом реестра.
    # Личные настройки (HKCU) и приложения «у пользователя» должны достаться тому, кто вошёл в Windows.
    # Его узнаём по владельцу оболочки (explorer.exe) в нашем сеансе — это работает и при входе по RDP.
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $ownSid = $identity.User.Value

    $interactiveSid = ''
    try {
        $sessionId = [System.Diagnostics.Process]::GetCurrentProcess().SessionId
        $owners = New-Object System.Collections.ArrayList
        $shells = @(Get-CimInstance -ClassName Win32_Process -Filter ("Name='explorer.exe' AND SessionId={0}" -f $sessionId) -ErrorAction Stop)
        foreach ($shell in $shells) {
            # Это чтение, но у команды Invoke-CimMethod есть свои -WhatIf и -Confirm, и она унаследовала бы их
            # от скрипта: с -WhatIf владелец не определился бы, с -Confirm появился бы лишний вопрос.
            # Поэтому оба выключены явно.
            $owner = Invoke-CimMethod -InputObject $shell -MethodName GetOwnerSid -WhatIf:$false -Confirm:$false -ErrorAction Stop
            if ($null -ne $owner -and $owner.ReturnValue -eq 0 -and [string]$owner.Sid -ne '') {
                if (-not $owners.Contains([string]$owner.Sid)) { [void]$owners.Add([string]$owner.Sid) }
            }
        }
        if ($owners.Count -eq 1) {
            $interactiveSid = [string]$owners[0]
        } elseif ($owners.Count -gt 1) {
            # В сеансе несколько оболочек с разными владельцами (кто-то запустил Проводник от имени другой
            # учётной записи). Первый попавшийся не берём:
            #  1) если среди владельцев есть тот, кто сидит за консолью, — это он;
            #  2) иначе, если кроме запустившего скрипт владелец ровно один, — это он;
            #  3) иначе считаем, что узнать не удалось.
            $consoleSid = ''
            try {
                $consoleName = [string](Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop).UserName
                if ($consoleName -ne '') {
                    $consoleSid = (New-Object System.Security.Principal.NTAccount($consoleName)).Translate([System.Security.Principal.SecurityIdentifier]).Value
                }
            } catch {
                $consoleSid = ''
            }
            if ($consoleSid -ne '' -and $owners.Contains($consoleSid)) {
                $interactiveSid = $consoleSid
            } else {
                $others = @($owners | Where-Object { $_ -ne $ownSid })
                if ($others.Count -eq 1) { $interactiveSid = [string]$others[0] }
            }
        }
    } catch {
        $interactiveSid = ''
    }
    # Годится только SID обычной учётной записи: он пойдёт в путь реестра.
    if ($interactiveSid -ne '' -and -not (Test-PcsUserSid -Sid $interactiveSid)) { $interactiveSid = '' }

    $interactiveName = ''
    if ($interactiveSid -ne '') { $interactiveName = ConvertTo-PcsAccountName -Sid $interactiveSid }

    # Кому применяем личные настройки: вошедшему в Windows; если узнать его не удалось — запустившему.
    $targetSid = $ownSid
    $targetName = $identity.Name
    $differs = $false
    if ($interactiveSid -ne '' -and $interactiveSid -ne $ownSid) {
        $targetSid = $interactiveSid
        $targetName = $interactiveName
        $differs = $true
    }

    return [pscustomobject]@{
        Name             = $identity.Name
        Sid              = $ownSid
        InteractiveSid   = $interactiveSid
        InteractiveName  = $interactiveName
        InteractiveKnown = ($interactiveSid -ne '')
        TargetSid        = $targetSid
        TargetName       = $targetName
        TargetDiffers    = $differs
    }
}

function Write-PcsUserNotice {
    # Честно говорит, чьи личные настройки будут затронуты.
    param([Parameter(Mandatory = $true)]$User)

    if (-not $User.InteractiveKnown) {
        Write-Warning ('Не удалось узнать, кто вошёл в Windows (так бывает при удалённом запуске без рабочего стола). Личные настройки (раздел реестра HKCU) и приложения «у пользователя» будут относиться к учётной записи {0}, от имени которой запущен скрипт.' -f $User.Name)
    } elseif ($User.TargetDiffers) {
        Write-Host ('Скрипт запущен от имени {0}, а в Windows вошёл {1} (другой администратор или включена «Защита администратора»).' -f $User.Name, $User.TargetName) -ForegroundColor Yellow
        Write-Host ('Личные настройки (раздел реестра HKCU) и приложения «у пользователя» относятся к учётной записи {0} — скрипт работает с её разделом HKEY_USERS.' -f $User.TargetName) -ForegroundColor Yellow
    }
}

# ───────────────────────── Реестр ─────────────────────────

function Open-PcsBaseKey {
    param([Parameter(Mandatory = $true)][ValidateSet('HKLM', 'HKCU', 'HKU')][string]$Hive)

    $hiveId = [Microsoft.Win32.RegistryHive]::LocalMachine
    if ($Hive -eq 'HKCU') { $hiveId = [Microsoft.Win32.RegistryHive]::CurrentUser }
    if ($Hive -eq 'HKU') { $hiveId = [Microsoft.Win32.RegistryHive]::Users }
    return [Microsoft.Win32.RegistryKey]::OpenBaseKey($hiveId, [Microsoft.Win32.RegistryView]::Registry64)
}

function Resolve-PcsRegLocation {
    # Куда на самом деле идти за ключом.
    # HKLM — как есть. HKCU с указанным пользователем — в HKEY_USERS\<SID>: так настройка попадает
    # нужной учётной записи, даже когда скрипт запущен от имени другой.
    param(
        [Parameter(Mandatory = $true)][string]$Hive,
        [Parameter(Mandatory = $true)][string]$Key,
        [string]$UserSid = ''
    )

    if ($Hive -eq 'HKCU' -and $UserSid -ne '') {
        # Защита в глубину: в путь реестра попадает только SID обычной учётной записи.
        if (-not (Test-PcsUserSid -Sid $UserSid)) {
            throw "Идентификатор учётной записи «$UserSid» не похож на SID обычного пользователя — в её раздел реестра скрипт не пишет."
        }
        return [pscustomobject]@{ Root = 'HKU'; Path = ($UserSid + '\' + $Key); Prefix = ('HKU\' + $UserSid) }
    }
    if ($Hive -ne 'HKLM' -and $Hive -ne 'HKCU') { throw "Неизвестный раздел реестра: $Hive" }
    return [pscustomobject]@{ Root = $Hive; Path = $Key; Prefix = $Hive }
}

function Test-PcsUserHiveLoaded {
    # Загружен ли раздел реестра учётной записи (он загружен, пока пользователь в системе).
    param([Parameter(Mandatory = $true)][string]$Sid)

    $base = Open-PcsBaseKey -Hive 'HKU'
    try {
        $sub = $base.OpenSubKey($Sid, $false)
        if ($null -eq $sub) { return $false }
        $sub.Close()
        return $true
    } finally {
        $base.Close()
    }
}

function Get-PcsRegValue {
    # Читает параметр реестра и говорит, был ли ключ, был ли параметр, какого он типа.
    param(
        [Parameter(Mandatory = $true)][string]$Hive,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$Name,
        [string]$UserSid = ''
    )

    $result = [pscustomobject]@{ KeyExists = $false; Exists = $false; Kind = $null; Value = $null }
    $location = Resolve-PcsRegLocation -Hive $Hive -Key $Key -UserSid $UserSid
    $base = Open-PcsBaseKey -Hive $location.Root
    try {
        $sub = $base.OpenSubKey($location.Path, $false)
        if ($null -eq $sub) { return $result }
        try {
            $result.KeyExists = $true
            $names = @($sub.GetValueNames())
            if ($names -contains $Name) {
                $result.Exists = $true
                $kindName = [string]$sub.GetValueKind($Name)
                if (@('DWord', 'QWord', 'String', 'ExpandString', 'MultiString', 'Binary') -contains $kindName) {
                    $result.Kind = $kindName
                } else {
                    $result.Kind = 'Unknown'
                }
                # Переменные вида %SystemRoot% не раскрываем — иначе при откате запишем уже раскрытую строку.
                $result.Value = $sub.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            }
        } finally {
            $sub.Close()
        }
    } finally {
        $base.Close()
    }
    return $result
}

function Set-PcsRegValue {
    # Записывает параметр. Недостающие ключи по пути создаются.
    param(
        [Parameter(Mandatory = $true)][string]$Hive,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][ValidateSet('DWord', 'QWord', 'String', 'ExpandString', 'MultiString', 'Binary')][string]$Type,
        $Value,
        [string]$UserSid = ''
    )

    $kind = [Microsoft.Win32.RegistryValueKind]$Type
    $data = $null
    if ($Type -eq 'DWord') {
        # DWORD хранится как 32-битное число со знаком: значения больше 2147483647 переводим в отрицательные.
        $number = [int64]$Value
        if ($number -gt 2147483647) { $number = $number - 4294967296 }
        $data = [int32]$number
    } elseif ($Type -eq 'QWord') {
        $data = [int64]$Value
    } elseif ($Type -eq 'MultiString') {
        if ($null -eq $Value) { $data = [string[]]@() } else { $data = [string[]]@($Value) }
    } elseif ($Type -eq 'Binary') {
        if ($null -eq $Value) { $data = [byte[]]@() } else { $data = [byte[]]@($Value) }
    } else {
        $data = [string]$Value
    }

    $location = Resolve-PcsRegLocation -Hive $Hive -Key $Key -UserSid $UserSid
    if ($location.Root -eq 'HKU' -and -not (Test-PcsUserHiveLoaded -Sid $UserSid)) {
        throw "Раздел реестра учётной записи $UserSid не загружен (пользователь не в системе) — записать её личную настройку нельзя."
    }
    $base = Open-PcsBaseKey -Hive $location.Root
    try {
        $sub = $base.CreateSubKey($location.Path)
        if ($null -eq $sub) { throw "Не удалось открыть или создать ключ $($location.Prefix)\$Key" }
        try {
            $sub.SetValue($Name, $data, $kind)
        } finally {
            $sub.Close()
        }
    } finally {
        $base.Close()
    }
}

function Remove-PcsRegValue {
    # Удаляет параметр, если он есть. Ключ не трогает.
    param(
        [Parameter(Mandatory = $true)][string]$Hive,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$Name,
        [string]$UserSid = ''
    )

    $location = Resolve-PcsRegLocation -Hive $Hive -Key $Key -UserSid $UserSid
    $base = Open-PcsBaseKey -Hive $location.Root
    try {
        $sub = $base.OpenSubKey($location.Path, $true)
        if ($null -eq $sub) { return }
        try {
            $sub.DeleteValue($Name, $false)
        } finally {
            $sub.Close()
        }
    } finally {
        $base.Close()
    }
}

function Get-PcsMissingKeys {
    # Какие ключи по пути ещё не существуют (от ближнего к дальнему).
    # Имена возвращаются в том виде, в каком они хранятся в файле состояния:
    # HKLM\... или HKU\<SID>\... (для личного раздела пользователя).
    # Вызывать так: @(Get-PcsMissingKeys ...) — результат может быть пустым.
    param(
        [Parameter(Mandatory = $true)][string]$Hive,
        [Parameter(Mandatory = $true)][string]$Key,
        [string]$UserSid = ''
    )

    $missing = New-Object System.Collections.ArrayList
    $location = Resolve-PcsRegLocation -Hive $Hive -Key $Key -UserSid $UserSid
    $rootPart = ''
    if ($location.Root -eq 'HKU') { $rootPart = $UserSid + '\' }
    $base = Open-PcsBaseKey -Hive $location.Root
    try {
        $current = ''
        foreach ($part in $Key.Split('\')) {
            if ($part -eq '') { continue }
            if ($current -eq '') { $current = $part } else { $current = $current + '\' + $part }
            $sub = $base.OpenSubKey(($rootPart + $current), $false)
            if ($null -eq $sub) {
                [void]$missing.Add($location.Prefix + '\' + $current)
            } else {
                $sub.Close()
            }
        }
    } finally {
        $base.Close()
    }
    return $missing.ToArray()
}

function Split-PcsKeyPath {
    # Разбирает полное имя ключа из файла состояния: HKLM\..., HKCU\... или HKU\<SID>\...
    # Возвращает $null, если имя непонятное или SID не похож на SID обычной учётной записи.
    param([Parameter(Mandatory = $true)][string]$FullPath)

    $parts = @($FullPath.Split('\') | Where-Object { $_ -ne '' })
    if ($parts.Count -lt 2) { return $null }
    $root = $parts[0].ToUpperInvariant()
    if ($root -eq 'HKU') {
        if ($parts.Count -lt 3) { return $null }
        if (-not (Test-PcsUserSid -Sid $parts[1])) { return $null }
        return [pscustomobject]@{
            Root     = 'HKU'
            UserSid  = $parts[1]
            Relative = (($parts[2..($parts.Count - 1)]) -join '\')
            OpenPath = (($parts[1..($parts.Count - 1)]) -join '\')
        }
    }
    if ($root -ne 'HKLM' -and $root -ne 'HKCU') { return $null }
    $relative = (($parts[1..($parts.Count - 1)]) -join '\')
    return [pscustomobject]@{ Root = $root; UserSid = ''; Relative = $relative; OpenPath = $relative }
}

function Test-PcsKeyExists {
    # Есть ли такой ключ. Имя — в виде из файла состояния.
    param([Parameter(Mandatory = $true)][string]$FullPath)

    $path = Split-PcsKeyPath -FullPath $FullPath
    if ($null -eq $path) { return $false }
    $base = Open-PcsBaseKey -Hive $path.Root
    try {
        $sub = $base.OpenSubKey($path.OpenPath, $false)
        if ($null -eq $sub) { return $false }
        $sub.Close()
        return $true
    } finally {
        $base.Close()
    }
}

function Get-PcsDeletableRoots {
    # Ветки реестра, в которых скрипт удаляет созданные им пустые ключи. Список составлен по перечню
    # настроек (Privacy.Settings.psd1); пути — без куста, одинаково для HKLM и личного раздела.
    #  Below — удалять можно только ключи строго ГЛУБЖЕ названного (сам он есть в любой Windows);
    #  From  — удалять можно сам названный ключ и всё, что глубже (его в чистой Windows может не быть).
    # Всё остальное (например, SYSTEM\CurrentControlSet\..., ...\CurrentVersion\Explorer) не удаляется никогда.
    # Добавили в перечень настройку в новой ветке — допишите ветку сюда, иначе её пустой ключ после отката останется.
    return @{
        Below = @(
            'SOFTWARE\Policies\Microsoft',
            'SOFTWARE\Microsoft\Windows\CurrentVersion\Policies'
        )
        From  = @(
            'SOFTWARE\Microsoft\InputPersonalization',
            'SOFTWARE\Microsoft\Siuf',
            'SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
        )
    }
}

function Test-PcsKeyDeletable {
    # Можно ли удалять такой ключ (путь без куста). См. Get-PcsDeletableRoots.
    param([Parameter(Mandatory = $true)][string]$Relative)

    $roots = Get-PcsDeletableRoots
    $path = $Relative.Trim('\')
    foreach ($root in $roots.Below) {
        if ((Test-PcsPathUnder -Path $path -Root $root) -and -not $path.Equals($root.Trim('\'), [System.StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    foreach ($root in $roots.From) {
        if (Test-PcsPathUnder -Path $path -Root $root) { return $true }
    }
    return $false
}

function Remove-PcsEmptyKey {
    # Удаляет ключ, только если он совсем пустой (нет ни параметров, ни подключей)
    # и лежит в одной из веток, где скрипт удаляет ключи (см. Get-PcsDeletableRoots).
    # Имя — в виде из файла состояния: HKLM\..., HKCU\... или HKU\<SID>\...
    # Возвращает: Removed, Missing, NotEmpty или Refused.
    param([Parameter(Mandatory = $true)][string]$FullPath)

    $path = Split-PcsKeyPath -FullPath $FullPath
    if ($null -eq $path) { return 'Refused' }
    if (-not (Test-PcsKeyDeletable -Relative $path.Relative)) { return 'Refused' }

    $base = Open-PcsBaseKey -Hive $path.Root
    try {
        $sub = $base.OpenSubKey($path.OpenPath, $false)
        if ($null -eq $sub) { return 'Missing' }
        $isEmpty = ($sub.ValueCount -eq 0 -and $sub.SubKeyCount -eq 0)
        $sub.Close()
        if (-not $isEmpty) { return 'NotEmpty' }
        $base.DeleteSubKey($path.OpenPath, $false)
        return 'Removed'
    } finally {
        $base.Close()
    }
}

function Test-PcsValueEqual {
    # Сравнивает два значения реестра одного типа.
    param([string]$Kind, $A, $B)

    if ($null -eq $A -and $null -eq $B) { return $true }
    if ($Kind -eq 'MultiString') { return ((@($A) -join "`n") -ceq (@($B) -join "`n")) }
    if ($Kind -eq 'Binary') { return ((@($A) -join ',') -eq (@($B) -join ',')) }
    if ($null -eq $A -or $null -eq $B) { return $false }
    if ($Kind -eq 'DWord') {
        # -1 и 4294967295 — одно и то же DWORD-значение.
        return (([int64]$A -band 4294967295) -eq ([int64]$B -band 4294967295))
    }
    if ($Kind -eq 'QWord') { return ([int64]$A -eq [int64]$B) }
    return ([string]$A -ceq [string]$B)
}

function Format-PcsValue {
    # Значение для показа человеку.
    param([bool]$Exists, [string]$Kind, $Value)

    if (-not $Exists) { return 'нет' }
    if ($Kind -eq 'MultiString' -or $Kind -eq 'Binary') { return ('{0}: {1}' -f $Kind, (@($Value) -join ' ')) }
    return [string]$Value
}

function ConvertTo-PcsStorableValue {
    # Готовит прежнее значение к записи в JSON (массивы — в простой вид).
    # Результат может быть массивом: вызывать через @(...) только для MultiString и Binary.
    param([string]$Kind, $Value)

    if ($Kind -eq 'MultiString') { return [string[]]@($Value) }
    if ($Kind -eq 'Binary') { return [int[]]@($Value) }
    return $Value
}

# ───────────────────────── Задачи планировщика ─────────────────────────

function Get-PcsTask {
    # Возвращает задачу или $null, если такой нет.
    param(
        [Parameter(Mandatory = $true)][string]$TaskPath,
        [Parameter(Mandatory = $true)][string]$TaskName
    )

    $found = @(Get-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction SilentlyContinue)
    if ($found.Count -eq 0) { return $null }
    return $found[0]
}

# ───────────────────────── Файл состояния ─────────────────────────
#
# В файле состояния лежит то, что было ДО изменений: по одной записи на настройку.
# Запись создаётся один раз и больше не перезаписывается — поэтому повторный запуск
# Set-Privacy не затирает «как было» значениями, которые сам же и поставил.

function Get-PcsMachineGuid {
    # Постоянный идентификатор установленной Windows. В отличие от имени компьютера,
    # не меняется при переименовании. Пустая строка — узнать не удалось.
    try {
        return [string](Get-PcsRegValue -Hive 'HKLM' -Key 'SOFTWARE\Microsoft\Cryptography' -Name 'MachineGuid').Value
    } catch {
        return ''
    }
}

function Test-PcsStateItemShape {
    # Проверяет, что запись из файла состояния целая. Возвращает '' или описание беды.
    param($Item)

    if ($Item -isnot [System.Management.Automation.PSCustomObject]) { return 'запись не является объектом' }
    $id = [string]$Item.Id
    if ($id -eq '') { return 'у записи нет поля Id' }
    $kind = [string]$Item.Kind
    $valueTypes = @('DWord', 'QWord', 'String', 'ExpandString', 'MultiString', 'Binary')
    if ($kind -eq 'Registry') {
        if (@('HKLM', 'HKCU') -notcontains [string]$Item.Hive) { return "у записи $id неверный раздел реестра" }
        if ([string]$Item.Key -eq '' -or [string]$Item.Name -eq '') { return "у записи $id нет ключа или имени параметра" }
        # Без этого поля откат не знает, удалять параметр или возвращать значение, — гадать нельзя.
        if ($Item.Existed -isnot [bool]) { return "у записи $id нет поля Existed (был ли параметр раньше)" }
        if ($Item.Existed -and $valueTypes -notcontains [string]$Item.PrevType) { return "у записи $id нет прежнего типа параметра" }
        # Что ставил скрипт, записывается всегда. Без этого откат не отличит «своё» значение от чужого.
        if ($valueTypes -notcontains [string]$Item.NewType) { return "у записи $id нет сведений о том, что ставил скрипт (NewType)" }
        # Личная настройка обязана называть учётную запись, и только обычную: SID идёт в путь реестра.
        if ([string]$Item.Hive -eq 'HKCU' -and -not (Test-PcsUserSid -Sid ([string]$Item.UserSid))) {
            return "у записи $id нет или неверен идентификатор учётной записи (UserSid)"
        }
    } elseif ($kind -eq 'Task') {
        if ([string]$Item.TaskPath -eq '' -or [string]$Item.TaskName -eq '') { return "у записи $id нет имени задачи" }
    } elseif ($kind -eq 'Service') {
        if ([string]$Item.ServiceName -eq '') { return "у записи $id нет имени службы" }
    } elseif ($kind -eq 'PowerScheme') {
        if ([string]$Item.PrevGuid -eq '') { return "у записи $id нет прежней схемы питания" }
    } elseif ($kind -eq 'Hibernation') {
        if ($Item.PrevEnabled -isnot [bool]) { return "у записи $id нет сведений, была ли включена гибернация" }
    } else {
        return "у записи $id неизвестный вид «$kind»"
    }
    return ''
}

function Read-PcsState {
    param([Parameter(Mandatory = $true)][string]$Path)

    $machineGuid = Get-PcsMachineGuid
    $state = @{
        SchemaVersion = 2
        ComputerName  = $env:COMPUTERNAME
        MachineGuid   = $machineGuid
        Created       = (Get-Date).ToString('s')
        Updated       = $null
        CreatedKeys   = (New-Object System.Collections.ArrayList)
        Items         = (New-Object System.Collections.ArrayList)
        RemovedApps   = (New-Object System.Collections.ArrayList)
        FileExists    = $false
    }
    if (-not (Test-Path -LiteralPath $Path)) { return $state }

    $text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    if ([string]::IsNullOrWhiteSpace($text)) {
        throw "Файл состояния пуст: $Path. Не продолжаю, чтобы не потерять сведения для отката. Посмотрите соседний файл .bak."
    }
    $loaded = $null
    try {
        $loaded = $text | ConvertFrom-Json
    } catch {
        throw "Файл состояния не читается как JSON: $Path. Не продолжаю, чтобы не затереть его. Ошибка: $($_.Exception.Message)"
    }
    if ($null -eq $loaded) {
        throw "Файл состояния не содержит данных: $Path."
    }
    # Файл должен быть именно нашим: объект с номером формата и списком записей.
    # Любой другой правильный JSON ('{}', '[]', число) за «пустое состояние» не принимаем —
    # иначе следующая запись затёрла бы то, что в нём было.
    $broken = "Файл состояния не похож на файл этих скриптов: $Path. Не продолжаю, чтобы не затереть его. Посмотрите соседний файл .bak."
    if ($loaded -isnot [System.Management.Automation.PSCustomObject]) { throw $broken }
    if ($null -eq $loaded.PSObject.Properties['SchemaVersion'] -or $null -eq $loaded.PSObject.Properties['Items']) { throw $broken }
    if ([string]$loaded.SchemaVersion -ne '2') {
        throw "Файл состояния записан в другом формате (версия $($loaded.SchemaVersion), эти скрипты понимают только версию 2): $Path. Откатить его этой версией скриптов нельзя — возьмите ту версию скриптов, которой он создан."
    }

    # Тот же ли это компьютер. Сверяем постоянный идентификатор Windows, а не имя:
    # иначе после переименования ПК откат отказался бы работать.
    $loadedGuid = [string]$loaded.MachineGuid
    if ($loadedGuid -ne '' -and $machineGuid -ne '') {
        if ($loadedGuid -ne $machineGuid) {
            throw "Файл состояния снят с другого компьютера или другой установки Windows ($($loaded.ComputerName)). Прежние значения чужого ПК сюда записывать нельзя. Уберите файл $Path или укажите другой через -StatePath."
        }
    } elseif ($loaded.ComputerName -and ($loaded.ComputerName -ne $env:COMPUTERNAME)) {
        throw "Файл состояния снят с другого компьютера ($($loaded.ComputerName)), а этот называется $($env:COMPUTERNAME). Прежние значения чужого ПК сюда записывать нельзя. Уберите файл $Path или укажите другой через -StatePath."
    }

    $state.FileExists = $true
    if ($loaded.Created) { $state.Created = [string]$loaded.Created }
    foreach ($key in @($loaded.CreatedKeys)) {
        if ($null -eq $key -or [string]$key -eq '') { continue }
        # Имя ключа должно разбираться: HKLM\... или HKU\<SID обычной учётной записи>\...
        $parsedKey = Split-PcsKeyPath -FullPath ([string]$key)
        if ($null -eq $parsedKey -or $parsedKey.Root -eq 'HKCU') {
            throw "Файл состояния повреждён: непонятное имя ключа «$key» в списке созданных ключей. Файл: $Path. Не продолжаю, чтобы откат не сделал лишнего. Посмотрите соседний файл .bak."
        }
        [void]$state.CreatedKeys.Add([string]$key)
    }
    foreach ($item in @($loaded.Items)) {
        if ($null -eq $item) { continue }
        $problem = Test-PcsStateItemShape -Item $item
        if ($problem -ne '') {
            throw "Файл состояния повреждён: $problem. Файл: $Path. Не продолжаю, чтобы откат не сделал лишнего. Посмотрите соседний файл .bak."
        }
        [void]$state.Items.Add($item)
    }
    foreach ($app in @($loaded.RemovedApps)) {
        if ($null -ne $app) { [void]$state.RemovedApps.Add($app) }
    }
    return $state
}

function Save-PcsState {
    # Пишет файл состояния: сначала во временный файл, потом подменяет им основной.
    # Прошлая версия остаётся рядом с расширением .bak.
    param(
        [Parameter(Mandatory = $true)]$State,
        [Parameter(Mandatory = $true)][string]$Path
    )

    $State.Updated = (Get-Date).ToString('s')
    $out = [pscustomobject][ordered]@{
        SchemaVersion = $State.SchemaVersion
        ComputerName  = $State.ComputerName
        MachineGuid   = $State.MachineGuid
        Created       = $State.Created
        Updated       = $State.Updated
        CreatedKeys   = @($State.CreatedKeys)
        Items         = @($State.Items)
        RemovedApps   = @($State.RemovedApps)
    }
    $json = ConvertTo-Json -InputObject $out -Depth 8
    $encoding = New-Object System.Text.UTF8Encoding($true)
    $temp = $Path + '.tmp'
    $bytes = [byte[]]($encoding.GetPreamble() + $encoding.GetBytes($json))
    # Файл на мгновение может занять антивирус или индексатор — поэтому несколько попыток.
    $attempts = 5
    for ($attempt = 1; $attempt -le $attempts; $attempt++) {
        try {
            # Пишем с принудительным сбросом на диск: после этого содержимое переживёт и отключение питания.
            $stream = New-Object System.IO.FileStream($temp, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
            try {
                $stream.Write($bytes, 0, $bytes.Length)
                $stream.Flush($true)
            } finally {
                $stream.Dispose()
            }
            if (Test-Path -LiteralPath $Path) {
                [System.IO.File]::Replace($temp, $Path, ($Path + '.bak'))
            } else {
                [System.IO.File]::Move($temp, $Path)
            }
            break
        } catch {
            if ($attempt -ge $attempts) { throw }
            Start-Sleep -Milliseconds 300
        }
    }
    $State.FileExists = $true
}

function Get-PcsPlace {
    # «Место» настройки или записи состояния одной строкой — чтобы сравнивать их между собой.
    # Годится и для записи перечня настроек, и для записи из файла состояния.
    param([Parameter(Mandatory = $true)]$Object)

    $kind = [string]$Object.Kind
    $place = $kind
    if ($kind -eq 'Registry') {
        $place = 'REG|{0}|{1}|{2}' -f [string]$Object.Hive, ([string]$Object.Key).Trim('\'), [string]$Object.Name
    } elseif ($kind -eq 'Task') {
        $place = 'TASK|{0}|{1}' -f [string]$Object.TaskPath, [string]$Object.TaskName
    } elseif ($kind -eq 'Service') {
        $place = 'SVC|{0}' -f [string]$Object.ServiceName
    }
    return $place.ToLowerInvariant()
}

function Find-PcsStateItem {
    # Ищет запись «как было» по имени настройки.
    #  - Place: место, которое настройка занимает сейчас. Если в перечне у той же настройки поменяли
    #    ключ или имя параметра, старая запись «не та»: для нового места нужна своя, а старая остаётся
    #    и откатывается как раньше.
    #  - UserSid: для параметров из личного раздела (HKCU) запись у каждого пользователя своя.
    param(
        [Parameter(Mandatory = $true)]$State,
        [Parameter(Mandatory = $true)][string]$Id,
        [string]$Place = '',
        [string]$UserSid = ''
    )

    foreach ($item in $State.Items) {
        if ($item.Id -ne $Id) { continue }
        if ($Place -ne '' -and (Get-PcsPlace -Object $item) -ne $Place) { continue }
        if ($UserSid -ne '' -and [string]$item.Hive -eq 'HKCU' -and [string]$item.UserSid -ne '' -and [string]$item.UserSid -ne $UserSid) { continue }
        return $item
    }
    return $null
}

function Add-PcsStateRecord {
    # Добавляет в состояние запись «как было» (и ключи реестра, которых ещё нет) и сразу сохраняет файл.
    # Если файл сохранить не удалось — убирает добавленное из памяти и сообщает об ошибке:
    # вызывающий код в этом случае настройку не меняет.
    param(
        [Parameter(Mandatory = $true)]$Context,
        $Item = $null,
        [string[]]$NewKeys = @()
    )

    $keysAdded = New-Object System.Collections.ArrayList
    # Какие ключи добавлены этим вызовом — вызывающему коду это нужно, если запись в реестр потом не удастся.
    $Context.LastAddedKeys = $keysAdded
    if ($null -ne $Item) { [void]$Context.State.Items.Add($Item) }
    foreach ($key in @($NewKeys)) {
        if ($null -eq $key -or $key -eq '') { continue }
        if (-not $Context.State.CreatedKeys.Contains($key)) {
            [void]$Context.State.CreatedKeys.Add($key)
            [void]$keysAdded.Add($key)
        }
    }
    if ($null -eq $Item -and $keysAdded.Count -eq 0) { return }

    try {
        Save-PcsState -State $Context.State -Path $Context.StatePath
    } catch {
        if ($null -ne $Item) { $Context.State.Items.Remove($Item) }
        foreach ($key in $keysAdded) { $Context.State.CreatedKeys.Remove($key) }
        $Context.LastAddedKeys = (New-Object System.Collections.ArrayList)
        throw ('Не удалось сохранить файл состояния, поэтому настройка не менялась. Причина: ' + $_.Exception.Message)
    }
}

function Remove-PcsStateRecord {
    # Убирает из состояния именно эту запись и сохраняет файл.
    # Нужна, когда «как было» уже сохранили, а само изменение не удалось.
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)]$Item)

    $Context.State.Items.Remove($Item)
    try {
        Save-PcsState -State $Context.State -Path $Context.StatePath
    } catch {
        Write-Warning ('Не удалось обновить файл состояния: ' + $_.Exception.Message + ' В нём осталась лишняя запись об изменении, которого не было; откат на ней скажет «уже так».')
    }
}

# ───────────────────────── Ход работы и вывод ─────────────────────────

function New-PcsContext {
    # Общий «рабочий стол» одного запуска: кто вызывает, куда писать состояние, что уже сделано.
    param(
        [Parameter(Mandatory = $true)]$Cmdlet,
        [Parameter(Mandatory = $true)][string]$StatePath,
        [Parameter(Mandatory = $true)][string]$ScriptName,
        [bool]$SkipRestorePoint = $false
    )

    return @{
        Cmdlet           = $Cmdlet
        StatePath        = $StatePath
        ScriptName       = $ScriptName
        State            = $null
        Windows          = $null
        User             = $null
        Results          = (New-Object System.Collections.ArrayList)
        LastAddedKeys    = (New-Object System.Collections.ArrayList)
        RestorePointDone = $SkipRestorePoint
        RestorePointNote = ''
    }
}

function Get-PcsSettingTarget {
    # Короткое «где это лежит» для вывода на экран.
    param([Parameter(Mandatory = $true)]$Setting)

    if ($Setting.Kind -eq 'Registry') { return ('{0}\{1}\{2}' -f $Setting.Hive, $Setting.Key, $Setting.Name) }
    if ($Setting.Kind -eq 'Task') { return ('Задача {0}{1}' -f $Setting.TaskPath, $Setting.TaskName) }
    if ($Setting.Kind -eq 'Service') { return ('Служба {0}' -f $Setting.ServiceName) }
    return [string]$Setting.Id
}

function Add-PcsResult {
    # Записывает итог по одной настройке и сразу печатает строку.
    param(
        [Parameter(Mandatory = $true)]$Context,
        [string]$Id = '',
        [string]$Group = '',
        [string]$Title = '',
        [string]$Target = '',
        [Parameter(Mandatory = $true)][string]$Result,
        [string]$Detail = ''
    )

    $tag = '[?]'
    $color = 'Gray'
    if ($Result -eq 'Changed')         { $tag = '[изменено]';   $color = 'Green' }
    elseif ($Result -eq 'Restored')    { $tag = '[возвращено]'; $color = 'Green' }
    elseif ($Result -eq 'AlreadySet')  { $tag = '[уже так]';    $color = 'DarkGray' }
    elseif ($Result -eq 'WouldChange') { $tag = '[было бы]';    $color = 'Cyan' }
    elseif ($Result -eq 'Skipped')     { $tag = '[пропуск]';    $color = 'Yellow' }
    elseif ($Result -eq 'NotFound')    { $tag = '[нет на ПК]';  $color = 'DarkYellow' }
    elseif ($Result -eq 'Manual')      { $tag = '[руками]';     $color = 'Magenta' }
    elseif ($Result -eq 'Info')        { $tag = '[сведения]';   $color = 'Gray' }
    elseif ($Result -eq 'Failed')      { $tag = '[ОШИБКА]';     $color = 'Red' }

    $line = '{0,-13} {1}' -f $tag, $Title
    if ($Target -ne '') { $line = $line + '  <' + $Target + '>' }
    if ($Detail -ne '') { $line = $line + '  — ' + $Detail }
    Write-Host $line -ForegroundColor $color

    [void]$Context.Results.Add([pscustomobject]@{
        Id     = $Id
        Group  = $Group
        Title  = $Title
        Target = $Target
        Result = $Result
        Detail = $Detail
    })
}

function Write-PcsSummary {
    # Итог запуска: сколько изменено, сколько пропущено, были ли ошибки.
    param([Parameter(Mandatory = $true)]$Context)

    $names = [ordered]@{
        Changed     = 'изменено'
        Restored    = 'возвращено'
        AlreadySet  = 'уже было как нужно'
        WouldChange = 'было бы изменено (режим -WhatIf или отказ на вопрос)'
        Skipped     = 'пропущено'
        NotFound    = 'нет на этом ПК'
        Manual      = 'нужно сделать руками'
        Failed      = 'ОШИБОК'
    }

    Write-Host ''
    Write-Host '──────── Итог ────────'
    foreach ($code in $names.Keys) {
        $count = @($Context.Results | Where-Object { $_.Result -eq $code }).Count
        if ($count -gt 0) { Write-Host ('{0,4}  {1}' -f $count, $names[$code]) }
    }

    $failed = @($Context.Results | Where-Object { $_.Result -eq 'Failed' })
    if ($failed.Count -gt 0) {
        Write-Host ''
        Write-Host 'Не получилось:' -ForegroundColor Red
        foreach ($row in $failed) {
            Write-Host ('  {0}: {1}' -f $row.Title, $row.Detail) -ForegroundColor Red
        }
    }

    if ($Context.RestorePointNote -ne '') {
        Write-Host ''
        Write-Host ('Точка восстановления: ' + $Context.RestorePointNote)
    }
    Write-Host ''
    if ($null -ne $Context.State -and $Context.State.FileExists) {
        Write-Host ('Прежние значения сохранены в файле: ' + $Context.StatePath)
        Write-Host 'Вернуть всё как было: .\Undo-Privacy.ps1'
    } else {
        Write-Host 'Файл состояния не создавался (изменений не было).'
    }
}

# ───────────────────────── Точка восстановления ─────────────────────────

function Get-PcsLastRestorePointNumber {
    # Номер самой свежей точки восстановления; 0 — точек нет; -1 — узнать не удалось.
    try {
        $max = 0
        foreach ($point in @(Get-ComputerRestorePoint -ErrorAction Stop)) {
            if ($null -ne $point -and [int64]$point.SequenceNumber -gt $max) { $max = [int64]$point.SequenceNumber }
        }
        return $max
    } catch {
        return -1
    }
}

function Invoke-PcsRestorePoint {
    # Один раз за запуск пробует создать точку восстановления перед первым изменением.
    # Не получилось — честно пишет почему и идёт дальше: скрипт из-за этого не падает.
    #
    # Что нужно знать (по документации Microsoft):
    #  - защита системы на диске может быть выключена, тогда точку создать нельзя;
    #  - Windows не создаёт вторую точку, если предыдущая сделана меньше 24 часов назад,
    #    причём Checkpoint-Computer в этом случае ошибку не выдаёт — только предупреждение.
    # Поэтому успех проверяем по факту: появилась ли новая точка.
    param([Parameter(Mandatory = $true)]$Context)

    if ($Context.RestorePointDone) { return }
    $Context.RestorePointDone = $true

    Write-Host 'Пробую создать точку восстановления (это может занять до минуты)...'
    $description = 'Win11Quiet: до ' + $Context.ScriptName
    $before = Get-PcsLastRestorePointNumber
    $warnings = $null
    try {
        Checkpoint-Computer -Description $description -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop -WarningAction SilentlyContinue -WarningVariable warnings
    } catch {
        $Context.RestorePointNote = 'НЕ создана. Причина: ' + $_.Exception.Message + ' Чаще всего это значит, что защита системы на диске C: выключена (включить: Параметры > Система > О системе > Защита системы, или команда Enable-ComputerRestore -Drive "C:\" в PowerShell 5.1 от администратора). Откат настроек через Undo-Privacy.ps1 от точки восстановления не зависит.'
        Write-Warning $Context.RestorePointNote
        return
    }
    $after = Get-PcsLastRestorePointNumber

    $warningText = ''
    if ($null -ne $warnings -and @($warnings).Count -gt 0) { $warningText = (@($warnings) | ForEach-Object { [string]$_ }) -join ' ' }

    if ($before -ge 0 -and $after -gt $before) {
        $Context.RestorePointNote = 'создана («' + $description + '»).'
        Write-Host ('Точка восстановления ' + $Context.RestorePointNote) -ForegroundColor Green
    } elseif ($before -lt 0 -or $after -lt 0) {
        $Context.RestorePointNote = 'команда выполнилась без ошибки, но проверить, появилась ли точка, не удалось. ' + $warningText
        Write-Warning ('Точка восстановления: ' + $Context.RestorePointNote)
    } else {
        $Context.RestorePointNote = 'НЕ создана: новая точка не появилась. Скорее всего, предыдущая сделана меньше 24 часов назад — Windows не создаёт точки чаще. ' + $warningText + ' Откат настроек через Undo-Privacy.ps1 от точки восстановления не зависит.'
        Write-Warning ('Точка восстановления ' + $Context.RestorePointNote)
    }
}

# ───────────────────────── Применение одной настройки ─────────────────────────

function Set-PcsRegistrySetting {
    # Параметр реестра: прочитать → сохранить прежнее → записать → проверить.
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)]$Setting)

    # Личные настройки (HKCU) относятся к тому, кто вошёл в Windows, — идём в его раздел HKEY_USERS.
    $userSid = ''
    if ($Setting.Hive -eq 'HKCU') { $userSid = [string]$Context.User.TargetSid }

    $target = Get-PcsSettingTarget -Setting $Setting
    if ($userSid -ne '' -and $Context.User.TargetDiffers) { $target = $target + ' [' + $Context.User.TargetName + ']' }

    if ($Setting.Hive -eq 'HKCU' -and -not (Test-PcsUserSid -Sid $userSid)) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Skipped' -Detail 'личную настройку применить некому: не удалось узнать, кто вошёл в Windows, а скрипт запущен под служебной учётной записью'
        return
    }
    if ($userSid -ne '' -and -not (Test-PcsUserHiveLoaded -Sid $userSid)) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Skipped' -Detail 'раздел реестра этой учётной записи не загружен (пользователь не в системе); войдите под ней и запустите скрипт снова'
        return
    }

    $current = Get-PcsRegValue -Hive $Setting.Hive -Key $Setting.Key -Name $Setting.Name -UserSid $userSid

    if ($current.Exists -and $current.Kind -eq 'Unknown') {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Skipped' -Detail 'у параметра необычный тип, такой не трогаю'
        return
    }
    if ($current.Exists -and $current.Kind -eq $Setting.Type -and (Test-PcsValueEqual -Kind $Setting.Type -A $current.Value -B $Setting.Value)) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'AlreadySet'
        return
    }

    $was = Format-PcsValue -Exists $current.Exists -Kind ([string]$current.Kind) -Value $current.Value
    $action = 'Записать {0} = {1} (сейчас: {2})' -f $Setting.Type, $Setting.Value, $was
    if (-not $Context.Cmdlet.ShouldProcess($target, $action)) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'WouldChange' -Detail ('стало бы {0}, сейчас: {1}' -f $Setting.Value, $was)
        return
    }

    Invoke-PcsRestorePoint -Context $Context

    # Сначала сохраняем «как было» — и только потом меняем.
    # Запись ищем по имени настройки И по её месту: если в перечне у настройки поменяли ключ или имя
    # параметра, для нового места заводится своя запись, а старая остаётся для отката старого места.
    $item = $null
    $existing = Find-PcsStateItem -State $Context.State -Id $Setting.Id -Place (Get-PcsPlace -Object $Setting) -UserSid $userSid
    if ($null -eq $existing) {
        $previousType = $null
        $previousValue = $null
        if ($current.Exists) {
            $previousType = $current.Kind
            if ($current.Kind -eq 'MultiString' -or $current.Kind -eq 'Binary') {
                $previousValue = @(ConvertTo-PcsStorableValue -Kind $current.Kind -Value $current.Value)
            } else {
                $previousValue = $current.Value
            }
        }
        $savedSid = $null
        if ($userSid -ne '') { $savedSid = $userSid }

        $item = [pscustomobject][ordered]@{
            Id        = $Setting.Id
            Kind      = 'Registry'
            Hive      = $Setting.Hive
            Key       = $Setting.Key
            Name      = $Setting.Name
            Existed   = [bool]$current.Exists
            PrevType  = $previousType
            PrevValue = $previousValue
            NewType   = $Setting.Type
            NewValue  = $Setting.Value
            UserSid   = $savedSid
            Script    = $Context.ScriptName
            SavedAt   = (Get-Date).ToString('s')
        }
    }
    # Запоминаем ключи, которых ещё нет: при откате их можно будет убрать, если останутся пустыми.
    # Ключи из личного раздела записываются с идентификатором пользователя (HKU\<SID>\...).
    $newKeys = @(Get-PcsMissingKeys -Hive $Setting.Hive -Key $Setting.Key -UserSid $userSid)
    Add-PcsStateRecord -Context $Context -Item $item -NewKeys $newKeys
    $addedKeys = @($Context.LastAddedKeys)

    $oldNewType = $null
    $oldNewValue = $null
    if ($null -ne $existing) {
        # Запись «как было» уже есть и остаётся прежней. Обновляем в ней только то, что скрипт ставит сейчас:
        # если значение в перечне настроек поменяли, откат должен узнавать именно его как «своё».
        $oldNewType = $existing.NewType
        $oldNewValue = $existing.NewValue
        $existing | Add-Member -NotePropertyName 'NewType' -NotePropertyValue $Setting.Type -Force
        $existing | Add-Member -NotePropertyName 'NewValue' -NotePropertyValue $Setting.Value -Force
        try {
            Save-PcsState -State $Context.State -Path $Context.StatePath
        } catch {
            $existing | Add-Member -NotePropertyName 'NewType' -NotePropertyValue $oldNewType -Force
            $existing | Add-Member -NotePropertyName 'NewValue' -NotePropertyValue $oldNewValue -Force
            throw ('Не удалось сохранить файл состояния, поэтому настройка не менялась. Причина: ' + $_.Exception.Message)
        }
    }

    try {
        Set-PcsRegValue -Hive $Setting.Hive -Key $Setting.Key -Name $Setting.Name -Type $Setting.Type -Value $Setting.Value -UserSid $userSid
    } catch {
        # Запись не удалась — значит, и откатывать нечего. Возвращаем файл состояния к тому, что было:
        #  - убираем только что добавленную запись;
        #  - в уже существовавшей записи возвращаем прежнее «что ставил скрипт»;
        #  - из списка созданных ключей убираем те, что так и не появились.
        if ($null -ne $item) { $Context.State.Items.Remove($item) }
        if ($null -ne $existing) {
            $existing | Add-Member -NotePropertyName 'NewType' -NotePropertyValue $oldNewType -Force
            $existing | Add-Member -NotePropertyName 'NewValue' -NotePropertyValue $oldNewValue -Force
        }
        foreach ($addedKey in $addedKeys) {
            if (-not (Test-PcsKeyExists -FullPath $addedKey)) { $Context.State.CreatedKeys.Remove($addedKey) }
        }
        try {
            Save-PcsState -State $Context.State -Path $Context.StatePath
        } catch {
            Write-Warning ('Не удалось обновить файл состояния: ' + $_.Exception.Message + ' В нём осталась запись об изменении, которого не было; откат на ней скажет «уже так».')
        }
        throw
    }

    $check = Get-PcsRegValue -Hive $Setting.Hive -Key $Setting.Key -Name $Setting.Name -UserSid $userSid
    if ($check.Exists -and $check.Kind -eq $Setting.Type -and (Test-PcsValueEqual -Kind $Setting.Type -A $check.Value -B $Setting.Value)) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Changed' -Detail ('было: {0}, стало: {1}' -f $was, $Setting.Value)
    } else {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Failed' -Detail 'после записи значение не совпало с ожидаемым'
    }
}

function Disable-PcsTaskSetting {
    # Задача планировщика: запомнить состояние → отключить → проверить.
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)]$Setting)

    $target = Get-PcsSettingTarget -Setting $Setting
    $task = Get-PcsTask -TaskPath $Setting.TaskPath -TaskName $Setting.TaskName
    if ($null -eq $task) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'NotFound' -Detail 'такой задачи в этой версии Windows нет'
        return
    }
    $taskState = [string]$task.State
    if ($taskState -eq 'Disabled') {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'AlreadySet'
        return
    }
    if (-not $Context.Cmdlet.ShouldProcess($target, ('Отключить задачу планировщика (сейчас: {0})' -f $taskState))) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'WouldChange' -Detail ('была бы отключена, сейчас: {0}' -f $taskState)
        return
    }

    Invoke-PcsRestorePoint -Context $Context

    $item = $null
    if ($null -eq (Find-PcsStateItem -State $Context.State -Id $Setting.Id -Place (Get-PcsPlace -Object $Setting))) {
        $item = [pscustomobject][ordered]@{
            Id        = $Setting.Id
            Kind      = 'Task'
            TaskPath  = $Setting.TaskPath
            TaskName  = $Setting.TaskName
            PrevState = $taskState
            Script    = $Context.ScriptName
            SavedAt   = (Get-Date).ToString('s')
        }
        Add-PcsStateRecord -Context $Context -Item $item
    }

    try {
        Disable-ScheduledTask -TaskPath $Setting.TaskPath -TaskName $Setting.TaskName -ErrorAction Stop | Out-Null
    } catch {
        if ($null -ne $item) { Remove-PcsStateRecord -Context $Context -Item $item }
        throw
    }

    $check = Get-PcsTask -TaskPath $Setting.TaskPath -TaskName $Setting.TaskName
    if ($null -ne $check -and [string]$check.State -eq 'Disabled') {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Changed' -Detail ('было: {0}, стало: Disabled' -f $taskState)
    } else {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Failed' -Detail 'команда прошла, но задача не стала отключённой (Windows защищает некоторые задачи)'
    }
}

function Disable-PcsServiceSetting {
    # Служба: запомнить тип запуска и состояние → остановить → отключить.
    param([Parameter(Mandatory = $true)]$Context, [Parameter(Mandatory = $true)]$Setting)

    $target = Get-PcsSettingTarget -Setting $Setting
    $service = Get-Service -Name $Setting.ServiceName -ErrorAction SilentlyContinue
    if ($null -eq $service) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'NotFound' -Detail 'такой службы нет'
        return
    }
    $startType = [string]$service.StartType
    $status = [string]$service.Status
    if ($startType -eq 'Disabled' -and $status -eq 'Stopped') {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'AlreadySet'
        return
    }
    if (-not $Context.Cmdlet.ShouldProcess($target, ('Остановить службу и запретить запуск (сейчас: {0}, {1})' -f $startType, $status))) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'WouldChange' -Detail ('была бы остановлена и отключена, сейчас: {0}, {1}' -f $startType, $status)
        return
    }

    Invoke-PcsRestorePoint -Context $Context

    $item = $null
    if ($null -eq (Find-PcsStateItem -State $Context.State -Id $Setting.Id -Place (Get-PcsPlace -Object $Setting))) {
        # «Автоматически (отложенный запуск)» в PowerShell 5.1 виден только через реестр.
        $delayed = Get-PcsRegValue -Hive 'HKLM' -Key ('SYSTEM\CurrentControlSet\Services\' + $Setting.ServiceName) -Name 'DelayedAutostart'
        $wasDelayed = $false
        if ($delayed.Exists -and (Test-PcsValueEqual -Kind 'DWord' -A $delayed.Value -B 1)) { $wasDelayed = $true }

        $item = [pscustomobject][ordered]@{
            Id            = $Setting.Id
            Kind          = 'Service'
            ServiceName   = $Setting.ServiceName
            PrevStartType = $startType
            PrevStatus    = $status
            PrevDelayed   = $wasDelayed
            Script        = $Context.ScriptName
            SavedAt       = (Get-Date).ToString('s')
        }
        Add-PcsStateRecord -Context $Context -Item $item
    }

    $changedSomething = $false
    try {
        if ($status -ne 'Stopped') {
            # -Confirm:$false: согласие уже получено выше, второй раз спрашивать незачем.
            Stop-Service -Name $Setting.ServiceName -Force -Confirm:$false -ErrorAction Stop
            $changedSomething = $true
        }
        Set-Service -Name $Setting.ServiceName -StartupType Disabled -Confirm:$false -ErrorAction Stop
        $changedSomething = $true
    } catch {
        # Если не изменилось вообще ничего — запись об откате не нужна.
        if ($null -ne $item -and -not $changedSomething) { Remove-PcsStateRecord -Context $Context -Item $item }
        throw
    }

    $check = Get-Service -Name $Setting.ServiceName -ErrorAction SilentlyContinue
    if ($null -ne $check -and [string]$check.StartType -eq 'Disabled' -and [string]$check.Status -eq 'Stopped') {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Changed' -Detail ('было: {0}, {1}; стало: Disabled, {2}' -f $startType, $status, [string]$check.Status)
    } elseif ($null -ne $check -and [string]$check.StartType -eq 'Disabled') {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Changed' -Detail ('запуск запрещён, но служба ещё не остановилась (сейчас: {0}); остановится после перезагрузки' -f [string]$check.Status)
    } else {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Failed' -Detail 'служба не перешла в состояние «Отключена»'
    }
}

function Invoke-PcsSetting {
    # Применяет одну настройку из перечня с учётом редакции Windows и статуса документации.
    # Ошибка на одной настройке не останавливает остальные.
    param(
        [Parameter(Mandatory = $true)]$Context,
        [Parameter(Mandatory = $true)]$Setting,
        [bool]$IncludeEnterpriseOnly = $false,
        [bool]$IncludeUnconfirmed = $false
    )

    $target = Get-PcsSettingTarget -Setting $Setting

    if ($Setting.Editions -eq 'EnterpriseOnly' -and -not $Context.Windows.IsEnterprise -and -not $IncludeEnterpriseOnly) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Skipped' -Detail ('политика только для Enterprise и Education, в редакции {0} не действует' -f $Context.Windows.EditionId)
        return
    }
    if ($Setting.Doc -eq 'Unconfirmed' -and -not $IncludeUnconfirmed) {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Skipped' -Detail 'по документации Microsoft не подтверждено; применяется только с ключом -IncludeUnconfirmed'
        return
    }

    try {
        if ($Setting.Kind -eq 'Registry') {
            Set-PcsRegistrySetting -Context $Context -Setting $Setting
        } elseif ($Setting.Kind -eq 'Task') {
            Disable-PcsTaskSetting -Context $Context -Setting $Setting
        } elseif ($Setting.Kind -eq 'Service') {
            Disable-PcsServiceSetting -Context $Context -Setting $Setting
        } else {
            Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Failed' -Detail ('неизвестный вид настройки: {0}' -f $Setting.Kind)
        }
    } catch {
        Add-PcsResult -Context $Context -Id $Setting.Id -Group $Setting.Group -Title $Setting.Title -Target $target -Result 'Failed' -Detail $_.Exception.Message
    }
}

# ───────────────────────── Только чтение: состояние настройки ─────────────────────────

function Test-PcsTaskRegistered {
    # Числится ли задача в реестре планировщика: Yes, No или Unknown. Только чтение.
    #  - ключа нет                      — задачи нет;
    #  - ключ открылся или «нет доступа» — задача есть (даже если планировщик её не показывает).
    param(
        [Parameter(Mandatory = $true)][string]$TaskPath,
        [Parameter(Mandatory = $true)][string]$TaskName
    )

    $key = 'SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree' + $TaskPath.TrimEnd('\') + '\' + $TaskName
    $base = Open-PcsBaseKey -Hive 'HKLM'
    try {
        $sub = $base.OpenSubKey($key, $false)
        if ($null -eq $sub) { return 'No' }
        $sub.Close()
        return 'Yes'
    } catch [System.Security.SecurityException] {
        return 'Yes'
    } catch [System.UnauthorizedAccessException] {
        return 'Yes'
    } catch {
        return 'Unknown'
    } finally {
        $base.Close()
    }
}

function Get-PcsSettingStatus {
    # Сравнивает текущее состояние настройки с тем, что ставит скрипт. Ничего не меняет.
    # Status: Applied (как в наборе), NotSet (не задано), Different (другое значение),
    #         Absent (такой задачи или службы нет), Hidden (задача есть, но без прав администратора не видна),
    #         Error (прочитать не удалось).
    # UserSid — чей личный раздел (HKCU) смотреть; пусто — того, кто запустил.
    param([Parameter(Mandatory = $true)]$Setting, [string]$UserSid = '')

    $currentText = ''
    $desiredText = ''
    $status = 'Error'
    try {
        if ($Setting.Kind -eq 'Registry') {
            $sid = ''
            if ($Setting.Hive -eq 'HKCU') { $sid = $UserSid }
            $current = Get-PcsRegValue -Hive $Setting.Hive -Key $Setting.Key -Name $Setting.Name -UserSid $sid
            $desiredText = [string]$Setting.Value
            $currentText = Format-PcsValue -Exists $current.Exists -Kind ([string]$current.Kind) -Value $current.Value
            if ($current.Exists -and $current.Kind -eq $Setting.Type -and (Test-PcsValueEqual -Kind $Setting.Type -A $current.Value -B $Setting.Value)) {
                $status = 'Applied'
            } elseif ($current.Exists) {
                $status = 'Different'
            } else {
                $status = 'NotSet'
            }
        } elseif ($Setting.Kind -eq 'Task') {
            $desiredText = 'Disabled'
            $task = Get-PcsTask -TaskPath $Setting.TaskPath -TaskName $Setting.TaskName
            if ($null -eq $task) {
                # Без прав администратора планировщик показывает не все задачи. Отличаем «задачи нет»
                # от «задача есть, но не видна» по списку задач в реестре планировщика (только чтение).
                $registered = Test-PcsTaskRegistered -TaskPath $Setting.TaskPath -TaskName $Setting.TaskName
                if ($registered -eq 'Yes') {
                    $currentText = 'задача есть, но без прав администратора её состояние не видно'
                    $status = 'Hidden'
                } elseif ($registered -eq 'Unknown' -and -not (Test-PcsIsAdmin)) {
                    $currentText = 'не видна: без прав администратора нельзя понять, есть ли такая задача'
                    $status = 'Hidden'
                } else {
                    $currentText = 'нет такой задачи'
                    $status = 'Absent'
                }
            } else {
                $currentText = [string]$task.State
                if ($currentText -eq 'Disabled') { $status = 'Applied' } else { $status = 'NotSet' }
            }
        } elseif ($Setting.Kind -eq 'Service') {
            $desiredText = 'Disabled'
            $service = Get-Service -Name $Setting.ServiceName -ErrorAction SilentlyContinue
            if ($null -eq $service) {
                $currentText = 'нет такой службы'
                $status = 'Absent'
            } else {
                $currentText = ('{0}, {1}' -f [string]$service.StartType, [string]$service.Status)
                if ([string]$service.StartType -eq 'Disabled') { $status = 'Applied' } else { $status = 'NotSet' }
            }
        }
    } catch {
        $status = 'Error'
        $currentText = 'не удалось прочитать: ' + $_.Exception.Message
    }

    return [pscustomobject]@{
        Id       = $Setting.Id
        Area     = $Setting.Area
        Group    = $Setting.Group
        Title    = $Setting.Title
        Target   = (Get-PcsSettingTarget -Setting $Setting)
        Current  = $currentText
        Desired  = $desiredText
        Status   = $status
        Editions = $Setting.Editions
        Doc      = $Setting.Doc
    }
}
