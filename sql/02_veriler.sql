-- =====================================================================
-- 02_veriler.sql
-- Fırsat Eşitliği Mentorluk Programı Yönetim Sistemi (BSM211 VTYS)
-- Amaç      : Örnek veri. Uygulama ekranlarını ve savunma gösterimini besler.
-- Önkoşul   : 01_tablolar.sql çalışmış olmalı (17 tablo).
-- Sıra      : Yabancı anahtar sırasına göre: Il -> Okul -> Kurum -> Kisi ->
--             Ogrenci/Mentor -> Alan -> MentorAlan/OgrenciAlan -> Donem ->
--             Basvuru -> Eslesme -> Gorusme -> Hedef -> Sertifika -> Destek.
--
-- ÖNEMLİ - Bu betik tetikleyicilerden ÖNCE çalışır (03/04 sonra gelir).
-- Tetikleyiciler bu satırlar için çalışmayacağı için tutarlılığı veriyi
-- yazarken biz sağlıyoruz:
--   * Eslesme.gorusmeSayisi = o eşleşmenin Gorusme satırı sayısı (İK-08, T3).
--   * "Tamamlandı" eşleşmelerin en az 4 görüşmesi vardır (E2, K-07).
--   * Aynı mentorun görüşmeleri aynı güne düşmez (zaman çakışması yok, E3/T2).
--   * Aktif eşleşme sayısı mentorun kapasitesini aşmaz (İK-24, T1).
--   * Her mentorun en az bir uzmanlık alanı vardır (İK-19).
--   * "Eşleşti" başvurusunun aynı dönemde eşleşmesi vardır (İK-21).
--   * Kisi.ogrenciMi / mentorMu bayrakları Ogrenci / Mentor satırlarıyla uyumludur.
-- Tüm kişiler, kurumlar ve e-posta adresleri kurgusaldır.
--
-- Anahtarlar bilerek açıkça yazılmıştır (SERIAL'e güvenmeyip FK'leri okunur
-- kılmak için). Sonda sayaçlar (sequence) en büyük değere çekilir; böylece
-- uygulamadan yapılan INSERT'ler çakışmaz.
-- =====================================================================

SET client_encoding TO 'UTF8';

-- 1) Il
INSERT INTO "Il" ("ilNo", "ilAdi") VALUES
    (1, 'Sakarya'),
    (2, 'Ankara'),
    (3, 'İstanbul'),
    (4, 'İzmir'),
    (5, 'Van'),
    (6, 'Kars'),
    (7, 'Diyarbakır'),
    (8, 'Şanlıurfa'),
    (9, 'Erzurum'),
    (10, 'Trabzon');

-- 2) Okul
INSERT INTO "Okul" ("okulNo", "ilNo", "okulAdi", "okulTuru") VALUES
    (1, 5, 'Van Cumhuriyet Anadolu Lisesi', 'Lise'),
    (2, 6, 'Kars Fen Lisesi', 'Lise'),
    (3, 7, 'Diyarbakır Anadolu Lisesi', 'Lise'),
    (4, 8, 'Şanlıurfa Mesleki ve Teknik Anadolu Lisesi', 'Lise'),
    (5, 9, 'Atatürk Üniversitesi', 'Üniversite'),
    (6, 1, 'Sakarya Üniversitesi', 'Üniversite'),
    (7, 10, 'Karadeniz Teknik Üniversitesi', 'Üniversite');

-- 3) Kurum (mentorların çalıştığı kurgusal kurumlar)
INSERT INTO "Kurum" ("kurumNo", "kurumAdi", "sektor") VALUES
    (1, 'Örnek Yazılım A.Ş.', 'Bilişim'),
    (2, 'Örnek Şehir Hastanesi', 'Sağlık'),
    (3, 'Örnek Hukuk Bürosu', 'Hukuk'),
    (4, 'Örnek Makine Sanayi Ltd.', 'Üretim');

