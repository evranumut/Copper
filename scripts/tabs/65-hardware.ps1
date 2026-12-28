# --- SEKME: DONANIM BILGILERI (CPU-Z TARZI) ---
$script:HardwareData = $null
$script:HardwareLoaded = $false

foreach ($name in 'ViewHardware BtnNavHardware HardwareGrid HardwareNote BtnHardwareRefresh BtnHardwareCopy' -split ' ') {
    $control = $script:window.FindName($name)
    if (!$control) { throw "Missing control: $name" }
    Set-Variable -Scope Script -Name $name -Value $control
}

function Render-Hardware($data) {
    $script:HardwareGrid.Children.Clear()
    $sections = @()
    if ($data -and $data.Sections) { $sections = @($data.Sections) }
    if (!$sections.Count) {
        $empty = New-Object System.Windows.Controls.TextBlock
        $empty.Text = Decode-U 'Donan\u0131m bilgisi bulunamad\u0131.'
        Set-ThemeRef $empty "Foreground" "TextMuted"
        $empty.FontSize = 13
        $empty.Margin = New-Object System.Windows.Thickness(2, 4, 0, 0)
        [void]$script:HardwareGrid.Children.Add($empty)
        $script:HardwareNote.Text = Decode-U 'Donan\u0131m bilgisi bulunamad\u0131.'
        return
    }
    foreach ($section in $sections) {
        $card = New-Object System.Windows.Controls.Border
        Set-ThemeRef $card "Background" "CardBg"
        Set-ThemeRef $card "BorderBrush" "BorderBrushColor"
        $card.BorderThickness = New-Object System.Windows.Thickness(1)
        $card.CornerRadius = New-Object System.Windows.CornerRadius(9)
        $card.Padding = New-Object System.Windows.Thickness(14, 12, 14, 12)
        $card.Margin = New-Object System.Windows.Thickness(0, 0, 8, 10)

        $panel = New-Object System.Windows.Controls.StackPanel

        $title = New-Object System.Windows.Controls.TextBlock
        $title.Text = [string]$section.Title
        $title.FontSize = 14
        $title.FontWeight = "Bold"
        Set-ThemeRef $title "Foreground" "AccentColor"
        $title.Margin = New-Object System.Windows.Thickness(0, 0, 0, 8)
        [void]$panel.Children.Add($title)

        foreach ($row in @($section.Rows)) {
            $line = New-Object System.Windows.Controls.Grid
            $line.Margin = New-Object System.Windows.Thickness(0, 2, 0, 2)
            $labelCol = New-Object System.Windows.Controls.ColumnDefinition
            $labelCol.Width = New-Object System.Windows.GridLength(124)
            $valueCol = New-Object System.Windows.Controls.ColumnDefinition
            $valueCol.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
            [void]$line.ColumnDefinitions.Add($labelCol)
            [void]$line.ColumnDefinitions.Add($valueCol)

            $label = New-Object System.Windows.Controls.TextBlock
            $label.Text = [string]$row.Label
            $label.FontSize = 12
            $label.TextWrapping = "Wrap"
            $label.VerticalAlignment = "Top"
            Set-ThemeRef $label "Foreground" "TextMuted"

            $value = New-Object System.Windows.Controls.TextBlock
            $value.Text = [string]$row.Value
            $value.FontSize = 12
            $value.FontWeight = "SemiBold"
            $value.TextWrapping = "Wrap"
            $value.Foreground = Get-Brush "#F4F4F5"
            [System.Windows.Controls.Grid]::SetColumn($value, 1)

            [void]$line.Children.Add($label)
            [void]$line.Children.Add($value)
            [void]$panel.Children.Add($line)
        }

        $card.Child = $panel
        [void]$script:HardwareGrid.Children.Add($card)
    }
    if ($data.Time) {
        $script:HardwareNote.Text = (Decode-U 'Son g\u00fcncelleme: ') + [string]$data.Time
    } else {
        $script:HardwareNote.Text = Decode-U 'Donan\u0131m bilgileri haz\u0131r.'
    }
}

