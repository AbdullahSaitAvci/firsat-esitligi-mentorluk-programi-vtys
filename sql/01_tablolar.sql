-- =====================================================================
-- 01_tablolar.sql
-- Fırsat Eşitliği Mentorluk Programı Yönetim Sistemi (BSM211 VTYS)
-- Veritabanı : "MentorlukProgrami" (PostgreSQL 17, UTF-8, tr-TR sıralama)
-- İçerik     : 17 tablo, birincil/yabancı anahtarlar, CHECK ve UNIQUE kısıtları
-- Kaynaklar  : A1 dokümanı (35 iş kuralı İK-01..35, ilişkisel şema, K-01..K-07)
-- Gereksinim : G-13 (en az 15 tablo), G-14 (kalıtımın veritabanında gerçeklenmesi)
--
-- Çalıştırma : Boş "MentorlukProgrami" veritabanında baştan sona tek seferde.
--              Valentina Studio: SQL editörüne yapıştır, "Run" de.
--              psql            : psql -U postgres -d MentorlukProgrami -f 01_tablolar.sql
--              (Windows psql için önce:  $env:PGCLIENTENCODING = "UTF8")
-- Yeniden kurulum: Veritabanını silip 00_veritabani.sql ile yeniden oluştur.
--
-- Üslup (dersle aynı, Notlar s. 88-96):
--   * Tablo adları PascalCase, alan adları camelCase, hepsi çift tırnak içinde.
--   * Kısıtlar adlandırılmıştır: tabloPK, tabloFK1, tabloUnique, tabloCheck1...
--   * Otomatik artan anahtar için SERIAL kullanılır (Notlar s. 90-91).
--   * ON DELETE / ON UPDATE yazılmayan yabancı anahtar NO ACTION'dır (s. 96).
--
-- Lejant:
--   PK = birincil anahtar, FK = yabancı anahtar, İK = iş kuralı,
--   E2..E5 = K-07 ile kabul edilen eklemeler.
-- =====================================================================

-- Türkçe karakterler (Ü, ş, İ ...) CHECK listelerinde geçiyor. İstemci
-- kodlamasını UTF-8'e sabitlemezsek Windows psql (1254) bu harfleri bozar.
SET client_encoding TO 'UTF8';


-- ---------------------------------------------------------------------
-- 1) Il  -- il listesi (Kisi ve Okul buraya bağlanır)
-- ---------------------------------------------------------------------
CREATE TABLE "Il" (
    "ilNo"  SERIAL,
    "ilAdi" VARCHAR(40) NOT NULL,
    CONSTRAINT "ilPK" PRIMARY KEY ("ilNo")
);


-- ---------------------------------------------------------------------
-- 2) Okul  -- öğrencinin okuduğu lise / üniversite  (İK-02, İK-16)
-- Il ayrı tablo olduğu için okulNo -> ilNo -> ilAdi geçişken bağımlılığı
-- oluşmaz; tablo 3NF'dedir.
-- ---------------------------------------------------------------------
CREATE TABLE "Okul" (
    "okulNo"   SERIAL,
    "ilNo"     INTEGER      NOT NULL,
    "okulAdi"  VARCHAR(100) NOT NULL,
    "okulTuru" VARCHAR(12)  NOT NULL,
    CONSTRAINT "okulPK"     PRIMARY KEY ("okulNo"),
    CONSTRAINT "okulFK1"    FOREIGN KEY ("ilNo") REFERENCES "Il" ("ilNo"),
    CONSTRAINT "okulCheck1" CHECK ("okulTuru" IN ('Lise', 'Üniversite'))
);


-- ---------------------------------------------------------------------
-- 3) Kurum  -- mentorun çalıştığı kurum  (İK-18)
-- Mentor.kurumNo boş olabilir (kurumu olmayan mentor); bu yüzden
-- ilişki isteğe bağlıdır.
-- ---------------------------------------------------------------------
CREATE TABLE "Kurum" (
    "kurumNo"  SERIAL,
    "kurumAdi" VARCHAR(100) NOT NULL,
    "sektor"   VARCHAR(50),
    CONSTRAINT "kurumPK" PRIMARY KEY ("kurumNo")
);


