-- =====================================================================
-- 03_fonksiyonlar.sql
-- Fırsat Eşitliği Mentorluk Programı Yönetim Sistemi (BSM211 VTYS)
-- İçerik    : 3 fonksiyon + 1 saklı yordam (tetikleyici fonksiyonları 04'te)
--               "ogrenciEkle"    FONKSİYON  (İK-13)
--               "uygunMentorlar" FONKSİYON  (İK-32)  -> tablo döndürür
--               "donemRaporu"    FONKSİYON  (İK-35)  -> tablo döndürür
--               "eslestir"       YORDAM     (İK-31)  -> CALL ile çağrılır
-- Önkoşul   : 01_tablolar.sql ve 02_veriler.sql çalışmış olmalı.
-- Gereksinim: en az 4 fonksiyon/yordam (tetikleyici fonksiyonları hariç); K-01: en az biri PROCEDURE
--
-- FONKSİYON ile YORDAM farkı (Notlar s. 112):
--   * Fonksiyon SELECT ile çağrılır, değer ya da tablo döndürür.
--   * Yordam CALL ile çağrılır, RETURN ile değer döndürmez ve (fonksiyondan
--     farklı olarak) içinde COMMIT / ROLLBACK yapılabilir. "eslestir" bu
--     imkânı bilerek KULLANMAZ; nedeni yordamın açıklamasındadır.
--
-- Adlandırma: Fonksiyon/yordam adları çift tırnaklı camelCase (tablolar gibi).
--   Parametreler "p_" ile, yerel değişkenler "v_" ile başlar ve tırnaksız
--   yazılır (PostgreSQL küçük harfe çevirir). Ön ek, parametre adının bir
--   tablo alanıyla karışmasını (ambiguous column) engeller.
--
-- Lejant: İK = iş kuralı, K = karar kaydı, G = gereksinim kodu.
-- =====================================================================

SET client_encoding TO 'UTF8';


-- ---------------------------------------------------------------------
-- 1) "ogrenciEkle"  (FONKSİYON)
-- Amaç      : Yeni öğrenciyi tek çağrıda hem Kisi hem Ogrenci tablosuna ekler
--             (kalıtım: üst tip + alt tip). Yeni kişinin numarasını döndürür.
-- Parametre : p_adi, p_soyadi, p_dogumtarihi, p_eposta, p_ilno, p_okulno,
--             p_sinif, p_telefon (isteğe bağlı, varsayılan NULL)
-- Örnek     : SELECT "ogrenciEkle"('Ali', 'Veli', '2009-05-01',
--                                  'ali.veli@ornek.org', 5, 1, 10);
-- Beklenen  : 20 (yeni kisiNo). Kisi'de ogrenciMi = TRUE, mentorMu = FALSE
--             satırı ve Ogrenci'de aynı numaralı satır oluşur.
-- Hata      : E-posta daha önce kayıtlıysa açıklayıcı bir hata verir.
-- İş kuralı : İK-13 (öğrenci kaydı Kisi + Ogrenci birlikte açılır),
--             İK-04 (e-posta tekil).
-- Not       : Fonksiyon tek bir işlem (transaction) içinde çalışır; ikinci
--             INSERT hata verirse birincisi de geri alınır, yani yarım
--             kayıt (Kisi var, Ogrenci yok) oluşamaz.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "ogrenciEkle"(
    p_adi          VARCHAR,
    p_soyadi       VARCHAR,
    p_dogumtarihi  DATE,
    p_eposta       VARCHAR,
    p_ilno         INTEGER,
    p_okulno       INTEGER,
    p_sinif        SMALLINT,
    p_telefon      VARCHAR DEFAULT NULL
)
RETURNS INTEGER
AS
$$
DECLARE
    v_kisino INTEGER;   -- eklenen kişinin numarası
BEGIN
    -- Önce e-posta denetimi: UNIQUE kısıtının ham hatası yerine anlaşılır mesaj.
    IF EXISTS (SELECT 1 FROM "Kisi" k WHERE k."ePosta" = p_eposta) THEN
        RAISE EXCEPTION 'Bu e-posta ile kayıtlı bir kişi zaten var: %', p_eposta;
    END IF;

    -- Üst tip: kişi. Öğrenci olduğu için ogrenciMi = TRUE (kalıtım bayrağı).
    INSERT INTO "Kisi" ("ilNo", "adi", "soyadi", "dogumTarihi", "ePosta",
                        "telefon", "ogrenciMi", "mentorMu")
    VALUES (p_ilno, p_adi, p_soyadi, p_dogumtarihi, p_eposta,
            p_telefon, TRUE, FALSE)
    RETURNING "kisiNo" INTO v_kisino;   -- SERIAL'in ürettiği numarayı yakala

    -- Alt tip: öğrenci. PK aynı kişi numarasıdır (Ogrenci.kisiNo = Kisi.kisiNo).
    INSERT INTO "Ogrenci" ("kisiNo", "okulNo", "sinif")
    VALUES (v_kisino, p_okulno, p_sinif);

    RETURN v_kisino;
END;
$$
LANGUAGE plpgsql;


