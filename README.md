# Fırsat Eşitliği Mentorluk Programı Yönetim Sistemi

BSM211 Veritabanı Yönetim Sistemleri dersi dönem projesi (Sakarya Üniversitesi, 2026 Güz). Hazırlayan: Abdullah Sait Avcı.

İmkânları sınırlı okullardaki öğrencileri dönemlik programlarda gönüllü mentorlarla eşleştiren bir programın başvuru, eşleşme, görüşme, hedef, sertifika ve destek kayıtlarını tutar. Önce PostgreSQL veritabanı kuruldu (Database-First), Streamlit uygulaması bu hazır şemaya bağlanır ve tablo üretmez. Örnek veriler kurgusaldır.

## İçindekiler

| Yol | Ne var |
|---|---|
| `sql/00_veritabani.sql` | `MentorlukProgrami` veritabanını oluşturur (UTF-8, tr-TR sıralama) |
| `sql/01_tablolar.sql` | 17 tablo, anahtarlar, kısıtlar, kalıtım (Kisi → Ogrenci / Mentor) |
| `sql/02_veriler.sql` | Örnek veri |
| `sql/03_fonksiyonlar.sql` | 3 fonksiyon ve 1 saklı yordam |
| `sql/04_tetikleyiciler.sql` | 5 tetikleyici (T1–T5) |
| `sql/05_testler.sql` | 33 olumlu ve olumsuz test |
| `app.py`, `db.py`, `ekran_*.py` | Streamlit uygulaması (5 ekran) |
| `temiz_kurulum.ps1` | Veritabanını sıfırdan kurup 01–05 betiklerini sırayla çalıştırır |
| `docs/` | VB diyagramı |

## Gerekenler

PostgreSQL 17, Python 3.13 ve Windows PowerShell. Veritabanı Türkçe sıralama için `tr-TR` yerel ayarıyla oluşturulur.

## Kurulum

1. **Veritabanını kur.** Proje klasöründe PowerShell'de çalıştır. Betik `postgres` kullanıcısının şifresini sorar, şifre dosyaya yazılmaz:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\temiz_kurulum.ps1 -Veritabani MentorlukProgrami -Sakla
   ```

   Betik `MentorlukProgrami` veritabanını silip yeniden oluşturur (önce onay ister), `sql/` klasöründeki 01–05 betiklerini sırayla çalıştırır ve ilk hatada durur. Sonda 05 testlerinin özeti "33 gecti / 0 kaldi" olmalıdır. Parametresiz çalıştırılırsa `MentorlukTest` adlı geçici bir veritabanı kurar, deneyip siler.

2. **Python ortamını hazırla:**

   ```powershell
   python -m venv .venv
   .\.venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```

3. **Bağlantı bilgisini yaz.** `.streamlit/secrets.toml` dosyasını oluştur (bu dosya depoya girmez, `.gitignore` engeller):

   ```toml
   [db]
   host = "localhost"
   port = 5432
   dbname = "MentorlukProgrami"
   user = "postgres"
   password = "kendi-sifren"
   ```

4. **Uygulamayı çalıştır:**

   ```powershell
   streamlit run app.py
   ```

## Veritabanı nesneleri uygulamada nerede çağrılıyor

| Nesne | Ekran |
|---|---|
| `ogrenciEkle` (fonksiyon) | Öğrenciler → Ekle |
| `uygunMentorlar` (fonksiyon) | Başvuru ve Eşleştirme → Eşleştir |
| `donemRaporu` (fonksiyon) | Dönem Raporu |
| `eslestir` (saklı yordam) | Başvuru ve Eşleştirme → Eşleştir |
| T1–T5 (tetikleyiciler) | Eşleştirme, görüşme, hedef ve başvuru işlemlerinde kendiliğinden çalışır; T4'ün yazdığı kayıtlar İşlem Günlüğü ekranında görünür |

Tüm sorgular parametrelidir (`%s`); kullanıcı girdisi SQL metnine eklenmez.