-- 4) Kisi  (1-7 mentor, 7-19 öğrenci)
-- kisiNo 7 hem mentor hem öğrenci: kalıtımın ÇAKIŞAN (O) olduğunu gösterir.
INSERT INTO "Kisi" ("kisiNo", "ilNo", "adi", "soyadi", "dogumTarihi", "ePosta", "telefon", "ogrenciMi", "mentorMu") VALUES
    (1, 2, 'Ece', 'Tan', '1990-03-12', 'ece.tan@ornek.org', '0532 000 00 01', FALSE, TRUE),
    (2, 3, 'Murat', 'Aydın', '1984-07-30', 'murat.aydin@ornek.org', '0532 000 00 02', FALSE, TRUE),
    (3, 4, 'Selin', 'Korkmaz', '1988-11-05', 'selin.korkmaz@ornek.org', NULL, FALSE, TRUE),
    (4, 1, 'Burak', 'Yıldız', '1986-01-19', 'burak.yildiz@ornek.org', '0532 000 00 04', FALSE, TRUE),
    (5, 3, 'Zeynep', 'Acar', '1979-09-23', 'zeynep.acar@ornek.org', NULL, FALSE, TRUE),
    (6, 2, 'Kerem', 'Şahin', '1992-05-02', 'kerem.sahin@ornek.org', '0532 000 00 06', FALSE, TRUE),
    (7, 1, 'Deniz', 'Arslan', '2004-04-17', 'deniz.arslan@ornek.org', '0532 000 00 07', TRUE, TRUE),
    (8, 5, 'Aylin', 'Demir', '2008-02-14', 'aylin.demir@ornek.org', NULL, TRUE, FALSE),
    (9, 6, 'Mehmet', 'Kaya', '2007-06-09', 'mehmet.kaya@ornek.org', NULL, TRUE, FALSE),
    (10, 7, 'Fatma', 'Çelik', '2009-12-21', 'fatma.celik@ornek.org', NULL, TRUE, FALSE),
    (11, 8, 'Emre', 'Yılmaz', '2008-08-30', 'emre.yilmaz@ornek.org', '0541 000 00 11', TRUE, FALSE),
    (12, 5, 'Hatice', 'Öztürk', '2007-03-03', 'hatice.ozturk@ornek.org', NULL, TRUE, FALSE),
    (13, 9, 'Yusuf', 'Koç', '2005-10-11', 'yusuf.koc@ornek.org', '0541 000 00 13', TRUE, FALSE),
    (14, 10, 'Merve', 'Polat', '2004-01-26', 'merve.polat@ornek.org', NULL, TRUE, FALSE),
    (15, 6, 'Ahmet', 'Güneş', '2010-05-18', 'ahmet.gunes@ornek.org', NULL, TRUE, FALSE),
    (16, 7, 'Elif', 'Bozkurt', '2008-09-07', 'elif.bozkurt@ornek.org', NULL, TRUE, FALSE),
    (17, 8, 'Can', 'Aksoy', '2007-07-15', 'can.aksoy@ornek.org', NULL, TRUE, FALSE),
    (18, 9, 'Rabia', 'Er', '2006-11-28', 'rabia.er@ornek.org', '0541 000 00 18', TRUE, FALSE),
    (19, 5, 'Osman', 'Tunç', '2009-04-04', 'osman.tunc@ornek.org', NULL, TRUE, FALSE);

-- 5) Ogrenci (kisiNo, okulNo, sinif)
INSERT INTO "Ogrenci" ("kisiNo", "okulNo", "sinif") VALUES
    (7, 6, 4),
    (8, 1, 11),
    (9, 2, 12),
    (10, 3, 10),
    (11, 4, 11),
    (12, 1, 12),
    (13, 5, 2),
    (14, 7, 3),
    (15, 2, 9),
    (16, 3, 11),
    (17, 4, 12),
    (18, 5, 1),
    (19, 1, 10);

-- 6) Mentor (kisiNo, kurumNo, unvan, kapasite). kurumNo NULL = kurumu olmayan mentor (İK-18)
INSERT INTO "Mentor" ("kisiNo", "kurumNo", "unvan", "kapasite") VALUES
    (1, 1, 'Yazılım Mühendisi', 3),
    (2, 2, 'Doktor', 2),
    (3, 3, 'Avukat', 2),
    (4, 4, 'Makine Mühendisi', 3),
    (5, NULL, 'Öğretmen', 1),
    (6, 1, 'Veri Bilimci', 2),
    (7, NULL, 'Öğrenci Mentor', 1);

-- 7) Alan
INSERT INTO "Alan" ("alanNo", "alanAdi") VALUES
    (1, 'Yazılım'),
    (2, 'Veri Bilimi'),
    (3, 'Tıp'),
    (4, 'Hukuk'),
    (5, 'Makine Mühendisliği'),
    (6, 'Eğitim'),
    (7, 'Girişimcilik'),
    (8, 'Tasarım');

-- 8) MentorAlan (mentorNo, alanNo, deneyimYili) - her mentorun en az bir alanı var (İK-19)
INSERT INTO "MentorAlan" ("mentorNo", "alanNo", "deneyimYili") VALUES
    (1, 1, 8),
    (1, 7, 4),
    (2, 3, 15),
    (3, 4, 10),
    (4, 5, 12),
    (4, 7, 3),
    (5, 6, 9),
    (6, 2, 6),
    (6, 1, 5),
    (7, 1, 2);