-- ---------------------------------------------------------------------
-- 2) "uygunMentorlar"  (FONKSİYON, tablo döndürür)
-- Amaç      : Bir öğrenci için belirtilen dönemde uygun mentorları sıralar.
--             Uygun = öğrenciyle en az bir ORTAK ALANI olan, o dönemde
--             boş kapasitesi bulunan ve öğrencinin kendisi olmayan mentor.
-- Parametre : p_ogrencino, p_donemno
-- Örnek     : SELECT * FROM "uygunMentorlar"(19, 2);
-- Beklenen  : Osman (19) Makine Mühendisliği ile ilgilenir -> tek satır:
--             mentorNo 4 (Burak Yıldız), ortakAlanSayisi 1, bosKapasite 2.
-- Sıralama  : Önce ortak alan sayısı, sonra boş kapasite çok olan üstte.
-- İş kuralı : İK-32 (eşleştirme önerisi), İK-24 (kapasite: dönemdeki AKTİF
--             eşleşme sayısı mentorun kapasitesini aşamaz).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "uygunMentorlar"(p_ogrencino INTEGER, p_donemno INTEGER)
RETURNS TABLE (
    "mentorNo"        INTEGER,
    "adSoyad"         TEXT,
    "unvan"           VARCHAR,
    "ortakAlanSayisi" BIGINT,
    "bosKapasite"     INTEGER
)
AS
$$
BEGIN
    -- Girdi denetimi: olmayan öğrenci / dönem için sessizce boş tablo dönmek yerine hata ver.
    IF NOT EXISTS (SELECT 1 FROM "Ogrenci" o WHERE o."kisiNo" = p_ogrencino) THEN
        RAISE EXCEPTION 'Öğrenci bulunamadı: %', p_ogrencino;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM "Donem" d WHERE d."donemNo" = p_donemno) THEN
        RAISE EXCEPTION 'Dönem bulunamadı: %', p_donemno;
    END IF;

    RETURN QUERY
    SELECT m."kisiNo",
           (k."adi" || ' ' || k."soyadi")::TEXT,
           m."unvan",
           COUNT(oa."alanNo"),                                   -- ortak alan sayısı
           (m."kapasite" - COALESCE(dolu."sayi", 0))::INTEGER    -- boş kapasite
    FROM "Mentor" m
    JOIN "Kisi"        k  ON k."kisiNo"   = m."kisiNo"
    JOIN "MentorAlan"  ma ON ma."mentorNo" = m."kisiNo"
    -- Yalnızca bu öğrencinin ilgilendiği alanlarla eşleşen uzmanlıklar kalır.
    JOIN "OgrenciAlan" oa ON oa."alanNo"  = ma."alanNo"
                         AND oa."ogrenciNo" = p_ogrencino
    -- Mentorun bu dönemdeki AKTİF eşleşme sayısı (hiç yoksa LEFT JOIN NULL verir).
    LEFT JOIN (SELECT e."mentorNo" AS "mNo", COUNT(*) AS "sayi"
               FROM "Eslesme" e
               WHERE e."durum" = 'Aktif' AND e."donemNo" = p_donemno
               GROUP BY e."mentorNo") dolu ON dolu."mNo" = m."kisiNo"
    WHERE m."kisiNo" <> p_ogrencino                        -- kendi kendinin mentoru olamaz
      AND m."kapasite" > COALESCE(dolu."sayi", 0)          -- boş yeri olan
    GROUP BY m."kisiNo", k."adi", k."soyadi", m."unvan", m."kapasite", dolu."sayi"
    ORDER BY 4 DESC, 5 DESC, 1;   -- 4 = ortakAlanSayisi, 5 = bosKapasite, 1 = mentorNo
END;
$$
LANGUAGE plpgsql;


-- ---------------------------------------------------------------------
-- 3) "donemRaporu"  (FONKSİYON, tablo döndürür)
-- Amaç      : Bir dönem için her mentorun eşleşme ve görüşme özetini verir
--             (uygulamadaki "Rapor" ekranı bunu listeler).
-- Parametre : p_donemno
-- Örnek     : SELECT * FROM "donemRaporu"(2);
-- Beklenen  : 7 satır (7 mentorun hepsi; eşleşmesi olmayanda sayılar 0).
--             Örn. Kerem Şahin: kapasite 2, aktifEslesme 2, toplamGorusme 5.
-- İş kuralı : İK-35 (dönem raporu). LEFT JOIN kullanıldığı için eşleşmesi
--             olmayan mentorlar da raporda görünür.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "donemRaporu"(p_donemno INTEGER)
RETURNS TABLE (
    "mentorNo"          INTEGER,
    "mentorAdSoyad"     TEXT,
    "kapasite"          SMALLINT,
    "aktifEslesme"      BIGINT,
    "tamamlananEslesme" BIGINT,
    "toplamGorusme"     BIGINT
)
AS
$$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM "Donem" d WHERE d."donemNo" = p_donemno) THEN
        RAISE EXCEPTION 'Dönem bulunamadı: %', p_donemno;
    END IF;

    RETURN QUERY
    SELECT m."kisiNo",
           (k."adi" || ' ' || k."soyadi")::TEXT,
           m."kapasite",
           -- COUNT(*) FILTER: koşula uyan satırları sayar; eşleşmesiz mentorda 0 çıkar.
           COUNT(e."eslesmeNo") FILTER (WHERE e."durum" = 'Aktif'),
           COUNT(e."eslesmeNo") FILTER (WHERE e."durum" = 'Tamamlandı'),
           COALESCE(SUM(e."gorusmeSayisi"), 0)::BIGINT
    FROM "Mentor" m
    JOIN "Kisi" k ON k."kisiNo" = m."kisiNo"
    -- Dönem koşulu ON içinde: WHERE'e koysaydık LEFT JOIN, INNER JOIN gibi davranırdı.
    LEFT JOIN "Eslesme" e ON e."mentorNo" = m."kisiNo" AND e."donemNo" = p_donemno
    GROUP BY m."kisiNo", k."adi", k."soyadi", m."kapasite"
    ORDER BY 1;
