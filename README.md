# PETRA

Windows 10/11 için PowerShell + WPF tabanlı, tek dosyaya derlenen sistem yönetim ve kurulum aracı.

## İlk kullanım

1. **Genel Bakış → Şimdi tara** ile katalogdaki kurulu ve güncellenebilir paketleri kontrol edin. Sayılar winget çıktısında kimliği eşleşen paketleri kapsar. Eski taramalar veya kesilmiş paket kimlikleri eksik sonuç verebilir.
2. **Uygulama Kurulumu** ekranında bir karta sağ tıklayarak favorilere ekleyin veya winget paket bilgilerini açın. Listeyi kaydetme ve açma işlemleri yalnızca uygulama seçimlerini taşır. Liste açmak mevcut seçimlere ekleme yapar.
3. Seçili uygulamaları kurmadan, kaldırmadan veya güncellemeden önce işlem listesini inceleyin. Kurulum öncesi tarama zaten kurulu paketleri atlar. **Sırayı durdur** çalışan yükleyicinin bitmesini bekler. **Hataları yeniden dene** yalnızca hatalı paketleri tekrar sıraya alır. Sistem genelindeki **Tümünü güncelle** tek bir winget komutudur.
4. **Genel Bakış** altında disk, pil, sürücüler, Windows hata günlükleri ve ağ ölçümleri yer alır. Hız ölçümü Cloudflare üzerinden 5 MB indirir. DNS testi ayarları değiştirmez. Temizlik yalnızca TEMP kökündeki yedi günden eski .tmp dosyalarını listeler. Kalıcı silme için ayrı onay gerekir.

İşlem geçmişi, tercihler ve desteklenen ayarların yedekleri yerel olarak `%LOCALAPPDATA%\PETRA` altında saklanır. Raporlar ve günlükler cihaz adları ve dosya yolları içerebilir. Paylaşmadan önce inceleyin.

12 tek değerli kayıt defteri ayarında PETRA ilk değişiklik öncesindeki değeri saklar. Geri alma başarılı olunca ilgili yedek kaldırılır. **Belirsiz** değerin bulunamadığını veya okunamadığını, **Elle kontrol** ise otomatik ölçüm olmadığını gösterir. Risk etiketleri yol göstericidir. Bu yedekler sistem geri yükleme noktasının yerini tutmaz.

İsteğe bağlı açılış kontrolü GitHub'daki yayın özetiyle çalıştırılan dosyayı karşılaştırır. Farklı bir sürüm daha eski olabilir. İndirilen dosya SHA-256 kontrolünden sonra yeni bir dosyaya kaydedilir. Kendiliğinden çalıştırılmaz.

## Lisans Yönetimi

**Durumu tara** Windows sürümünü, Office kurulumlarını, yerel lisans kayıtlarını, hizmetleri ve son yedi gündeki yazılım koruma hatalarını gösterir. Rapor ürün anahtarlarını içermez. Microsoft 365 abonelik durumunu Office içindeki **Dosya → Hesap** ekranından kontrol edin.

**WMI doğrula** yalnızca tutarlılık kontrolü yapar. **DISM ve SFC onarımı** ayrı onayla çalışır ve sistem dosyalarını değiştirebilir. **Günlükleri yedekle** CBS ve DISM günlüklerini seçilen konumda yeni bir klasöre kopyalar. Bu günlükler kişisel dosya yolları içerebilir.

Windows ürün anahtarı ve sürüm işlemleri için Windows Ayarları, abonelik yönetimi için Microsoft hesabı açılır. Office onarım seçenekleri yüklü uygulamalar sayfasına yönlendirir. Yeni sekme mevcut CMD aracından bağımsızdır.

## Özellikler