-- ---------------------------------------------------------------------
-- 4) Kisi  -- KALITIMIN ÜST TİPİ  (İK-04, İK-12..14, İK-15)
-- Kalıtım dersteki gibi gerçeklenir (Notlar s. 99-101):
--   * Üst tipte ayırt edici alanlar vardır: "ogrenciMi", "mentorMu".
--     Kalıtım ÇAKIŞAN (O) olduğu için tek bir tip alanı yetmez; aynı kişi
--     hem öğrenci hem mentor olabilir (iki ayrı bayrak).
--   * TOPLAM bütünlük: her kişi en az bir rolde olmalı
--     -> CHECK ("ogrenciMi" OR "mentorMu").
--   * Alt tipler (Ogrenci, Mentor) PK'sını bu tablodan alır.
-- ePosta UNIQUE: aynı e-posta ile iki kişi kaydı açılamaz (İK-04).
-- ---------------------------------------------------------------------
CREATE TABLE "Kisi" (
    "kisiNo"       SERIAL,
    "ilNo"         INTEGER      NOT NULL,
    "adi"          VARCHAR(40)  NOT NULL,
    "soyadi"       VARCHAR(40)  NOT NULL,
    "dogumTarihi"  DATE         NOT NULL,
    "ePosta"       VARCHAR(100) NOT NULL,
    "telefon"      VARCHAR(20),
    "ogrenciMi"    BOOLEAN      NOT NULL DEFAULT FALSE,
    "mentorMu"     BOOLEAN      NOT NULL DEFAULT FALSE,
    CONSTRAINT "kisiPK"     PRIMARY KEY ("kisiNo"),
    CONSTRAINT "kisiFK1"    FOREIGN KEY ("ilNo") REFERENCES "Il" ("ilNo"),
    CONSTRAINT "kisiUnique" UNIQUE ("ePosta"),
    CONSTRAINT "kisiCheck1" CHECK ("ogrenciMi" OR "mentorMu")
);


-- ---------------------------------------------------------------------
-- 5) Ogrenci  -- KALITIMIN ALT TİPİ  (İK-12, İK-14, İK-17)
-- "kisiNo" hem PK hem FK'dir (K-06). Kisi silinirse / numarası değişirse
-- alt tip satırı da silinir / güncellenir: ON DELETE CASCADE ON UPDATE
-- CASCADE (Notlar s. 100, "CASCADE kullanımının en uygun olduğu yer").
-- ---------------------------------------------------------------------
CREATE TABLE "Ogrenci" (
    "kisiNo" INTEGER,
    "okulNo" INTEGER  NOT NULL,
    "sinif"  SMALLINT NOT NULL,
    CONSTRAINT "ogrenciPK"     PRIMARY KEY ("kisiNo"),
    CONSTRAINT "ogrenciFK1"    FOREIGN KEY ("kisiNo") REFERENCES "Kisi" ("kisiNo")
                               ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "ogrenciFK2"    FOREIGN KEY ("okulNo") REFERENCES "Okul" ("okulNo"),
    CONSTRAINT "ogrenciCheck1" CHECK ("sinif" BETWEEN 1 AND 12)
);


-- ---------------------------------------------------------------------
-- 6) Mentor  -- KALITIMIN ALT TİPİ  (İK-12, İK-14, İK-18)
-- "kurumNo" boş olabilir (NOT NULL yok). "kapasite" = aynı anda
-- üstlenilebilecek öğrenci sayısı; T1 tetikleyicisi bu sınırı denetler.
-- ---------------------------------------------------------------------
CREATE TABLE "Mentor" (
    "kisiNo"   INTEGER,
    "kurumNo"  INTEGER,
    "unvan"    VARCHAR(60) NOT NULL,
    "kapasite" SMALLINT    NOT NULL,
    CONSTRAINT "mentorPK"     PRIMARY KEY ("kisiNo"),
    CONSTRAINT "mentorFK1"    FOREIGN KEY ("kisiNo") REFERENCES "Kisi" ("kisiNo")
                              ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "mentorFK2"    FOREIGN KEY ("kurumNo") REFERENCES "Kurum" ("kurumNo"),
    CONSTRAINT "mentorCheck1" CHECK ("kapasite" BETWEEN 1 AND 5)
);


-- ---------------------------------------------------------------------
-- 7) Alan  -- mentorluk / ilgi alanı (yazılım, tıp, hukuk ...)  (İK-05)
-- ---------------------------------------------------------------------
CREATE TABLE "Alan" (
    "alanNo"  SERIAL,
    "alanAdi" VARCHAR(60) NOT NULL,
    CONSTRAINT "alanPK"     PRIMARY KEY ("alanNo"),
    CONSTRAINT "alanUnique" UNIQUE ("alanAdi")
);