END;
$$
LANGUAGE plpgsql;


-- ---------------------------------------------------------------------
-- 4) "eslestir"  (SAKLI YORDAM)
-- Amaç      : KABUL edilmiş bir başvuruyu seçilen mentorla eşleştirir:
--               (1) Eslesme satırı ekler,
--               (2) başvurunun durumunu 'Eşleşti' yapar.
--             İki adım ya birlikte olur ya hiç olmaz: ikisi de çağıranın işlemi
--             içinde çalışır; ikincisi hata verirse birincisi de geri alınır.
-- Parametre : p_basvuruno, p_mentorno
-- Örnek     : CALL "eslestir"(14, 4);      -- Osman'ı Burak'la eşleştir
-- Beklenen  : Eslesme'ye (19, 4, dönem 2, 'Aktif', 0 görüşme) satırı eklenir;
--             Basvuru 14 'Eşleşti' olur. Çıktı: CALL
-- Hata      : Başvuru yoksa, 'Kabul' değilse ya da mentor yoksa hata verir
--             ve hiçbir değişiklik kalmaz. Kapasite doluysa / mentor aynı
--             kişiyse veya aynı dönemde zaten eşleşme varsa Eslesme'deki
--             tetikleyici ve kısıtlar (T1, UNIQUE, CHECK) hatayı verir.
-- İş kuralı : İK-31 (eşleştirme tek işlemde), İK-21 (başvuru durum akışı:
--             Beklemede -> Kabul -> Eşleşti).
-- Fonksiyondan farkı: CALL ile çağrılır, değer döndürmez.
-- COMMIT neden yok: Yordamın içinde COMMIT olsaydı, BEGIN ile açılmış bir
--             işlemin içinden çağrıldığında "invalid transaction termination"
--             hatası verirdi (denendi: Valentina ve psycopg betikleri/sorguları
--             işlemin içinde çalıştırır). COMMIT'i çağıran taraf yapar; iki
--             adımın birlikteliği (atomiklik) yine korunur.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "eslestir"(p_basvuruno INTEGER, p_mentorno INTEGER)
LANGUAGE plpgsql
AS
$$
DECLARE
    v_ogrencino INTEGER;
    v_donemno   INTEGER;
    v_durum     VARCHAR(12);
BEGIN
    -- FOR UPDATE: bu başvuru satırını işlem bitene kadar kilitler; aynı başvuruyu
    -- aynı anda iki kişi eşleştirmeye kalkarsa ikincisi birincinin bitmesini bekler.
    SELECT b."ogrenciNo", b."donemNo", b."durum"
      INTO v_ogrencino, v_donemno, v_durum
      FROM "Basvuru" b
     WHERE b."basvuruNo" = p_basvuruno
       FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Başvuru bulunamadı: %', p_basvuruno;
    END IF;

    IF v_durum <> 'Kabul' THEN
        RAISE EXCEPTION 'Yalnızca kabul edilmiş başvuru eşleştirilebilir (başvuru %, durum: %)',
                        p_basvuruno, v_durum;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM "Mentor" m WHERE m."kisiNo" = p_mentorno) THEN
        RAISE EXCEPTION 'Mentor bulunamadı: %', p_mentorno;
    END IF;

    -- 1. adım: eşleşmeyi aç (kapasite vb. denetimi Eslesme'deki T1 yapar).
    INSERT INTO "Eslesme" ("ogrenciNo", "mentorNo", "donemNo")
    VALUES (v_ogrencino, p_mentorno, v_donemno);

    -- 2. adım: başvuru durumunu ilerlet (bu değişikliği T4 IslemLog'a yazar).
    UPDATE "Basvuru"
       SET "durum" = 'Eşleşti'
     WHERE "basvuruNo" = p_basvuruno;

    -- COMMIT bilerek yok: işlemi çağıran taraf bitirir (açıklama yukarıda).
END;
$$;

-- Betik sonu. Kontrol (beklenen: 3 fonksiyon + 1 yordam):
--   SELECT proname, prokind FROM pg_proc
--   WHERE proname IN ('ogrenciEkle','uygunMentorlar','donemRaporu','eslestir');
--   (prokind: f = fonksiyon, p = yordam)