-- 9) OgrenciAlan (ogrenciNo, alanNo)
INSERT INTO "OgrenciAlan" ("ogrenciNo", "alanNo") VALUES
    (7, 4),
    (8, 1),
    (9, 3),
    (10, 4),
    (11, 5),
    (12, 1),
    (12, 8),
    (13, 2),
    (14, 2),
    (14, 1),
    (15, 6),
    (16, 1),
    (17, 3),
    (18, 7),
    (19, 5);

-- 10) Donem
INSERT INTO "Donem" ("donemNo", "donemAdi", "baslangicTarihi", "bitisTarihi") VALUES
    (1, '2025 Güz', '2025-09-15', '2026-01-31'),
    (2, '2026 Güz', '2026-09-14', '2027-01-29');

-- 11) Basvuru (basvuruNo, ogrenciNo, donemNo, basvuruTarihi, durum)
-- 4 = Emre'nin 2025 başvurusu: kabul edildi, eşleşme sonra iptal oldu (durum 'Kabul' kaldı).
-- 14 = Osman: kabul edilmiş ama henüz eşleşmemiş -> eslestir yordamının demo adayı.
-- 12, 13 = Beklemede (T4 / durum güncelleme demosu), 15 = Red.
INSERT INTO "Basvuru" ("basvuruNo", "ogrenciNo", "donemNo", "basvuruTarihi", "durum") VALUES
    (1, 8, 1, '2025-09-20', 'Eşleşti'),
    (2, 9, 1, '2025-09-21', 'Eşleşti'),
    (3, 10, 1, '2025-09-22', 'Eşleşti'),
    (4, 11, 1, '2025-09-25', 'Kabul'),
    (5, 11, 2, '2026-09-18', 'Eşleşti'),
    (6, 12, 2, '2026-09-18', 'Eşleşti'),
    (7, 13, 2, '2026-09-19', 'Eşleşti'),
    (8, 14, 2, '2026-09-20', 'Eşleşti'),
    (9, 15, 2, '2026-09-21', 'Eşleşti'),
    (10, 7, 2, '2026-09-21', 'Eşleşti'),
    (11, 16, 2, '2026-09-22', 'Eşleşti'),
    (12, 17, 2, '2026-11-20', 'Beklemede'),
    (13, 18, 2, '2026-11-25', 'Beklemede'),
    (14, 19, 2, '2026-11-02', 'Kabul'),
    (15, 9, 2, '2026-09-30', 'Red');

-- 12) Eslesme (eslesmeNo, ogrenciNo, mentorNo, donemNo, eslesmeTarihi, durum, gorusmeSayisi)
-- gorusmeSayisi değerleri bir sonraki tablodaki Gorusme satır sayılarıyla birebir aynıdır.
-- 6 numaralı eşleşme tam 4 görüşmeli: "Tamamlandı" yapılabilir (E2 olumlu test adayı).
-- 9 numaralı eşleşmede 1 görüşme var: "Tamamlandı" yapılamaz (E2 olumsuz test adayı).
-- Kapasite: Zeynep (5) ve Deniz (7) kapasitesi 1 ve doludur; Kerem (6) kapasitesi 2 ve doludur.
INSERT INTO "Eslesme" ("eslesmeNo", "ogrenciNo", "mentorNo", "donemNo", "eslesmeTarihi", "durum", "gorusmeSayisi") VALUES
    (1, 8, 1, 1, '2025-10-01', 'Tamamlandı', 5),
    (2, 9, 2, 1, '2025-10-01', 'Tamamlandı', 4),
    (3, 10, 3, 1, '2025-10-02', 'Tamamlandı', 4),
    (4, 11, 4, 1, '2025-10-03', 'İptal', 1),
    (5, 11, 4, 2, '2026-09-25', 'Aktif', 3),
    (6, 12, 1, 2, '2026-09-25', 'Aktif', 4),
    (7, 13, 6, 2, '2026-09-26', 'Aktif', 2),
    (8, 14, 6, 2, '2026-09-27', 'Aktif', 3),
    (9, 15, 5, 2, '2026-09-28', 'Aktif', 1),
    (10, 7, 3, 2, '2026-09-28', 'Aktif', 2),
    (11, 16, 7, 2, '2026-09-29', 'Aktif', 1);

