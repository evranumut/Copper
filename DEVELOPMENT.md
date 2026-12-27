# PETRA

## Derleme

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File .\compile.ps1
```

Çıktı: `UmutEvranTools.ps1`

Derleme, `scripts\modules.psd1` içindeki sıraya göre modülleri tek dosyada birleştirir ve şunları doğrular:

- `scripts\uet.pas.cmd` mevcut ve boş değil
- Modüllerin tamamı mevcut, tekrarsız ve yükleme sırası geçerli
- Modüllerde geçersiz `(if ...)` kalıbı yok (`$(if ...)` olmalı)
- `config\*.json` dosyaları geçerli JSON ve gömülen here-string'leri erken kapatmıyor
- `xaml\input.xaml` ayrıştırılabiliyor
- `assets\logo.ico` geçerli bir ICO ise base64 olarak tek dosyaya gömülüyor (16–128 px kareler)
- Üretilen dosyada PowerShell sözdizimi hatası yok
- Çıktı %100 ASCII ve ASCII dönüşümünde karakter kaybı yok

Doğrulama başarısız olursa eski çalışan `UmutEvranTools.ps1` korunur.

Derleyip hemen çalıştırmak için:

```powershell
.\compile.ps1 -Run
```

## Geliştirme

Tek dosya derlemeden, modülleri doğrudan diskten çalıştırmak için:

```powershell
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File .\scripts\main.ps1
```

`scripts\main.ps1` bir geliştirme yükleyicisidir: `config\*.json`, `xaml\input.xaml`,
`scripts\uet.pas.cmd` ve `assets\logo.ico` dosyalarını diskten okur, ardından
`scripts\modules.psd1` sırasıyla modülleri yükler. Yayın için her zaman `compile.ps1`
kullanılmalıdır.

## Yayınlama

```powershell
.\Deploy.ps1
```

`Deploy.ps1` sırasıyla:

1. Derler ve çıktıyı doğrular (boyut + ASCII)
2. Arayüzü açar ve test onayı ister
3. Onay verilmezse GitHub'a hiçbir şey yüklemez
4. `git add`, `git commit` ve `git push` adımlarının çıkış kodlarını kontrol eder

Yayın listesi `Stage-Release.ps1` içinde tanımlıdır. Listede olmayan bir değişiklik önceden hazırlanmışsa yayın durur. Her yeni derlemede Worker'ın beklediği SHA-256 değeri değişebilir. GitHub güncellendikten sonra aynı derlemenin `release.json` dosyasıyla Worker'ı yayınlayın. İki sürüm eşleşene kadar Worker indirmeyi reddeder.

```powershell
npx wrangler deploy
```

## Testler

Derlemeden sonra Windows PowerShell ve Node.js 22.12+ ile çalıştırın. Testler Windows özelliklerini değiştirmez ve dış sunucuya bağlanmaz.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-Petra.ps1
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File .\tests\Test-Home.ps1
node tests/worker.mjs
```
