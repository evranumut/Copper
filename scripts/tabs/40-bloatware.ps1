# --- SEKME 4: BLOATWARE RENDER VE KALDIR / GERI YUKLE ---
function Render-Bloatware {
    $script:BloatwareGrid.Children.Clear()
    $script:BloatCheckboxes.Clear()
    $script:BloatCards.Clear()

    foreach ($b in $script:BloatwareData) {
        $card = New-Object System.Windows.Controls.Border
        Set-ThemeRef $card "Background" "CardBg"
        Set-ThemeRef $card "BorderBrush" "BorderBrushColor"
        $card.BorderThickness = New-Object System.Windows.Thickness(1)
        $card.CornerRadius = New-Object System.Windows.CornerRadius(6)
        $card.Padding = New-Object System.Windows.Thickness(10, 8, 10, 8)
        $card.Margin = New-Object System.Windows.Thickness(4)
        $card.Cursor = [System.Windows.Input.Cursors]::Hand

        $sp = New-Object System.Windows.Controls.StackPanel
        $cb = New-Object System.Windows.Controls.CheckBox
        $cb.Tag = $b
        $cb.Content = Decode-U $b.Name
        $cb.IsChecked = $false
        $cb.Foreground = Get-Brush "#F8FAFC"
        $cb.FontWeight = "SemiBold"
        $cb.FontSize = 12.5
        $cb.Add_Checked({
            param($s, $e)
            Update-SelectionCardVisual $script:BloatCards[[string]$s.Tag.Pkg] $true
            Update-AllSelectionCounts
        })
        $cb.Add_Unchecked({
            param($s, $e)
            Update-SelectionCardVisual $script:BloatCards[[string]$s.Tag.Pkg] $false
            Update-AllSelectionCounts
        })

        $pkgTxt = New-Object System.Windows.Controls.TextBlock
        $pkgTxt.Text = $b.Pkg
        $pkgTxt.FontSize = 10.5
        Set-ThemeRef $pkgTxt "Foreground" "TextDim"
        $pkgTxt.Margin = New-Object System.Windows.Thickness(22, 2, 0, 0)

        [void]$sp.Children.Add($cb)
        [void]$sp.Children.Add($pkgTxt)
        $card.Child = $sp
        $card.Tag = $cb

        $card.Add_MouseLeftButtonUp({
            param($sender, $e)
            if ($e.OriginalSource -isnot [System.Windows.Controls.Primitives.ToggleButton]) {
                $innerCb = $sender.Tag
                if ($innerCb) { $innerCb.IsChecked = -not $innerCb.IsChecked }
            }
        })

        Add-SelectionCardHover $card
        $script:BloatCards[$b.Pkg] = $card
        [void]$script:BloatwareGrid.Children.Add($card)
        $script:BloatCheckboxes[$b.Pkg] = $cb
    }
}

$script:BtnSelectDefaultBloat.Add_Click({
    foreach ($cb in $script:BloatCheckboxes.Values) {
        if ($cb.Tag.DefaultCheck -eq $true) { $cb.IsChecked = $true }
    }
    Update-AllSelectionCounts
})
$script:BtnSelectAllBloat.Add_Click({
    foreach ($cb in $script:BloatCheckboxes.Values) { $cb.IsChecked = $true }
    Update-AllSelectionCounts
})
$script:BtnClearBloat.Add_Click({
    foreach ($cb in $script:BloatCheckboxes.Values) { $cb.IsChecked = $false }
    Update-AllSelectionCounts
})

