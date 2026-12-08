# =====================================================================
# temiz_kurulum.ps1  -  Temiz kurulum testi / veritabanını sıfırdan kurma
# Mentorluk Programı Yönetim Sistemi (BSM211 VTYS)
#
# Ne yapar: Veritabanını SIFIRDAN oluşturur, sql\ klasöründeki 01..05
# betiklerini sırayla çalıştırır, ilk hatada durur (ON_ERROR_STOP).
#   * Varsayılan: "MentorlukTest" açılır, test bitince silinir.
#     Asıl veritabanına ("MentorlukProgrami") dokunulmaz.
#   * -Veritabani MentorlukProgrami -Sakla : asıl veritabanını örnek veriyle
#     baştan kurar (savunmadan önce demo verisini tazelemek için).
#
# Çalıştırma (proje klasöründe, PowerShell):
#   powershell -ExecutionPolicy Bypass -File .\temiz_kurulum.ps1
#   powershell -ExecutionPolicy Bypass -File .\temiz_kurulum.ps1 -Veritabani MentorlukProgrami -Sakla
#
# Not: Ekrana yazılan iletiler bilerek Türkçe karaktersizdir; dosya başka bir
# kodlamayla kaydedilse bile Windows PowerShell 5.1 bozmadan gösterir.
# =====================================================================
param(
    [string]$Veritabani = "MentorlukTest",   # kurulacak veritabanının adı
    [switch]$Sakla                           # verilirse sonda veritabanı silinmez
)

Set-Location $PSScriptRoot            # sql\ klasörü bu dosyanın yanında aranır
chcp 65001 | Out-Null                 # konsol UTF-8: testlerin Türkçe çıktısı bozulmasın
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }   # PowerShell psql çıktısını da UTF-8 okusun (chcp tek başına yetmedi)
$env:PGCLIENTENCODING = "UTF8"        # psql istemci kodlaması (01'deki SET ile aynı amaç)
$env:PGOPTIONS = "-c client_min_messages=warning"   # NOTICE bilgilerini gizle; ERROR yine görünür

# psql PATH'te değilse PostgreSQL 17'nin varsayılan kurulum yolu denenir
$psql = "psql"
if (-not (Get-Command psql -ErrorAction SilentlyContinue)) {
    $psql = "C:\Program Files\PostgreSQL\17\bin\psql.exe"
}

# Test veritabanı dışında bir ad verildiyse (asıl veritabanı) önce onay iste
if ($Veritabani -ne "MentorlukTest") {
    $cevap = Read-Host "$Veritabani silinip ornek veriyle yeniden kurulacak. Devam? (e/h)"
    if ($cevap -ne "e") { exit 0 }
}

# Şifre bir kez sorulur ve betiğe YAZILMAZ (depo herkese açılabilir)
if (-not $env:PGPASSWORD) {
    $guvenli = Read-Host "postgres kullanicisinin sifresi" -AsSecureString
    $env:PGPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($guvenli))
}

# 1) Veritabanını sıfırdan oluştur.
#    Komutlar psql'e -c ile değil stdin'den verilir: Windows PowerShell 5.1,
#    -c içindeki çift tırnakları ("MentorlukTest") psql'e bozuk iletiyor.
#    WITH (FORCE): açık bağlantı varsa (ör. Valentina) kapatıp siler (PostgreSQL 13+).
@"
DROP DATABASE IF EXISTS "$Veritabani" WITH (FORCE);
CREATE DATABASE "$Veritabani" ENCODING 'UTF8' LC_COLLATE 'tr-TR' LC_CTYPE 'tr-TR' TEMPLATE template0;
"@ | & $psql -U postgres -d postgres -v ON_ERROR_STOP=1 -q
if ($LASTEXITCODE -ne 0) {
    Write-Host "Veritabani olusturulamadi (sifre ya da tr-TR yerel ayari?)." -ForegroundColor Red
    exit 1
}

# 2) Betikleri sırayla çalıştır. ON_ERROR_STOP=1: ilk hatada psql durur ve
#    0 dışında bir çıkış kodu döner; bunu $LASTEXITCODE ile yakalıyoruz.
#    01-04'ün sorgu çıktıları (setval sonuçları) gizlenir; hata mesajları yine görünür.
#    05'in sonuç tablosu gösterilir. -P pager=off: psql uzun tabloda "-- More --"
#    deyip tuş beklemesin (Windows'ta varsayılan sayfalayıcı "more").
foreach ($b in "01_tablolar", "02_veriler", "03_fonksiyonlar", "04_tetikleyiciler", "05_testler") {
    Write-Host ""
    Write-Host "== $b.sql" -ForegroundColor Cyan
    if ($b -eq "05_testler") {
        & $psql -U postgres -d $Veritabani -v ON_ERROR_STOP=1 -q -P pager=off -f "sql\$b.sql"
    } else {
        & $psql -U postgres -d $Veritabani -v ON_ERROR_STOP=1 -q -f "sql\$b.sql" | Out-Null
    }
    if ($LASTEXITCODE -ne 0) {
        Write-Host "HATA: $b.sql calisirken durdu. $Veritabani incelemek icin birakildi." -ForegroundColor Red
        exit 1
    }
}
Write-Host ""
Write-Host "Kontrol: 05 tablosunun son satiri '33 gecti / 0 kaldi' olmali." -ForegroundColor Yellow

# 3) Test veritabanı silinir; -Sakla verildiyse bırakılır
if ($Sakla) {
    Write-Host "KURULUM TAMAM: $Veritabani ornek veriyle hazir." -ForegroundColor Green
} else {
    @"
DROP DATABASE "$Veritabani" WITH (FORCE);
"@ | & $psql -U postgres -d postgres -q
    Write-Host "TEMIZ KURULUM BASARILI: 01-05 hatasiz calisti, $Veritabani silindi." -ForegroundColor Green
}