- 280 uygulama için winget/MS Store kurulum, kaldırma ve güncelleme
- 65 tweak, 14 Windows özelliği ve 50 bloatware paketi
- İki tema: **Solar Eclipse** (varsayılan) ve **Deep Ocean**; sağ üstteki simgeden seçilir
- Tema tercihi `%LOCALAPPDATA%\PETRA\settings.json` içinde saklanır
- Canlı arama (`Ctrl+F` ile odağa alınır) ve kategori filtreleri
- Sistem ayarları profilleri arasında geçiş yaparken elle yapılan seçimler korunur
- Tweak'leri geri alma (undo), sistem onarımı ve yapılandırma dışa/içe aktarma
- Konsol kayıtlarını metin dosyasına aktarma ("Konsolu Kaydet")
- Tek dosya çıktısı `UmutEvranTools.ps1` ve SHA-256 kaydı `release.json`

## Komut satırı paketleri

Bu paketler yalnızca komut satırından kullanılabilir.

| Paket | İçerik | Komut satırı |
|---|---|---|
| Standart | Chrome, 7-Zip, VLC, SumatraPDF, LibreOffice, Everything, ShareX | `standart` |
| Oyuncu | Steam, Epic Games Launcher, Discord, 7-Zip, Visual C++ çalışma zamanları (x64 ve x86) | `oyuncu` |
| Geliştirici | VS Code, Git, GitHub CLI, Node.js LTS, Python 3.13, Windows Terminal, PowerShell, 7-Zip | `gelistirici` |

Komut satırında paket adı verilirse kurulum doğrudan başlar. Örneğin `.\UmutEvranTools.ps1 oyuncu` Oyuncu paketini kurar.

## Gereksinimler

- Windows 10 veya Windows 11
- PowerShell 5.1 (Windows PowerShell)
- Yönetici hakları (araç gerekirse kendini yükseltir)
- `winget` / App Installer (uygulama kurulumları için)
- İnternet bağlantısı (uygulama ve ikon indirmeleri için)

[Geliştirme ve testler](DEVELOPMENT.md)

## Proje Yapısı

```text
compile.ps1            # Tek dosya derleyici (manifest tabanlı birleştirme)
Deploy.ps1             # Derle + test + GitHub'a gönder
Setup-GitHub.ps1       # Sıfırdan repo kurulumu
worker.js              # Cloudflare Worker (GitHub raw proxy)
wrangler.toml          # Worker yapılandırması
scripts/main.ps1       # Geliştirme yükleyicisi (modülleri dot-source eder)
scripts/modules.psd1   # Modül yükleme sırası
scripts/core/*.ps1     # Çekirdek: tema, bağlama, arka plan, durum/gezinme
scripts/tabs/*.ps1     # Sekme mantığı (uygulamalar, tweak, özellik, bloatware, araçlar, config)
scripts/uet.pas.cmd    # Gömülen AIO komut dosyası
xaml/input.xaml        # Arayüz
assets/logo.ico        # Uygulama / pencere logosu (16–128 px, derlemede gömülür)
config/*.json          # Uygulama, tweak, özellik ve bloatware verileri
UmutEvranTools.ps1     # Üretilen tek dosya çıktı
```

## Güvenlik Notları

- Tweak veya bloatware işlemlerinden önce **Sistem Geri Yükleme Noktası** oluşturun.
- Bazı işlemler (Edge/OneDrive kaldırma, servis kapatma, bloatware silme) tam olarak geri alınamaz.
- Bloatware ve UWP öğeleri varsayılan olarak seçili gelmez; silmeden önce listeyi gözden geçirin.
- Şüpheli/hatalı tweak değişikliklerini geri almak için **Sistem ve Gelişmiş Tweaks** sekmesindeki "Geri Al" akışını kullanın.
- Aracı yalnızca güvendiğiniz bir kaynaktan indirilen güncel sürümle çalıştırın.
- PETRA'nın kopyaladığı komut yalnızca açık sürümün SHA-256 değeriyle eşleşen içeriği çalıştırır. Yeni bir sürüm için güvenilir kaynaktan yeni komut alın. SHA-256 tek başına yayıncı kimliğini doğrulamaz.
- Windows özelliklerini kapatırken yalnızca seçili ana özellikler hedeflenir. Kurulumda kullanılan ek bağımlılıklar korunur.