$script:BtnRemoveBloatware.Add_Click({
    $sel = @()
    foreach ($cb in $script:BloatCheckboxes.Values) {
        if ($cb.IsChecked -eq $true) { $sel += $cb.Tag }
    }
    $sel = @($sel)
    if ($sel.Count -eq 0) {
        Write-UiLog (Decode-U "[!] Kaldirilacak en az 1 UWP paketi secin.")
        return
    }
    $msg = "$($sel.Count) UWP paketi tum kullanicilar icin kaldirilacak.`n`nBazi paketler geri kurulabilir, ancak bu islem geri alinamaz. Once 'Sistem Geri Yukleme Noktasi' olusturmaniz onerilir.`n`nDevam etmek istiyor musunuz?"
    if (-not (Confirm-Action $msg)) { return }
    Start-BackgroundTask "Secili Bloatware paketleri kaldiriliyor..." @{ Items = $sel } {
        param($p)
        $items = @($p.Items)
        $okCount = 0
        $absentCount = 0
        $failCount = 0
        foreach ($item in $items) {
            # -AllUsers sorgusu yonetici gerektirir; yetki yoksa tum gorevi
            # dusurmek yerine sadece bu paketi atla ve anlasilir mesaj yaz.
            $present = @()
            $allUsersOk = $true
            try {
                $present = @(Get-AppxPackage -AllUsers -Name $item.Pkg -ErrorAction Stop)
            } catch {
                $allUsersOk = $false
            }
            $currentUserPkgs = @()
            try {
                $currentUserPkgs = @(Get-AppxPackage -Name $item.Pkg -ErrorAction Stop)
            } catch {
                $currentUserPkgs = @()
            }

            if (-not $allUsersOk -and $currentUserPkgs.Count -eq 0) {
                $failCount++
                Log-Bg ("[!] Paket durumu okunamadi (yonetici yetkisi gerekli): " + (Decode-Bg $item.Name))
                continue
            }
            if ($present.Count -eq 0 -and $currentUserPkgs.Count -eq 0) {
                $absentCount++
                Log-Bg ("[i] Zaten kurulu degil: " + (Decode-Bg $item.Name))
                continue
            }
            Log-Bg ("[-] UWP Kaldiriliyor: " + (Decode-Bg $item.Name))
            $lastError = ""
            $removedAny = $false

            # 1) Once gecerli kullanicinin kaydi. 0x80070002 hatasinin en sik nedeni:
            #    paket baska bir kullanici icin kayitli gorunur ama dosyalari yoktur.
            foreach ($pkg in $currentUserPkgs) {
                try {
                    Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop
                    $removedAny = $true
                } catch {
                    if (-not $lastError) {
                        # Exception.Message bazi dillerde yalnizca "Kaldirma basarisiz oldu"
                        # der; HRESULT ve ic hata metni 0x80070002 teshisi icin gerekli.
                        $errText = $_.Exception.ToString()
                        try { $errText = ("0x{0:X8} " -f $_.Exception.HResult) + $errText } catch {}
                        $lastError = $errText
                    }
                }
            }

            # 2) Tum kullanicilar icin kayitli kopyalar.
            foreach ($pkg in $present) {
                try {
                    Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                    $removedAny = $true
                } catch {
                    if (-not $lastError) {
                        $errText = $_.Exception.ToString()
                        try { $errText = ("0x{0:X8} " -f $_.Exception.HResult) + $errText } catch {}
                        $lastError = $errText
                    }
                }
            }

            # 3) Provisioned (yeni kullanicilara otomatik kurulacak) kopyayi da temizle.
            $provs = @()
            try {
                $provs = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop |
                    Where-Object { $_.DisplayName -like $item.Pkg -or $_.PackageName -like $item.Pkg })
            } catch {
                $provs = @()
            }
            foreach ($prov in $provs) {
                try {
                    Remove-AppxProvisionedPackage -Online -PackageName $prov.PackageName -ErrorAction Stop | Out-Null
                    $removedAny = $true
                } catch {
                    if (-not $lastError) {
                        $errText = $_.Exception.ToString()
                        try { $errText = ("0x{0:X8} " -f $_.Exception.HResult) + $errText } catch {}
                        $lastError = $errText
                    }
                }
            }

            $remaining = @()
            try {
                $remaining = @(Get-AppxPackage -AllUsers -Name $item.Pkg -ErrorAction Stop)
            } catch {
                $remaining = @(Get-AppxPackage -Name $item.Pkg -ErrorAction SilentlyContinue)
            }
            if ($remaining.Count -eq 0) {
                $okCount++
                Log-Bg ("[OK] Kaldirildi: " + (Decode-Bg $item.Name))
            } else {
                $failCount++
                Log-Bg ("[!] Kaldirilamadi: " + (Decode-Bg $item.Name))
                if ($lastError) {
                    $shortErr = @($lastError -split "\r?\n")[0]
                    Log-Bg ("    Neden: " + $shortErr)
                }
                if ($currentUserPkgs.Count -eq 0) {
                    Log-Bg ("[i] Bu paket yalnizca baska kullanici(lar) icin kayitli; sizin hesabinizda zaten kurulu degil. Kaldirmak icin o kullanici hesabiyla giris yapin veya Ayarlar > Uygulamalar uzerinden kaldirin.")
                } elseif ($lastError -match '0x80070002|0x80073CFA|0x80073CF9|0x80073D02') {
                    Log-Bg ("[i] Paket kayit dosyalari eksik/bozuk gorunuyor. Ayarlar > Uygulamalar > Yuklu uygulamalar uzerinden kaldirin; surerse 'DISM /Online /Cleanup-Image /RestoreHealth' calistirin.")
                }
            }
        }
        if ($failCount -eq 0) {
            Log-Bg ("[OK] UWP temizligi tamamlandi: $okCount kaldirildi, $absentCount zaten yoktu.")
        } else {
            Log-Bg ("[!] Bloatware temizligi tamamlandi: $okCount kaldirildi, $absentCount zaten yoktu, $failCount basarisiz.")
        }
    }
})

$script:BtnReinstallBloatware.Add_Click({
    $sel = @()
    foreach ($cb in $script:BloatCheckboxes.Values) {
        if ($cb.IsChecked -eq $true -and -not [string]::IsNullOrWhiteSpace($cb.Tag.StoreId)) {
            $sel += $cb.Tag
        }
    }
    $sel = @($sel)
    if ($sel.Count -eq 0) {
        Write-UiLog (Decode-U "[!] Geri yuklenecek StoreId destekli en az 1 paket secin.")
        return
    }
    Start-BackgroundTask "Secili UWP paketleri Microsoft Store uzerinden kuruluyor..." @{ Items = $sel } {
        param($p)
        if (-not (Test-WingetAvailable)) {
            Log-Bg "[!] winget bulunamadi. Microsoft Store'dan 'App Installer' paketini guncelleyin."
            return
        }
        $okCount = 0
        $failCount = 0
        foreach ($item in @($p.Items)) {
            Log-Bg ("[+] Yeniden Kuruluyor: " + (Decode-Bg $item.Name))
            winget install --id $item.StoreId --source msstore --silent --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -eq 0) {
                $okCount++
                Log-Bg ("[OK] Yeniden kuruldu: " + (Decode-Bg $item.Name))
            } else {
                $failCount++
                Log-Bg ("[!] Yeniden kurulamadi (Cikis Kodu: $LASTEXITCODE): " + (Decode-Bg $item.Name))
            }
        }
        if ($failCount -eq 0) {
            Log-Bg "[OK] Secili UWP paketleri geri yuklendi."
        } else {
            Log-Bg ("[!] Geri yukleme tamamlandi: $okCount basarili, $failCount basarisiz.")
        }
    }
})