-- ---------------------------------------------------------------------
-- 8) MentorAlan  -- Mentor ile Alan arasındaki M:N ara tablosu  (İK-14, İK-19)
-- Bileşik PK (mentorNo, alanNo) aynı uzmanlığın iki kez yazılmasını önler.
-- "deneyimYili" iki alanın birlikte belirlediği özniteliktir (tam bağımlılık).
-- Mentor silinirse uzmanlık satırları da silinir (CASCADE).
-- ---------------------------------------------------------------------
CREATE TABLE "MentorAlan" (
    "mentorNo"    INTEGER,
    "alanNo"      INTEGER,
    "deneyimYili" SMALLINT NOT NULL DEFAULT 0,
    CONSTRAINT "mentorAlanPK"     PRIMARY KEY ("mentorNo", "alanNo"),
    CONSTRAINT "mentorAlanFK1"    FOREIGN KEY ("mentorNo") REFERENCES "Mentor" ("kisiNo")
                                  ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "mentorAlanFK2"    FOREIGN KEY ("alanNo") REFERENCES "Alan" ("alanNo"),
    CONSTRAINT "mentorAlanCheck1" CHECK ("deneyimYili" >= 0)
);


-- ---------------------------------------------------------------------
-- 9) OgrenciAlan  -- Öğrencinin ilgilendiği alanlar, M:N ara tablosu  (İK-14, İK-20)
-- ---------------------------------------------------------------------
CREATE TABLE "OgrenciAlan" (
    "ogrenciNo" INTEGER,
    "alanNo"    INTEGER,
    CONSTRAINT "ogrenciAlanPK"  PRIMARY KEY ("ogrenciNo", "alanNo"),
    CONSTRAINT "ogrenciAlanFK1" FOREIGN KEY ("ogrenciNo") REFERENCES "Ogrenci" ("kisiNo")
                                ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "ogrenciAlanFK2" FOREIGN KEY ("alanNo") REFERENCES "Alan" ("alanNo")
);


-- ---------------------------------------------------------------------
-- 10) Donem  -- program dönemi (ör. 2026 Güz)  (İK-06)
-- ---------------------------------------------------------------------
CREATE TABLE "Donem" (
    "donemNo"         SERIAL,
    "donemAdi"        VARCHAR(50) NOT NULL,
    "baslangicTarihi" DATE        NOT NULL,
    "bitisTarihi"     DATE        NOT NULL,
    CONSTRAINT "donemPK"     PRIMARY KEY ("donemNo"),
    CONSTRAINT "donemCheck1" CHECK ("bitisTarihi" > "baslangicTarihi")
);


-- ---------------------------------------------------------------------
-- 11) Basvuru  -- öğrencinin bir döneme mentorluk başvurusu  (İK-07, İK-14, İK-21, İK-22)
-- UNIQUE (ogrenciNo, donemNo): bir öğrenci bir döneme bir kez başvurur.
-- durum: Beklemede -> Kabul / Red -> (eşleşince) Eşleşti.
-- Durum değişimi T4 tetikleyicisiyle "IslemLog"a yazılır (İK-34).
-- ---------------------------------------------------------------------
CREATE TABLE "Basvuru" (
    "basvuruNo"     SERIAL,
    "ogrenciNo"     INTEGER     NOT NULL,
    "donemNo"       INTEGER     NOT NULL,
    "basvuruTarihi" DATE        NOT NULL DEFAULT CURRENT_DATE,
    "durum"         VARCHAR(12) NOT NULL DEFAULT 'Beklemede',
    CONSTRAINT "basvuruPK"     PRIMARY KEY ("basvuruNo"),
    CONSTRAINT "basvuruFK1"    FOREIGN KEY ("ogrenciNo") REFERENCES "Ogrenci" ("kisiNo"),
    CONSTRAINT "basvuruFK2"    FOREIGN KEY ("donemNo") REFERENCES "Donem" ("donemNo"),
    CONSTRAINT "basvuruUnique" UNIQUE ("ogrenciNo", "donemNo"),
    CONSTRAINT "basvuruCheck1" CHECK ("durum" IN ('Beklemede', 'Kabul', 'Red', 'Eşleşti'))
);