-- 13) Gorusme (eslesmeNo, siraNo, tarihSaat, sureDk, tur, kisaNot)
-- Her görüşme ayrı bir güne düşer; dolayısıyla aynı mentorun görüşmeleri çakışmaz.
INSERT INTO "Gorusme" ("eslesmeNo", "siraNo", "tarihSaat", "sureDk", "tur", "kisaNot") VALUES
    (1, 1, '2025-10-06 15:00:00', 60, 'Yüz yüze', 'Tanışma ve hedef belirleme'),
    (1, 2, '2025-10-11 16:00:00', 40, 'Çevrim içi', 'Özgeçmiş gözden geçirildi'),
    (1, 3, '2025-10-16 14:00:00', 30, 'Yüz yüze', 'Kaynak önerileri paylaşıldı'),
    (1, 4, '2025-10-21 15:00:00', 45, 'Çevrim içi', NULL),
    (1, 5, '2025-10-26 16:00:00', 60, 'Yüz yüze', 'İlerleme değerlendirmesi'),
    (2, 1, '2025-10-31 15:00:00', 40, 'Çevrim içi', 'Tanışma ve hedef belirleme'),
    (2, 2, '2025-11-05 16:00:00', 30, 'Yüz yüze', 'Özgeçmiş gözden geçirildi'),
    (2, 3, '2025-11-10 14:00:00', 45, 'Çevrim içi', 'Kaynak önerileri paylaşıldı'),
    (2, 4, '2025-11-15 15:00:00', 60, 'Yüz yüze', NULL),
    (3, 1, '2025-11-20 15:00:00', 30, 'Yüz yüze', 'Tanışma ve hedef belirleme'),
    (3, 2, '2025-11-25 16:00:00', 45, 'Çevrim içi', 'Özgeçmiş gözden geçirildi'),
    (3, 3, '2025-11-30 14:00:00', 60, 'Yüz yüze', 'Kaynak önerileri paylaşıldı'),
    (3, 4, '2025-12-05 15:00:00', 40, 'Çevrim içi', NULL),
    (4, 1, '2025-12-10 15:00:00', 45, 'Çevrim içi', 'Tanışma ve hedef belirleme'),
    (5, 1, '2026-09-28 15:00:00', 60, 'Yüz yüze', 'Tanışma ve hedef belirleme'),
    (5, 2, '2026-10-01 16:00:00', 40, 'Çevrim içi', 'Özgeçmiş gözden geçirildi'),
    (5, 3, '2026-10-04 14:00:00', 30, 'Yüz yüze', 'Kaynak önerileri paylaşıldı'),
    (6, 1, '2026-10-07 15:00:00', 40, 'Çevrim içi', 'Tanışma ve hedef belirleme'),
    (6, 2, '2026-10-10 16:00:00', 30, 'Yüz yüze', 'Özgeçmiş gözden geçirildi'),
    (6, 3, '2026-10-13 14:00:00', 45, 'Çevrim içi', 'Kaynak önerileri paylaşıldı'),
    (6, 4, '2026-10-16 15:00:00', 60, 'Yüz yüze', NULL),
    (7, 1, '2026-10-19 15:00:00', 30, 'Yüz yüze', 'Tanışma ve hedef belirleme'),
    (7, 2, '2026-10-22 16:00:00', 45, 'Çevrim içi', 'Özgeçmiş gözden geçirildi'),
    (8, 1, '2026-10-25 15:00:00', 45, 'Çevrim içi', 'Tanışma ve hedef belirleme'),
    (8, 2, '2026-10-28 16:00:00', 60, 'Yüz yüze', 'Özgeçmiş gözden geçirildi'),
    (8, 3, '2026-10-31 14:00:00', 40, 'Çevrim içi', 'Kaynak önerileri paylaşıldı'),
    (9, 1, '2026-11-03 15:00:00', 60, 'Yüz yüze', 'Tanışma ve hedef belirleme'),
    (10, 1, '2026-11-06 15:00:00', 40, 'Çevrim içi', 'Tanışma ve hedef belirleme'),
    (10, 2, '2026-11-09 16:00:00', 30, 'Yüz yüze', 'Özgeçmiş gözden geçirildi'),
    (11, 1, '2026-11-12 15:00:00', 30, 'Yüz yüze', 'Tanışma ve hedef belirleme');

