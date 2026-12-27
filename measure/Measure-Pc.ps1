#Requires -Version 5.1

<#
.SYNOPSIS
    Замеряет, сколько ресурсов Windows тратит в простое, и сравнивает замеры «до» и «после».

.DESCRIPTION
    Систему не меняет: только читает счётчики и пишет файл результата в папку measure\results.
    В файл не попадают имя ПК, имя пользователя и пути — только цифры, сборка Windows, модель
    процессора и имена процессов.

    Что меряется за время наблюдения (по умолчанию 3 минуты):
      - память: занято, кэш, выделено всего; число процессов, потоков и работающих служб;
      - средняя загрузка процессора в простое, запись и чтение диска, сетевой обмен;
      - кто занимает больше всего памяти и процессора;
      - занятое место на системном диске и длительность загрузки (нужны права администратора).

    Как мерить честно: перезагрузить ПК, войти, закрыть всё лишнее, ничего не трогать 5 минут,
    запустить. Повторить три раза с одной меткой — в сравнение идёт среднее по порядку (медиана).

.PARAMETER Label
    Метка замера, например 1-clean или 3-optimized. Латиница, цифры, дефис.

.PARAMETER Seconds
    Сколько секунд наблюдать.

.PARAMETER Cpu
    Дополнительно прогнать тест процессора из 7-Zip (около минуты) — для сравнения схем питания.