-- ---------------------------------------------------------------------
-- 12) Eslesme  -- öğrenci + mentor + dönem üçlüsünü bağlayan 4. varlık  (İK-08, İK-23, İK-24, İK-25)
-- Üçlü bağıntı (öğrenci-mentor-dönem) dersteki gibi ayrı bir varlıkla
-- gerçeklenir (Notlar s. 40); Gorusme, Hedef ve Sertifika buna bağlanır.
--   eslesmeUnique : bir öğrencinin bir dönemde tek eşleşmesi olur (İK-23).
--   eslesmeCheck1 : kişi kendi kendinin mentoru olamaz (ogrenciNo, mentorNo
--                   ikisi de Kisi numarasıdır).
--   eslesmeCheck3 : gorusmeSayisi, Gorusme satırlarından türetilen bilinçli
--                   bir tekrardır (denormalizasyon, Notlar s. 129); T3 doğru tutar.
--   eslesmeCheck4 : E2 (K-07) - en az 4 görüşme olmadan "Tamamlandı" olamaz (İK-08).
-- Kapasite ve "kabul edilmiş başvuru" denetimleri CHECK ile yazılamaz
-- (başka tabloya bakar); T1 tetikleyicisi yapar.
-- ---------------------------------------------------------------------
CREATE TABLE "Eslesme" (
    "eslesmeNo"      SERIAL,
    "ogrenciNo"      INTEGER     NOT NULL,
    "mentorNo"       INTEGER     NOT NULL,
    "donemNo"        INTEGER     NOT NULL,
    "eslesmeTarihi"  DATE        NOT NULL DEFAULT CURRENT_DATE,
    "durum"          VARCHAR(12) NOT NULL DEFAULT 'Aktif',
    "gorusmeSayisi"  SMALLINT    NOT NULL DEFAULT 0,
    CONSTRAINT "eslesmePK"     PRIMARY KEY ("eslesmeNo"),
    CONSTRAINT "eslesmeFK1"    FOREIGN KEY ("ogrenciNo") REFERENCES "Ogrenci" ("kisiNo"),
    CONSTRAINT "eslesmeFK2"    FOREIGN KEY ("mentorNo") REFERENCES "Mentor" ("kisiNo"),
    CONSTRAINT "eslesmeFK3"    FOREIGN KEY ("donemNo") REFERENCES "Donem" ("donemNo"),
    CONSTRAINT "eslesmeUnique" UNIQUE ("ogrenciNo", "donemNo"),
    CONSTRAINT "eslesmeCheck1" CHECK ("ogrenciNo" <> "mentorNo"),
    CONSTRAINT "eslesmeCheck2" CHECK ("durum" IN ('Aktif', 'Tamamlandı', 'İptal')),
    CONSTRAINT "eslesmeCheck3" CHECK ("gorusmeSayisi" >= 0),
    CONSTRAINT "eslesmeCheck4" CHECK ("durum" <> 'Tamamlandı' OR "gorusmeSayisi" >= 4)
);


-- ---------------------------------------------------------------------
-- 13) Gorusme  -- ZAYIF VARLIK: eşleşmeye bağlı görüşme kayıtları  (İK-09, İK-26; K-04, E3, E4, E5)
-- Bileşik PK (eslesmeNo, siraNo): görüşme, eşleşmesiz anlamsızdır (var olma
-- bağımlılığı, Notlar s. 55-56) -> tanımlayıcı bağıntı, ON DELETE CASCADE (E4).
-- "siraNo" boş gelirse T2 tetikleyicisi o eşleşmedeki en büyük sıra + 1'i
-- atar (E5). Not: "not" SQL'de ayrılmış sözcük olduğu için alan adı "kisaNot".
-- ---------------------------------------------------------------------
CREATE TABLE "Gorusme" (
    "eslesmeNo" INTEGER,
    "siraNo"    INTEGER,
    "tarihSaat" TIMESTAMP    NOT NULL,
    "sureDk"    SMALLINT     NOT NULL,
    "tur"       VARCHAR(12)  NOT NULL,
    "kisaNot"   VARCHAR(500),
    CONSTRAINT "gorusmePK"     PRIMARY KEY ("eslesmeNo", "siraNo"),
    CONSTRAINT "gorusmeFK1"    FOREIGN KEY ("eslesmeNo") REFERENCES "Eslesme" ("eslesmeNo")
                               ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "gorusmeCheck1" CHECK ("sureDk" BETWEEN 15 AND 180),
    CONSTRAINT "gorusmeCheck2" CHECK ("tur" IN ('Yüz yüze', 'Çevrim içi'))
);