-- 14) Hedef (eslesmeNo, siraNo, tanim, hedefTarihi, durum)
INSERT INTO "Hedef" ("eslesmeNo", "siraNo", "tanim", "hedefTarihi", "durum") VALUES
    (1, 1, 'Özgeçmiş hazırla', '2025-11-15', 'Tamamlandı'),
    (1, 2, 'İlk açık kaynak katkısını yap', '2025-12-20', 'Tamamlandı'),
    (2, 1, 'Tıp fakültesi tanıtım gününe katıl', '2025-12-01', 'Tamamlandı'),
    (3, 1, 'Hukuk fakültesi giriş çalışma planı çıkar', '2025-11-30', 'Tamamlandı'),
    (4, 1, 'Teknik lise staj olanaklarını araştır', '2025-12-10', 'İptal'),
    (5, 1, 'Teknik resim kursuna başla', '2026-11-30', 'Sürüyor'),
    (5, 2, 'Staj başvurusunu hazırla', '2027-01-15', 'Sürüyor'),
    (6, 1, 'Python temel eğitimini bitir', '2026-11-15', 'Tamamlandı'),
    (6, 2, 'Küçük bir proje yayınla', '2027-01-10', 'Sürüyor'),
    (7, 1, 'Veri bilimine giriş kursunu bitir', '2026-12-20', 'Sürüyor'),
    (8, 1, 'Kişisel portföy sitesini yayına al', '2027-01-05', 'Sürüyor'),
    (9, 1, 'Aylık okuma planı oluştur', NULL, 'Sürüyor'),
    (10, 1, 'Örnek bir savunma yazısı hazırla', '2026-12-30', 'Sürüyor');

-- 15) Sertifika: yalnızca 'Tamamlandı' eşleşmelere (1, 2, 3) verilir
INSERT INTO "Sertifika" ("sertifikaNo", "eslesmeNo", "verilisTarihi") VALUES
    (1, 1, '2026-02-05'),
    (2, 2, '2026-02-05'),
    (3, 3, '2026-02-05');

-- 16) Destek (tutar NULL = parasal değeri yok / bilinmiyor)
INSERT INTO "Destek" ("destekNo", "ogrenciNo", "tur", "aciklama", "tutar", "verilisTarihi") VALUES
    (1, 8,  'Burs', 'Aylık eğitim bursu', 1500.00, '2025-10-20'),
    (2, 9,  'Yenilenmiş cihaz', 'Yenilenmiş dizüstü bilgisayar', NULL, '2025-11-05'),
    (3, 11, 'Burs', 'Aylık eğitim bursu', 1500.00, '2026-10-15'),
    (4, 13, 'Yenilenmiş cihaz', 'Yenilenmiş tablet', NULL, '2026-10-30'),
    (5, 16, 'Diğer', 'Sınav ücreti desteği', 350.00, '2026-11-12');

-- 17) IslemLog bilerek boş: T4 tetikleyicisi başvuru durumu değişince doldurur.

-- Sayaçları (SERIAL sequence) en büyük anahtara çek. Aksi halde uygulamadan
-- yapılan ilk INSERT, 1 numarasını isteyip "duplicate key" hatası verirdi.
-- (pg_get_serial_sequence: SERIAL alanın arkasındaki sequence'in adını bulur.)
SELECT setval(pg_get_serial_sequence('"Il"', 'ilNo'), (SELECT MAX("ilNo") FROM "Il"));
SELECT setval(pg_get_serial_sequence('"Okul"', 'okulNo'), (SELECT MAX("okulNo") FROM "Okul"));
SELECT setval(pg_get_serial_sequence('"Kurum"', 'kurumNo'), (SELECT MAX("kurumNo") FROM "Kurum"));
SELECT setval(pg_get_serial_sequence('"Kisi"', 'kisiNo'), (SELECT MAX("kisiNo") FROM "Kisi"));
SELECT setval(pg_get_serial_sequence('"Alan"', 'alanNo'), (SELECT MAX("alanNo") FROM "Alan"));
SELECT setval(pg_get_serial_sequence('"Donem"', 'donemNo'), (SELECT MAX("donemNo") FROM "Donem"));
SELECT setval(pg_get_serial_sequence('"Basvuru"', 'basvuruNo'), (SELECT MAX("basvuruNo") FROM "Basvuru"));
SELECT setval(pg_get_serial_sequence('"Eslesme"', 'eslesmeNo'), (SELECT MAX("eslesmeNo") FROM "Eslesme"));
SELECT setval(pg_get_serial_sequence('"Sertifika"', 'sertifikaNo'), (SELECT MAX("sertifikaNo") FROM "Sertifika"));
SELECT setval(pg_get_serial_sequence('"Destek"', 'destekNo'), (SELECT MAX("destekNo") FROM "Destek"));

-- =====================================================================
-- Betik sonu. Satır sayıları (beklenen): Il 10, Okul 7, Kurum 4, Kisi 19,
-- Ogrenci 13, Mentor 7, Alan 8, MentorAlan 10, OgrenciAlan 15, Donem 2,
-- Basvuru 15, Eslesme 11, Gorusme 30, Hedef 13, Sertifika 3, Destek 5, IslemLog 0.
-- =====================================================================