function Get-HardwareReportText {
    if (!$script:HardwareData) { return '' }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine((Decode-U '=== Copper Donan\u0131m Raporu ==='))
    if ($script:HardwareData.Time) {
        [void]$sb.AppendLine((Decode-U 'Tarih: ') + [string]$script:HardwareData.Time)
    }
    foreach ($section in @($script:HardwareData.Sections)) {
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine('[' + [string]$section.Title + ']')
        foreach ($row in @($section.Rows)) {
            [void]$sb.AppendLine(('{0}: {1}' -f $row.Label, $row.Value))
        }
    }
    return $sb.ToString()
}

function Start-HardwareScan {
    if ($sync.IsBusy) {
        Write-UiLog (Decode-U '[!] \u015eu anda devam eden bir arka plan i\u015flemi var, l\u00fctfen bitmesini bekleyin.')
        $script:HardwareNote.Text = Decode-U 'Ba\u015fka bir i\u015flem s\u00fcr\u00fcyor. Bitince Yenile d\u00fc\u011fmesine bas\u0131n.'
        return
    }
    $script:HardwareLoaded = $true
    $script:HardwareNote.Text = Decode-U 'Donan\u0131m bilgileri okunuyor...'
    Start-BackgroundTask (Decode-U 'Donan\u0131m bilgileri') @{} {
        $ErrorActionPreference = 'SilentlyContinue'

        function Add-Row($rows, [string]$label, $value) {
            $text = if ($null -eq $value) { '' } else { [string]$value }
            $text = $text.Trim()
            if ($text.Length -eq 0) { $text = '-' }
            [void]$rows.Add(@{ Label = (Decode-Bg $label); Value = (Decode-Bg $text) })
        }
        function Get-CimSafe([string]$className) {
            try { return @(Get-CimInstance -ClassName $className -ErrorAction Stop) } catch { return @() }
        }
        function Format-Size([double]$bytes) {
            if ($bytes -ge 1GB) { return ('{0:N1} GB' -f ($bytes / 1GB)) }
            return ('{0:N0} MB' -f ($bytes / 1MB))
        }
        function Format-DateText($value, [string]$format = 'dd.MM.yyyy') {
            if ($null -eq $value) { return '' }
            try { return ([datetime]$value).ToString($format) } catch { return [string]$value }
        }

        $sections = New-Object System.Collections.ArrayList
        try {
            $cpus = @(Get-CimSafe 'Win32_Processor')
            $systems = @(Get-CimSafe 'Win32_ComputerSystem')
            $boards = @(Get-CimSafe 'Win32_BaseBoard')
            $bioses = @(Get-CimSafe 'Win32_BIOS')
            $osList = @(Get-CimSafe 'Win32_OperatingSystem')
            $modules = @(Get-CimSafe 'Win32_PhysicalMemory')
            $arrays = @(Get-CimSafe 'Win32_PhysicalMemoryArray')
            $gpus = @(Get-CimSafe 'Win32_VideoController')

            # CPU
            $rows = New-Object System.Collections.ArrayList
            if ($cpus.Count) {
                $c = $cpus[0]
                Add-Row $rows '\u0130\u015flemci' $c.Name
                Add-Row $rows '\u00dcretici' $c.Manufacturer
                Add-Row $rows '\u00c7ekirdek / \u0130\u015f par\u00e7ac\u0131\u011f\u0131' ("{0} fiziksel / {1} mant\u0131ksal" -f $c.NumberOfCores, $c.NumberOfLogicalProcessors)
                Add-Row $rows 'Maks. h\u0131z' ("{0} MHz" -f $c.MaxClockSpeed)
                Add-Row $rows 'Anl\u0131k h\u0131z' ("{0} MHz" -f $c.CurrentClockSpeed)
                Add-Row $rows 'Soket' $c.SocketDesignation
                if ($c.L2CacheSize) { Add-Row $rows 'L2 \u00f6nbellek' ("{0:N0} KB" -f $c.L2CacheSize) }
                if ($c.L3CacheSize) { Add-Row $rows 'L3 \u00f6nbellek' ("{0:N1} MB" -f ($c.L3CacheSize / 1024)) }
                $arch = switch ([int]$c.AddressWidth) {
                    32 { '32-bit (x86)' }
                    64 { '64-bit (x64)' }
                    default { ("{0}-bit" -f $c.AddressWidth) }
                }
                Add-Row $rows 'Mimari' $arch
                $virt = if ($null -eq $c.VirtualizationFirmwareEnabled) { 'Bilinmiyor' } elseif ($c.VirtualizationFirmwareEnabled) { 'Etkin' } else { 'Kapal\u0131' }
                Add-Row $rows 'Sanalla\u015ft\u0131rma' $virt
                if ($cpus.Count -gt 1) { Add-Row $rows '\u0130\u015flemci say\u0131s\u0131' $cpus.Count }
            } else {
                Add-Row $rows 'Durum' '\u0130\u015flemci bilgisi okunamad\u0131.'
            }
            [void]$sections.Add(@{ Title = (Decode-Bg '\u0130\u015flemci (CPU)'); Rows = $rows.ToArray() })

            # Mainboard
            $rows = New-Object System.Collections.ArrayList
            if ($boards.Count) {
                $b = $boards[0]
                Add-Row $rows 'Anakart \u00fcreticisi' $b.Manufacturer
                $boardModel = (@($b.Product, $b.Version) | Where-Object { $_ }) -join ' '
                Add-Row $rows 'Anakart modeli' $boardModel
            } else {
                Add-Row $rows 'Anakart' 'Bilgi okunamad\u0131.'
            }
            if ($systems.Count) {
                $cs = $systems[0]
                Add-Row $rows 'Sistem modeli' (("{0} {1}" -f $cs.Manufacturer, $cs.Model).Trim())
            }
            if ($bioses.Count) {
                $biosInfo = $bioses[0]
                Add-Row $rows 'BIOS' (("{0} {1}" -f $biosInfo.Manufacturer, $biosInfo.SMBIOSBIOSVersion).Trim())
                Add-Row $rows 'BIOS tarihi' (Format-DateText $biosInfo.ReleaseDate)
                if ($null -ne $biosInfo.SMBIOSMajorVersion) {
                    Add-Row $rows 'SMBIOS' ("{0}.{1}" -f $biosInfo.SMBIOSMajorVersion, $biosInfo.SMBIOSMinorVersion)
                }
            }
            [void]$sections.Add(@{ Title = (Decode-Bg 'Anakart ve BIOS'); Rows = $rows.ToArray() })

            # Memory
            $rows = New-Object System.Collections.ArrayList
            $totalBytes = [int64]0
            foreach ($m in $modules) { try { $totalBytes += [int64]$m.Capacity } catch {} }
            if ($totalBytes -le 0 -and $systems.Count) { try { $totalBytes = [int64]$systems[0].TotalPhysicalMemory } catch {} }
            Add-Row $rows 'Toplam bellek' (Format-Size $totalBytes)
            $slotCount = 0
            if ($arrays.Count) { try { $slotCount = [int]$arrays[0].MemoryDevices } catch {} }
            if ($slotCount -lt $modules.Count) { $slotCount = $modules.Count }
            if ($slotCount -gt 0) { Add-Row $rows 'Bellek yuvalar\u0131' ("{0} / {1} dolu" -f $modules.Count, $slotCount) }
            $memTypeNames = @{ 20='DDR'; 21='DDR2'; 22='DDR2 FB-DIMM'; 24='DDR3'; 26='DDR4'; 27='LPDDR'; 28='LPDDR2'; 29='LPDDR3'; 30='LPDDR4'; 32='HBM'; 33='HBM2'; 34='DDR5'; 35='LPDDR5' }
            $memIndex = 0
            foreach ($m in $modules) {
                $memIndex++
                $typeCode = 0
                try {
                    if ($m.SMBIOSMemoryType) { $typeCode = [int]$m.SMBIOSMemoryType }
                    elseif ($m.MemoryType) { $typeCode = [int]$m.MemoryType }
                } catch {}
                $memType = if ($memTypeNames.ContainsKey($typeCode)) { $memTypeNames[$typeCode] } else { 'Bilinmiyor' }
                $sizeText = Format-Size ([double]$m.Capacity)
                $speed = 0
                try {
                    if ($m.ConfiguredClockSpeed) { $speed = [int]$m.ConfiguredClockSpeed } else { $speed = [int]$m.Speed }
                } catch {}
                $parts = @($sizeText, $memType)
                if ($speed -gt 0) { $parts += ("{0} MT/s" -f $speed) }
                if ($m.Manufacturer) { $parts += ([string]$m.Manufacturer).Trim() }
                if ($m.PartNumber) { $parts += ([string]$m.PartNumber).Trim() }
                $loc = if ($m.DeviceLocator) { ([string]$m.DeviceLocator).Trim() } elseif ($m.BankLabel) { ([string]$m.BankLabel).Trim() } else { ("Yuva {0}" -f $memIndex) }
                Add-Row $rows $loc ($parts -join ' / ')
            }
            if (!$modules.Count) { Add-Row $rows 'Mod\u00fcller' 'Bellek mod\u00fcl\u00fc bilgisi okunamad\u0131.' }
            [void]$sections.Add(@{ Title = (Decode-Bg 'Bellek (RAM)'); Rows = $rows.ToArray() })

            # Graphics
            $rows = New-Object System.Collections.ArrayList
            if ($gpus.Count) {
                $gpuIndex = 0
                foreach ($gpu in $gpus) {
                    $gpuIndex++
                    if ($gpu.Name) { Add-Row $rows ("Ekran kart\u0131 {0}" -f $gpuIndex) $gpu.Name }
                    $vramBytes = [int64]0
                    try {
                        $classKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
                        foreach ($sub in @(Get-ChildItem -LiteralPath $classKey -ErrorAction SilentlyContinue)) {
                            $props = Get-ItemProperty -LiteralPath $sub.PSPath -ErrorAction SilentlyContinue
                            if ($props -and $props.DriverDesc -eq $gpu.Name) {
                                $memProp = $props.PSObject.Properties['HardwareInformation.qwMemorySize']
                                if ($memProp -and $memProp.Value) { $vramBytes = [int64]$memProp.Value; break }
                            }
                        }
                    } catch {}
                    if ($vramBytes -le 0 -and $gpu.AdapterRAM -gt 0) { $vramBytes = [int64]$gpu.AdapterRAM }
                    if ($vramBytes -gt 0) { Add-Row $rows 'VRAM' (Format-Size $vramBytes) }
                    if ($gpu.DriverVersion) { Add-Row $rows 'S\u00fcr\u00fcc\u00fc' (("{0} ({1})" -f $gpu.DriverVersion, (Format-DateText $gpu.DriverDate)).Trim()) }
                    if ($gpu.CurrentHorizontalResolution -gt 0) {
                        Add-Row $rows '\u00c7\u00f6z\u00fcn\u00fcrl\u00fck' ("{0} x {1} @ {2} Hz" -f $gpu.CurrentHorizontalResolution, $gpu.CurrentVerticalResolution, $gpu.CurrentRefreshRate)
                    }
                }
            } else {
                Add-Row $rows 'Durum' 'Ekran kart\u0131 bilgisi okunamad\u0131.'
            }
            [void]$sections.Add(@{ Title = (Decode-Bg 'Ekran Kart\u0131 (GPU)'); Rows = $rows.ToArray() })

            # OS
            $rows = New-Object System.Collections.ArrayList
            if ($osList.Count) {
                $os = $osList[0]
                Add-Row $rows '\u0130\u015fletim sistemi' $os.Caption
                Add-Row $rows 'S\u00fcr\u00fcm' ("{0} (Derleme {1})" -f $os.Version, $os.BuildNumber)
                Add-Row $rows 'Mimari' $os.OSArchitecture
                Add-Row $rows 'Bilgisayar ad\u0131' $env:COMPUTERNAME
                if ($systems.Count) {
                    Add-Row $rows '\u00dcretici / model' ("{0} / {1}" -f $systems[0].Manufacturer, $systems[0].Model)
                }
                Add-Row $rows 'Kurulum tarihi' (Format-DateText $os.InstallDate)
                Add-Row $rows 'Son a\u00e7\u0131l\u0131\u015f' (Format-DateText $os.LastBootUpTime 'dd.MM.yyyy HH:mm')
                try {
                    $up = (Get-Date) - [datetime]$os.LastBootUpTime
                    Add-Row $rows '\u00c7al\u0131\u015fma s\u00fcresi' ("{0} g\u00fcn {1} saat {2} dk" -f [int]$up.TotalDays, $up.Hours, $up.Minutes)
                } catch {}
            } else {
                Add-Row $rows 'Durum' '\u0130\u015fletim sistemi bilgisi okunamad\u0131.'
            }
            [void]$sections.Add(@{ Title = (Decode-Bg '\u0130\u015fletim Sistemi'); Rows = $rows.ToArray() })

            # Storage
            $rows = New-Object System.Collections.ArrayList
            $physicalDisks = @()
            try { $physicalDisks = @(Get-PhysicalDisk -ErrorAction Stop) } catch { $physicalDisks = @() }
            $diskFound = $false
            if ($physicalDisks.Count) {
                $diskFound = $true
                $diskIndex = 0
                foreach ($d in $physicalDisks) {
                    $diskIndex++
                    $media = [string]$d.MediaType
                    if ($media -eq 'Unspecified') { $media = 'Bilinmiyor' }
                    $health = switch ([string]$d.HealthStatus) {
                        'Healthy' { 'Sa\u011fl\u0131kl\u0131' }
                        'Warning' { 'Uyar\u0131' }
                        'Unhealthy' { 'Sorunlu' }
                        default { [string]$d.HealthStatus }
                    }
                    Add-Row $rows ("Disk {0}" -f $diskIndex) (("{0} / {1} / {2} / Sa\u011fl\u0131k: {3}" -f $d.FriendlyName, (Format-Size ([double]$d.Size)), $media, $health))
                }
            }
            if (!$diskFound) {
                $drives = @(Get-CimSafe 'Win32_DiskDrive')
                $diskIndex = 0
                foreach ($d in $drives) {
                    $diskIndex++
                    Add-Row $rows ("Disk {0}" -f $diskIndex) ("{0} / {1}" -f $d.Model, (Format-Size ([double]$d.Size)))
                }
            }
            $volumes = @()
            try { $volumes = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop) } catch {}
            foreach ($v in $volumes) {
                $total = [double]$v.Size
                $free = [double]$v.FreeSpace
                $pct = if ($total -gt 0) { 100 * $free / $total } else { 0 }
                Add-Row $rows ([string]$v.DeviceID) ("{0} bo\u015f / {1} toplam (%{2:N1} bo\u015f, {3})" -f (Format-Size $free), (Format-Size $total), $pct, $v.FileSystem)
            }
            if (!$diskFound -and !$volumes.Count) { Add-Row $rows 'Durum' 'Depolama bilgisi okunamad\u0131.' }
            [void]$sections.Add(@{ Title = (Decode-Bg 'Depolama'); Rows = $rows.ToArray() })

            $result = @{
                Time = (Get-Date).ToString('dd.MM.yyyy HH:mm')
                Sections = $sections.ToArray()
            }
            $sync.UiQueue.Enqueue(@{ Kind = 'hardware'; Data = $result })
            Log-Bg '[OK] Donan\u0131m bilgileri okundu.'
        } catch {
            $rows = New-Object System.Collections.ArrayList
            Add-Row $rows 'Hata' $_.Exception.Message
            $result = @{
                Time = (Get-Date).ToString('dd.MM.yyyy HH:mm')
                Sections = @(@{ Title = (Decode-Bg 'Donan\u0131m'); Rows = $rows.ToArray() })
            }
            $sync.UiQueue.Enqueue(@{ Kind = 'hardware'; Data = $result })
            Log-Bg ('[!] Donan\u0131m bilgileri okunamad\u0131: ' + $_.Exception.Message)
        }
    }
}

$script:BtnHardwareRefresh.Add_Click({ Start-HardwareScan })
$script:BtnHardwareCopy.Add_Click({
    $text = Get-HardwareReportText
    if ([string]::IsNullOrWhiteSpace($text)) {
        Write-UiLog (Decode-U '[!] Kopyalanacak donan\u0131m raporu yok. \u00d6nce Yenile d\u00fc\u011fmesine bas\u0131n.')
        return
    }
    try {
        [System.Windows.Clipboard]::SetText($text)
        Write-UiLog (Decode-U '[OK] Donan\u0131m raporu panoya kopyaland\u0131.')
    } catch {
        Write-UiLog ('[!] ' + $_.Exception.Message)
    }
})