.PARAMETER Compare
    Две метки через запятую: показать таблицу «было — стало».

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Measure-Pc.ps1 -Label 1-clean

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\Measure-Pc.ps1 -Compare 2-updated,3-optimized
#>
[CmdletBinding(DefaultParameterSetName = 'Measure', PositionalBinding = $false)]
param(
    [Parameter(ParameterSetName = 'Measure', Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9-]{1,40}\z')]
    [string]$Label,

    [Parameter(ParameterSetName = 'Measure')]
    [ValidateRange(10, 3600)]
    [int]$Seconds = 180,

    [Parameter(ParameterSetName = 'Measure')]
    [switch]$Cpu,

    [Parameter(ParameterSetName = 'Compare', Mandatory = $true)]
    [string[]]$Compare,

    [string]$ResultsPath
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'
if (-not $ResultsPath) { $ResultsPath = Join-Path $PSScriptRoot 'results' }

# Показатели для сравнения: имя в файле, подпись, знаков после запятой.
# Запятая в начале строки нужна: без неё PowerShell склеит строки в один плоский список.
$metrics = @(
    , @('MemoryUsedGb', 'Занято памяти, ГБ', 2)
    , @('MemoryCommittedGb', 'Выделено всего, ГБ', 2)
    , @('MemoryStandbyGb', 'Кэш (отдаётся программам), ГБ', 2)
    , @('Processes', 'Процессов', 0)
    , @('Threads', 'Потоков', 0)
    , @('ServicesRunning', 'Работает служб', 0)
    , @('CpuPercent', 'Процессор в простое, %', 2)
    , @('DiskWriteMb', 'Записано на диск за минуту, МБ', 1)
    , @('DiskReadMb', 'Прочитано с диска за минуту, МБ', 1)
    , @('NetSentKb', 'Отправлено в сеть за минуту, КБ', 0)
    , @('NetReceivedKb', 'Получено из сети за минуту, КБ', 0)
    , @('SystemDriveUsedGb', 'Занято на системном диске, ГБ', 1)
    , @('BootSeconds', 'Загрузка Windows, с', 1)
    , @('SevenZipMips', 'Тест 7-Zip, MIPS (больше — лучше)', 0)
)

function Get-Median {
    param([double[]]$Values)
    $sorted = @($Values | Sort-Object)
    $middle = [int][math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2 -eq 1) { return $sorted[$middle] }
    return ($sorted[$middle - 1] + $sorted[$middle]) / 2
}

function Get-Snapshot {
    # Накопительные счётчики. Классы CIM, а не Get-Counter: у того имена зависят от языка Windows.
    $cpu = Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_Processor -Filter "Name='_Total'"
    $disk = Get-CimInstance -ClassName Win32_PerfRawData_PerfDisk_PhysicalDisk -Filter "Name='_Total'"
    $sent = [double]0
    $received = [double]0
    # Только настоящие сетевые карты: у виртуальных тот же трафик посчитался бы второй раз.
    foreach ($adapter in @(Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })) {
        $statistics = $adapter | Get-NetAdapterStatistics -ErrorAction SilentlyContinue
        if ($null -ne $statistics) { $sent += $statistics.SentBytes; $received += $statistics.ReceivedBytes }
    }
    $processes = @{}
    foreach ($process in Get-Process) {
        $time = $null
        try { $time = $process.TotalProcessorTime } catch { $time = $null }
        if ($null -ne $time) { $processes[$process.Id] = @{ Name = $process.ProcessName; Seconds = $time.TotalSeconds } }
    }
    return @{
        Idle = [double]$cpu.PercentIdleTime; Time = [double]$cpu.Timestamp_Sys100NS
        Read = [double]$disk.DiskReadBytesPersec; Write = [double]$disk.DiskWriteBytesPersec
        Sent = $sent; Received = $received; Processes = $processes
    }
}

function Get-BootSeconds {
    # Длительность последней загрузки из журнала диагностики Windows. Без прав администратора — пусто.
    try {
        $record = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents 1 -ErrorAction Stop
        foreach ($data in ([xml]$record.ToXml()).Event.EventData.Data) {
            if ($data.Name -eq 'BootTime') { return [math]::Round([double]$data.'#text' / 1000, 1) }
        }
    }
    catch { Write-Verbose $_.Exception.Message }
    return $null
}

function Get-SevenZipMips {
    # Тест процессора, встроенный в 7-Zip. Берём итоговую оценку (последнее число строки Tot).
    $tool = Join-Path $env:ProgramFiles '7-Zip\7z.exe'
    if (-not (Test-Path -LiteralPath $tool)) { Write-Warning '7-Zip не установлен — тест процессора пропущен.'; return $null }
    $total = @(& $tool b | Where-Object { $_ -match '^Tot:' }) | Select-Object -Last 1
    if ($total -match '(\d+)\s*$') { return [double]$Matches[1] }
    return $null
}

function Read-Results {
    param([string]$Name)
    $list = @()
    foreach ($file in @(Get-ChildItem -LiteralPath $ResultsPath -Filter '*.json' -ErrorAction SilentlyContinue)) {
        $data = [IO.File]::ReadAllText($file.FullName, [Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($data.Label -eq $Name) { $list += $data }
    }
    if ($list.Count -eq 0) { throw "Нет замеров с меткой «$Name» в папке $ResultsPath." }
    return $list
}

# ───────── Сравнение ─────────

if ($PSCmdlet.ParameterSetName -eq 'Compare') {
    $names = @($Compare | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($names.Count -ne 2) { throw 'Нужны ровно две метки: -Compare 2-updated,3-optimized' }
    $before = @(Read-Results -Name $names[0])
    $after = @(Read-Results -Name $names[1])
    foreach ($pair in @(@($names[0], $before), @($names[1], $after))) {
        if ($pair[1].Count -lt 3) { Write-Warning ('Замеров «{0}»: {1}. Для честного вывода нужно хотя бы три.' -f $pair[0], $pair[1].Count) }
    }
    Write-Host ''
    Write-Host ('| Показатель | {0} | {1} | Разница |' -f $names[0], $names[1])
    Write-Host '| --- | --- | --- | --- |'
    foreach ($metric in $metrics) {
        $first = @($before | ForEach-Object { $_.($metric[0]) } | Where-Object { $null -ne $_ })
        $second = @($after | ForEach-Object { $_.($metric[0]) } | Where-Object { $null -ne $_ })
        if ($first.Count -eq 0 -or $second.Count -eq 0) { continue }
        $a = Get-Median -Values $first
        $b = Get-Median -Values $second
        # Разброс повторов: если разница меньше него, считать её выигрышем нельзя.
        $spread = [math]::Max(($first | Measure-Object -Maximum).Maximum - ($first | Measure-Object -Minimum).Minimum,
            ($second | Measure-Object -Maximum).Maximum - ($second | Measure-Object -Minimum).Minimum)
        $format = 'N{0}' -f $metric[2]
        $difference = $b - $a
        $text = $difference.ToString('+' + ('#,0.' + ('0' * $metric[2])).TrimEnd('.') + ';-' + ('#,0.' + ('0' * $metric[2])).TrimEnd('.') + ';0')
        if ([math]::Abs($difference) -le $spread) { $text += ' (в пределах разброса)' }
        Write-Host ('| {0} | {1} | {2} | {3} |' -f $metric[1], $a.ToString($format), $b.ToString($format), $text)
    }
    return
}

# ───────── Замер ─────────

$system = Get-CimInstance -ClassName Win32_OperatingSystem
$uptime = (Get-Date) - $system.LastBootUpTime
if ($uptime.TotalMinutes -lt 5) { Write-Warning 'После загрузки прошло меньше 5 минут: Windows ещё занята своими делами, замер будет завышен.' }
if ($uptime.TotalHours -gt 2) { Write-Warning ('ПК работает уже {0:N0} ч. Для сравнения «до и после» мерьте после перезагрузки.' -f $uptime.TotalHours) }

Write-Host ("Замер «{0}»: {1} с. Не трогайте мышь и клавиатуру." -f $Label, $Seconds)
$start = Get-Snapshot
Start-Sleep -Seconds $Seconds
$end = Get-Snapshot

$memory = Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_Memory
$standby = [double]$memory.StandbyCacheCoreBytes + [double]$memory.StandbyCacheNormalPriorityBytes + [double]$memory.StandbyCacheReserveBytes
$computer = Get-CimInstance -ClassName Win32_ComputerSystem
$drive = New-Object IO.DriveInfo($env:SystemDrive)
$minutes = ($end.Time - $start.Time) / 1e7 / 60
$cores = [int]$computer.NumberOfLogicalProcessors

# Память по программам: собственная память процессов, одноимённые складываем.
$byName = @{}
foreach ($process in @(Get-CimInstance -ClassName Win32_PerfRawData_PerfProc_Process | Where-Object { $_.Name -notin '_Total', 'Idle' })) {
    $name = $process.Name -replace '#\d+$', ''
    if (-not $byName.ContainsKey($name)) { $byName[$name] = [double]0 }
    $byName[$name] += [double]$process.WorkingSetPrivate
}
$topMemory = @($byName.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 15 | ForEach-Object { [ordered]@{ Name = $_.Key; Mb = [math]::Round($_.Value / 1MB) } })

$cpuByName = @{}
foreach ($id in $end.Processes.Keys) {
    $now = $end.Processes[$id]
    $previous = [double]0
    if ($start.Processes.ContainsKey($id) -and $start.Processes[$id].Name -eq $now.Name) { $previous = $start.Processes[$id].Seconds }
    if (-not $cpuByName.ContainsKey($now.Name)) { $cpuByName[$now.Name] = [double]0 }
    $cpuByName[$now.Name] += $now.Seconds - $previous
}
$topCpu = @($cpuByName.GetEnumerator() | Where-Object { $_.Value -gt 0 } | Sort-Object Value -Descending | Select-Object -First 10 | ForEach-Object { [ordered]@{ Name = $_.Key; Percent = [math]::Round(100 * $_.Value / ($minutes * 60 * $cores), 3) } })

$mips = $null
if ($Cpu) { Write-Host 'Тест процессора 7-Zip, около минуты...'; $mips = Get-SevenZipMips }

$result = [ordered]@{
    Label             = $Label
    TakenAt           = (Get-Date).ToString('s')
    Windows           = '{0}, сборка {1}' -f $system.Caption, (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' | ForEach-Object { '{0}.{1}' -f $_.CurrentBuild, $_.UBR })
    Processor         = ([string]@(Get-CimInstance -ClassName Win32_Processor)[0].Name).Trim()
    MemoryTotalGb     = [math]::Round($computer.TotalPhysicalMemory / 1GB, 1)
    UptimeMinutes     = [math]::Round($uptime.TotalMinutes)
    Seconds           = $Seconds
    MemoryUsedGb      = [math]::Round(($computer.TotalPhysicalMemory - [double]$memory.AvailableBytes) / 1GB, 2)
    MemoryCommittedGb = [math]::Round([double]$memory.CommittedBytes / 1GB, 2)
    MemoryStandbyGb   = [math]::Round($standby / 1GB, 2)
    Processes         = [int]$system.NumberOfProcesses
    Threads           = [int](Get-CimInstance -ClassName Win32_PerfRawData_PerfOS_System).Threads
    ServicesRunning   = @(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Running' }).Count
    CpuPercent        = [math]::Round(100 * (1 - ($end.Idle - $start.Idle) / ($end.Time - $start.Time)), 2)
    DiskWriteMb       = [math]::Round(($end.Write - $start.Write) / 1MB / $minutes, 1)
    DiskReadMb        = [math]::Round(($end.Read - $start.Read) / 1MB / $minutes, 1)
    NetSentKb         = [math]::Round(($end.Sent - $start.Sent) / 1KB / $minutes)
    NetReceivedKb     = [math]::Round(($end.Received - $start.Received) / 1KB / $minutes)
    SystemDriveUsedGb = [math]::Round(($drive.TotalSize - $drive.TotalFreeSpace) / 1GB, 1)
    BootSeconds       = Get-BootSeconds
    SevenZipMips      = $mips
    TopMemory         = $topMemory
    TopCpu            = $topCpu
}

if (-not (Test-Path -LiteralPath $ResultsPath)) { [void](New-Item -ItemType Directory -Path $ResultsPath) }
$file = Join-Path $ResultsPath ('{0}_{1}.json' -f $Label, (Get-Date -Format 'yyyyMMdd-HHmmss'))
[IO.File]::WriteAllText($file, (ConvertTo-Json -InputObject $result -Depth 4), (New-Object Text.UTF8Encoding($false)))

Write-Host ''
foreach ($metric in $metrics) {
    $value = $result[$metric[0]]
    if ($null -eq $value) { $value = 'нет данных' } else { $value = ([double]$value).ToString('N{0}' -f $metric[2]) }
    Write-Host ('  {0,-36} {1}' -f $metric[1], $value)
}
Write-Host ('  Больше всего памяти: {0}' -f (($topMemory | Select-Object -First 5 | ForEach-Object { '{0} {1} МБ' -f $_.Name, $_.Mb }) -join ', '))
Write-Host "Сохранено: $file"