-- ---------------------------------------------------------------------
-- 14) Hedef  -- ZAYIF VARLIK: eşleşme için belirlenen hedefler  (İK-10, İK-27; K-04, E4, E5)
-- Gorusme ile aynı yapı: bileşik PK, CASCADE, otomatik siraNo (E5).
-- ---------------------------------------------------------------------
CREATE TABLE "Hedef" (
    "eslesmeNo"   INTEGER,
    "siraNo"      INTEGER,
    "tanim"       VARCHAR(200) NOT NULL,
    "hedefTarihi" DATE,
    "durum"       VARCHAR(12)  NOT NULL DEFAULT 'Sürüyor',
    CONSTRAINT "hedefPK"     PRIMARY KEY ("eslesmeNo", "siraNo"),
    CONSTRAINT "hedefFK1"    FOREIGN KEY ("eslesmeNo") REFERENCES "Eslesme" ("eslesmeNo")
                             ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT "hedefCheck1" CHECK ("durum" IN ('Sürüyor', 'Tamamlandı', 'İptal'))
);


-- ---------------------------------------------------------------------
-- 15) Sertifika  -- tamamlanan eşleşme için verilen belge  (İK-28; E4)
-- eslesmeNo UNIQUE olduğu için bir eşleşmeye en fazla bir sertifika verilir
-- (1:1 bağıntı). FK'da CASCADE yok (NO ACTION): sertifikası olan eşleşme
-- silinemez (E4).
-- ---------------------------------------------------------------------
CREATE TABLE "Sertifika" (
    "sertifikaNo"   SERIAL,
    "eslesmeNo"     INTEGER NOT NULL,
    "verilisTarihi" DATE    NOT NULL DEFAULT CURRENT_DATE,
    CONSTRAINT "sertifikaPK"     PRIMARY KEY ("sertifikaNo"),
    CONSTRAINT "sertifikaFK1"    FOREIGN KEY ("eslesmeNo") REFERENCES "Eslesme" ("eslesmeNo"),
    CONSTRAINT "sertifikaUnique" UNIQUE ("eslesmeNo")
);


-- ---------------------------------------------------------------------
-- 16) Destek  -- öğrenciye verilen burs / yenilenmiş cihaz vb.  (İK-11, İK-29)
-- "tutar" boş olabilir (cihaz desteğinin parasal değeri bilinmeyebilir);
-- doluysa pozitif olmalıdır. Para için MONEY yerine NUMERIC(10,2) seçildi:
-- yuvarlama hatası yapmaz, yerel ayardan bağımsızdır (ders dışı).
-- ---------------------------------------------------------------------
CREATE TABLE "Destek" (
    "destekNo"      SERIAL,
    "ogrenciNo"     INTEGER       NOT NULL,
    "tur"           VARCHAR(20)   NOT NULL,
    "aciklama"      VARCHAR(200),
    "tutar"         NUMERIC(10,2),
    "verilisTarihi" DATE          NOT NULL DEFAULT CURRENT_DATE,
    CONSTRAINT "destekPK"     PRIMARY KEY ("destekNo"),
    CONSTRAINT "destekFK1"    FOREIGN KEY ("ogrenciNo") REFERENCES "Ogrenci" ("kisiNo"),
    CONSTRAINT "destekCheck1" CHECK ("tur" IN ('Burs', 'Yenilenmiş cihaz', 'Diğer')),
    CONSTRAINT "destekCheck2" CHECK ("tutar" IS NULL OR "tutar" > 0)
);


-- ---------------------------------------------------------------------
-- 17) IslemLog  -- başvuru durum değişikliklerinin günlüğü  (İK-34)
-- T4 tetikleyicisi doldurur; uygulamada "Log" ekranında listelenir.
-- "basvuruNo" BİLEREK yabancı anahtar değildir: başvuru silinse bile
-- günlük kaydı denetim izi olarak kalmalıdır.
-- ---------------------------------------------------------------------
CREATE TABLE "IslemLog" (
    "logNo"       SERIAL,
    "basvuruNo"   INTEGER     NOT NULL,
    "eskiDurum"   VARCHAR(12),
    "yeniDurum"   VARCHAR(12) NOT NULL,
    "islemZamani" TIMESTAMP   NOT NULL DEFAULT NOW(),
    CONSTRAINT "islemLogPK" PRIMARY KEY ("logNo")
);

-- Betik sonu. Kontrol:  SELECT COUNT(*) FROM information_schema.tables
--                       WHERE table_schema = 'public';   -- beklenen: 17
