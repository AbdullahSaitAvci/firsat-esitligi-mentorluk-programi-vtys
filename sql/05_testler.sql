-- =====================================================================
-- 05_testler.sql
-- Fırsat Eşitliği Mentorluk Programı Yönetim Sistemi (BSM211 VTYS)
-- Amaç      : 01-04 betiklerindeki her fonksiyon, yordam, tetikleyici ve önemli
--             kısıt için en az bir OLUMLU ve bir OLUMSUZ (kısıtı tetikleyen) test.
-- Önkoşul   : 01, 02, 03, 04 çalışmış olmalı.
-- Sonuç     : Betiğin sonundaki tek sorgu tüm testleri GEÇTİ / KALDI olarak listeler.
--
-- NASIL ÇALIŞIR (savunmada anlatılacak kısım):
--   * Her test bir DO bloğudur. İçteki BEGIN..EXCEPTION bloğu bir "alt işlem"dir:
--     testin yaptığı INSERT/UPDATE/DELETE'ler blok sonunda RAISE EXCEPTION
--     'GERI_AL' ile bilerek geri alınır. Böylece örnek veri BOZULMAZ.
--   * Olumsuz testte beklenen hata mesajı yakalanır (SQLERRM) ve içeriği denetlenir.
--     Hata hiç gelmezse test KALDI sayılır.
--   * Sonuçlar geçici (TEMP) "TestSonuc" tablosunda toplanır; oturum kapanınca silinir.
--
-- Lejant: T1..T5 = tetikleyiciler (04), F = fonksiyon, P = yordam,
--         E2/E4 = K-07 kuralları, KAL = kalıtım.
-- =====================================================================

SET client_encoding TO 'UTF8';


-- ---------------------------------------------------------------------
-- 0) Hazırlık: sonuç tablosu ve yardımcı kayıt fonksiyonu (ikisi de geçici)
-- ---------------------------------------------------------------------
CREATE TEMP TABLE IF NOT EXISTS "TestSonuc" (
    "no"       SERIAL,
    "grup"     VARCHAR(10),
    "test"     VARCHAR(90),
    "beklenen" VARCHAR(70),
    "sonuc"    VARCHAR(8),
    "ayrinti"  TEXT
);
TRUNCATE "TestSonuc" RESTART IDENTITY;

-- pg_temp şeması yalnızca bu oturumda yaşar; veritabanına kalıcı nesne eklemeyiz.
CREATE OR REPLACE FUNCTION pg_temp."testKaydet"(
    p_grup VARCHAR, p_test VARCHAR, p_beklenen VARCHAR, p_ok BOOLEAN, p_ayrinti TEXT DEFAULT NULL)
RETURNS VOID
AS
$$
BEGIN
    INSERT INTO "TestSonuc" ("grup", "test", "beklenen", "sonuc", "ayrinti")
    VALUES (p_grup, p_test, p_beklenen,
            CASE WHEN COALESCE(p_ok, FALSE) THEN 'GEÇTİ' ELSE 'KALDI' END,
            NULLIF(p_ayrinti, 'GERI_AL'));
END;
$$
LANGUAGE plpgsql;


-- =====================================================================
-- A) FONKSİYONLAR
-- =====================================================================

-- F1-olumlu: ogrenciEkle hem Kisi hem Ogrenci satırı açar (kalıtım: üst + alt tip).
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE; v_no INTEGER;
BEGIN
    BEGIN
        v_no := "ogrenciEkle"('Test', 'Öğrenci', '2009-01-01', 'test.ogrenci@ornek.org', 5, 1, 10::SMALLINT);
        v_ok := EXISTS (SELECT 1 FROM "Kisi" k WHERE k."kisiNo" = v_no AND k."ogrenciMi" AND NOT k."mentorMu")
            AND EXISTS (SELECT 1 FROM "Ogrenci" o WHERE o."kisiNo" = v_no);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('F1', 'ogrenciEkle: yeni öğrenci eklenir', 'Kisi + Ogrenci satırı oluşur',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- F1-olumsuz: aynı e-posta ile ikinci kayıt reddedilir.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        PERFORM "ogrenciEkle"('Kopya', 'Kişi', '2009-01-01', 'ece.tan@ornek.org', 5, 1, 10::SMALLINT);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('F1', 'ogrenciEkle: aynı e-posta', 'Hata: e-posta zaten kayıtlı',
                                 v_hata LIKE '%zaten var%', v_hata);
END $$;

-- F1-olumsuz: ikinci INSERT (geçersiz okul) hata verirse birinci (Kisi) de geri alınmalı.
DO $$
DECLARE v_hata TEXT; v_say INTEGER;
BEGIN
    BEGIN
        PERFORM "ogrenciEkle"('Yarım', 'Kayıt', '2009-01-01', 'yarim.kayit@ornek.org', 5, 999, 10::SMALLINT);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    SELECT COUNT(*) INTO v_say FROM "Kisi" k WHERE k."ePosta" = 'yarim.kayit@ornek.org';
    PERFORM pg_temp."testKaydet"('F1', 'ogrenciEkle: geçersiz okul, yarım kayıt kalmaz', 'Hata + Kisi satırı 0',
                                 v_hata LIKE '%ogrenciFK2%' AND v_say = 0, v_hata || ' / kalan Kisi: ' || v_say);
END $$;

-- F2-olumlu: Osman (19) Makine Mühendisliği ile ilgilenir -> yalnız Burak (4).
DO $$
DECLARE v_ok BOOLEAN;
BEGIN
    v_ok := EXISTS (SELECT 1 FROM "uygunMentorlar"(19, 2) u
                     WHERE u."mentorNo" = 4 AND u."ortakAlanSayisi" = 1 AND u."bosKapasite" = 2)
            AND (SELECT COUNT(*) FROM "uygunMentorlar"(19, 2)) = 1;
    PERFORM pg_temp."testKaydet"('F2', 'uygunMentorlar(19, 2)', 'Tek satır: Burak, ortak 1, boş kapasite 2', v_ok);
END $$;

-- F2-olumlu: Yusuf (13) Veri Bilimi ister; tek uzman Kerem'in kapasitesi dolu -> liste boş.
DO $$
DECLARE v_say INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_say FROM "uygunMentorlar"(13, 2);
    PERFORM pg_temp."testKaydet"('F2', 'uygunMentorlar: kapasitesi dolu mentor çıkmaz', 'Boş liste (0 satır)', v_say = 0, 'satır: ' || v_say);
END $$;

-- F2-olumsuz: olmayan öğrenci.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        PERFORM * FROM "uygunMentorlar"(999, 2);
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('F2', 'uygunMentorlar: olmayan öğrenci', 'Hata: öğrenci bulunamadı',
                                 v_hata LIKE '%Öğrenci bulunamadı%', v_hata);
END $$;

-- F3-olumlu: dönem 2 raporu 7 mentoru listeler; Kerem'in 2 aktif eşleşmesi ve 5 görüşmesi var.
DO $$
DECLARE v_ok BOOLEAN;
BEGIN
    v_ok := (SELECT COUNT(*) FROM "donemRaporu"(2)) = 7
        AND EXISTS (SELECT 1 FROM "donemRaporu"(2) r
                     WHERE r."mentorNo" = 6 AND r."aktifEslesme" = 2 AND r."toplamGorusme" = 5)
        AND EXISTS (SELECT 1 FROM "donemRaporu"(2) r          -- eşleşmesiz mentor da görünür (LEFT JOIN)
                     WHERE r."mentorNo" = 2 AND r."aktifEslesme" = 0 AND r."toplamGorusme" = 0);
    PERFORM pg_temp."testKaydet"('F3', 'donemRaporu(2)', '7 satır; Kerem 2 aktif/5 görüşme; Murat 0/0', v_ok);
END $$;

-- F3-olumsuz: olmayan dönem.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        PERFORM * FROM "donemRaporu"(9);
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('F3', 'donemRaporu: olmayan dönem', 'Hata: dönem bulunamadı',
                                 v_hata LIKE '%Dönem bulunamadı%', v_hata);
END $$;


-- =====================================================================
-- B) YORDAM "eslestir"
-- =====================================================================

-- P1-olumlu: Osman (19) -> Burak (4): eşleşme açılır, başvuru Eşleşti olur, T4 log yazar.
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        CALL "eslestir"(14, 4);
        v_ok := EXISTS (SELECT 1 FROM "Eslesme" e
                         WHERE e."ogrenciNo" = 19 AND e."mentorNo" = 4 AND e."donemNo" = 2
                           AND e."durum" = 'Aktif' AND e."gorusmeSayisi" = 0)
            AND (SELECT b."durum" FROM "Basvuru" b WHERE b."basvuruNo" = 14) = 'Eşleşti'
            AND EXISTS (SELECT 1 FROM "IslemLog" l                      -- T4 de çalıştı
                         WHERE l."basvuruNo" = 14 AND l."eskiDurum" = 'Kabul' AND l."yeniDurum" = 'Eşleşti');
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('P1', 'eslestir(14, 4): eşleşme + durum + log', 'Eslesme açıldı, başvuru Eşleşti, log yazıldı',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- P1-olumsuz: Beklemede başvuru eşleştirilemez.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        CALL "eslestir"(12, 4);
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('P1', 'eslestir: Beklemede başvuru', 'Hata: yalnızca kabul edilmiş başvuru',
                                 v_hata LIKE '%kabul edilmiş başvuru%', v_hata);
END $$;

-- P1-olumsuz: olmayan mentor.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        CALL "eslestir"(14, 999);
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('P1', 'eslestir: olmayan mentor', 'Hata: mentor bulunamadı',
                                 v_hata LIKE '%Mentor bulunamadı%', v_hata);
END $$;

-- P1-olumsuz: kapasitesi dolu mentor (T1 hatası) ve başvuru 'Kabul' KALIR (işlem geri alındı).
DO $$
DECLARE v_hata TEXT; v_durum VARCHAR(12);
BEGIN
    BEGIN
        CALL "eslestir"(14, 6);
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    SELECT b."durum" INTO v_durum FROM "Basvuru" b WHERE b."basvuruNo" = 14;
    PERFORM pg_temp."testKaydet"('P1', 'eslestir: kapasite dolu, hiçbir şey değişmez', 'Hata + başvuru Kabul kalır',
                                 v_hata LIKE '%kapasitesi dolu%' AND v_durum = 'Kabul', v_hata || ' / durum: ' || v_durum);
END $$;


-- =====================================================================
-- C) TETİKLEYİCİLER T1 ve T2
-- =====================================================================

-- T1-olumsuz: kapasitesi dolu mentor (Kerem).
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        INSERT INTO "Eslesme" ("ogrenciNo", "mentorNo", "donemNo") VALUES (19, 6, 2);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T1', 'Eşleşme: mentor kapasitesi dolu', 'Hata: kapasite dolu',
                                 v_hata LIKE '%kapasitesi dolu%', v_hata);
END $$;

-- T1-olumsuz: öğrencinin kabul edilmiş başvurusu yok (17 Beklemede).
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        INSERT INTO "Eslesme" ("ogrenciNo", "mentorNo", "donemNo") VALUES (17, 4, 2);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T1', 'Eşleşme: kabul edilmiş başvuru yok', 'Hata: kabul edilmiş başvuru yok',
                                 v_hata LIKE '%kabul edilmiş başvurusu yok%', v_hata);
END $$;

-- T1-olumlu: kabul edilmiş başvuru + boş kapasite -> eklenir; gorusmeSayisi 99 verilse de 0'a çekilir.
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        INSERT INTO "Eslesme" ("ogrenciNo", "mentorNo", "donemNo", "gorusmeSayisi") VALUES (19, 4, 2, 99);
        v_ok := (SELECT e."gorusmeSayisi" FROM "Eslesme" e WHERE e."ogrenciNo" = 19 AND e."donemNo" = 2) = 0;
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T1', 'Eşleşme: uygun durumda eklenir', 'Eklenir; gorusmeSayisi 0',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- T2-olumlu (+T3): siraNo verilmezse 5 atanır, sayaç 5 olur (eşleşme 6'da 4 görüşme vardı).
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        INSERT INTO "Gorusme" ("eslesmeNo", "tarihSaat", "sureDk", "tur")
        VALUES (6, '2026-12-10 15:00', 45, 'Çevrim içi');
        v_ok := EXISTS (SELECT 1 FROM "Gorusme" g WHERE g."eslesmeNo" = 6 AND g."siraNo" = 5)
            AND (SELECT e."gorusmeSayisi" FROM "Eslesme" e WHERE e."eslesmeNo" = 6) = 5;
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T2', 'Görüşme: siraNo otomatik + T3 sayacı', 'siraNo 5, gorusmeSayisi 5',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- T2-olumsuz: İptal eşleşmeye görüşme.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        INSERT INTO "Gorusme" ("eslesmeNo", "tarihSaat", "sureDk", "tur")
        VALUES (4, '2026-12-10 15:00', 45, 'Çevrim içi');
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T2', 'Görüşme: İptal eşleşmeye ekleme', 'Hata: yalnızca aktif eşleşme',
                                 v_hata LIKE '%aktif eşleşmeye%', v_hata);
END $$;

-- T2-olumsuz: Tamamlandı eşleşmeye görüşme.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        INSERT INTO "Gorusme" ("eslesmeNo", "tarihSaat", "sureDk", "tur")
        VALUES (1, '2026-12-10 15:00', 45, 'Çevrim içi');
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T2', 'Görüşme: Tamamlandı eşleşmeye ekleme', 'Hata: yalnızca aktif eşleşme',
                                 v_hata LIKE '%aktif eşleşmeye%', v_hata);
END $$;

-- T2-olumsuz: Kerem'in (eşleşme 8) ilk görüşmesinden 10 dk sonra, başka eşleşmesine (7) görüşme.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        INSERT INTO "Gorusme" ("eslesmeNo", "tarihSaat", "sureDk", "tur")
        SELECT 7, g."tarihSaat" + INTERVAL '10 minutes', 30, 'Çevrim içi'
          FROM "Gorusme" g WHERE g."eslesmeNo" = 8 AND g."siraNo" = 1;
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T2', 'Görüşme: mentor zaman çakışması', 'Hata: mentorun başka görüşmesi var',
                                 v_hata LIKE '%başka bir görüşmesi var%', v_hata);
END $$;

-- T2-olumlu: aynı mentor, 5 saat sonra -> çakışma yok, eklenir.
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        INSERT INTO "Gorusme" ("eslesmeNo", "tarihSaat", "sureDk", "tur")
        SELECT 7, g."tarihSaat" + INTERVAL '5 hours', 30, 'Çevrim içi'
          FROM "Gorusme" g WHERE g."eslesmeNo" = 8 AND g."siraNo" = 1;
        v_ok := (SELECT e."gorusmeSayisi" FROM "Eslesme" e WHERE e."eslesmeNo" = 7) = 3;
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T2', 'Görüşme: çakışmayan saatte eklenir', 'Eklenir; eşleşme 7 sayacı 3',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;


-- =====================================================================
-- D) TETİKLEYİCİLER T3, T4, T5
-- =====================================================================

-- T3-olumlu: görüşme silinince sayaç düşer (eşleşme 9: 1 -> 0).
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        DELETE FROM "Gorusme" WHERE "eslesmeNo" = 9 AND "siraNo" = 1;
        v_ok := (SELECT e."gorusmeSayisi" FROM "Eslesme" e WHERE e."eslesmeNo" = 9) = 0;
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T3', 'Görüşme silinince sayaç düşer', 'gorusmeSayisi 1 -> 0',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- T3-olumsuz: Tamamlandı eşleşmenin (2) görüşmesi silinemez (sayı 4'ün altına düşerdi; E2).
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        DELETE FROM "Gorusme" WHERE "eslesmeNo" = 2 AND "siraNo" = 4;
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T3', 'Tamamlandı eşleşmenin görüşmesi silinemez', 'Hata: eslesmeCheck4',
                                 v_hata LIKE '%eslesmeCheck4%', v_hata);
END $$;

-- T4-olumlu: başvuru durumu değişince IslemLog'a satır yazılır.
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        UPDATE "Basvuru" SET "durum" = 'Kabul' WHERE "basvuruNo" = 12;
        v_ok := EXISTS (SELECT 1 FROM "IslemLog" l
                         WHERE l."basvuruNo" = 12 AND l."eskiDurum" = 'Beklemede' AND l."yeniDurum" = 'Kabul');
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T4', 'Başvuru durumu değişince log yazılır', 'IslemLog: Beklemede -> Kabul',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- T4-olumsuz: aynı değerle UPDATE log üretmez (WHEN koşulu).
DO $$
DECLARE v_hata TEXT; v_say INTEGER := -1;
BEGIN
    BEGIN
        UPDATE "Basvuru" SET "durum" = 'Beklemede' WHERE "basvuruNo" = 12;
        SELECT COUNT(*) INTO v_say FROM "IslemLog";
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T4', 'Aynı durumla UPDATE log üretmez', 'IslemLog 0 satır',
                                 v_say = 0 AND v_hata = 'GERI_AL', 'log satırı: ' || v_say);
END $$;

-- T5-olumlu: siraNo verilmezse 3 atanır (eşleşme 6'da 2 hedef vardı).
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        INSERT INTO "Hedef" ("eslesmeNo", "tanim") VALUES (6, 'Mülakat çalış');
        v_ok := EXISTS (SELECT 1 FROM "Hedef" h WHERE h."eslesmeNo" = 6 AND h."siraNo" = 3);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T5', 'Hedef: siraNo otomatik', 'siraNo 3',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- T5-olumsuz (tetikleyici dokunmamalı): siraNo elle verilirse aynen korunur.
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        INSERT INTO "Hedef" ("eslesmeNo", "siraNo", "tanim") VALUES (6, 10, 'Elle sıra');
        v_ok := EXISTS (SELECT 1 FROM "Hedef" h WHERE h."eslesmeNo" = 6 AND h."siraNo" = 10);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('T5', 'Hedef: verilen siraNo korunur', 'siraNo 10 aynen kalır',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;


-- =====================================================================
-- E) KISITLAR, KALITIM, SİLME KURALLARI (E2, E4)
-- =====================================================================

-- E2-olumsuz: 1 görüşmeli eşleşme (9) Tamamlandı yapılamaz.
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        UPDATE "Eslesme" SET "durum" = 'Tamamlandı' WHERE "eslesmeNo" = 9;
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('E2', 'En az 4 görüşme olmadan Tamamlandı', 'Hata: eslesmeCheck4',
                                 v_hata LIKE '%eslesmeCheck4%', v_hata);
END $$;

-- E2-olumlu: tam 4 görüşmeli eşleşme (6) Tamamlandı yapılabilir.
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        UPDATE "Eslesme" SET "durum" = 'Tamamlandı' WHERE "eslesmeNo" = 6;
        v_ok := (SELECT e."durum" FROM "Eslesme" e WHERE e."eslesmeNo" = 6) = 'Tamamlandı';
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('E2', '4 görüşmeli eşleşme Tamamlandı olur', 'Güncelleme başarılı',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- E4-olumlu: aktif eşleşme (8) silinince görüşme ve hedefleri de silinir (CASCADE).
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE;
BEGIN
    BEGIN
        DELETE FROM "Eslesme" WHERE "eslesmeNo" = 8;
        v_ok := NOT EXISTS (SELECT 1 FROM "Gorusme" g WHERE g."eslesmeNo" = 8)
            AND NOT EXISTS (SELECT 1 FROM "Hedef"   h WHERE h."eslesmeNo" = 8);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('E4', 'Eşleşme silinince görüşme/hedef silinir', 'Gorusme 0, Hedef 0',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- E4-olumsuz: sertifikası olan eşleşme (1) silinemez (NO ACTION).
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        DELETE FROM "Eslesme" WHERE "eslesmeNo" = 1;
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('E4', 'Sertifikalı eşleşme silinemez', 'Hata: sertifikaFK1',
                                 v_hata LIKE '%sertifikaFK1%', v_hata);
END $$;

-- KAL-olumlu: Kisi silinince alt tip (Ogrenci) satırı da silinir (ON DELETE CASCADE).
DO $$
DECLARE v_hata TEXT; v_ok BOOLEAN := FALSE; v_no INTEGER;
BEGIN
    BEGIN
        v_no := "ogrenciEkle"('Silinecek', 'Kişi', '2009-01-01', 'silinecek@ornek.org', 5, 1, 10::SMALLINT);
        DELETE FROM "Kisi" WHERE "kisiNo" = v_no;
        v_ok := NOT EXISTS (SELECT 1 FROM "Ogrenci" o WHERE o."kisiNo" = v_no);
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('KAL', 'Kisi silinince Ogrenci satırı da silinir', 'Ogrenci satırı kalmaz',
                                 v_ok AND v_hata = 'GERI_AL', v_hata);
END $$;

-- KAL-olumsuz: hiçbir rolü olmayan kişi (ogrenciMi = mentorMu = FALSE) eklenemez (toplam bütünlük).
DO $$
DECLARE v_hata TEXT;
BEGIN
    BEGIN
        INSERT INTO "Kisi" ("ilNo", "adi", "soyadi", "dogumTarihi", "ePosta")
        VALUES (1, 'Rolsüz', 'Kişi', '2000-01-01', 'rolsuz@ornek.org');
        RAISE EXCEPTION 'GERI_AL';
    EXCEPTION WHEN OTHERS THEN v_hata := SQLERRM;
    END;
    PERFORM pg_temp."testKaydet"('KAL', 'Rolsüz kişi eklenemez (toplam kalıtım)', 'Hata: kisiCheck1',
                                 v_hata LIKE '%kisiCheck1%', v_hata);
END $$;


-- =====================================================================
-- F) SAYAÇLARI DÜZELT ve SON KONTROL
-- =====================================================================

-- Geri alınan INSERT'ler SERIAL sayaçlarını ilerletmiş olabilir (sequence işlemle geri sarılmaz).
-- Sayaçları gerçek en büyük değere çek ki uygulamadan eklenen ilk satır boşluksuz numaralansın.
SELECT setval(pg_get_serial_sequence('"Kisi"',     'kisiNo'),    (SELECT MAX("kisiNo")    FROM "Kisi"));
SELECT setval(pg_get_serial_sequence('"Eslesme"',  'eslesmeNo'), (SELECT MAX("eslesmeNo") FROM "Eslesme"));
SELECT setval(pg_get_serial_sequence('"IslemLog"', 'logNo'),     1, FALSE);   -- tablo boş: sayaç 1'den başlasın

-- Son kontrol: örnek veri test öncesiyle aynı mı?
DO $$
DECLARE v_ok BOOLEAN;
BEGIN
    v_ok := (SELECT COUNT(*) FROM "Kisi") = 19
        AND (SELECT COUNT(*) FROM "Eslesme") = 11
        AND (SELECT COUNT(*) FROM "Gorusme") = 30
        AND (SELECT COUNT(*) FROM "Hedef") = 13
        AND (SELECT COUNT(*) FROM "IslemLog") = 0
        AND (SELECT b."durum" FROM "Basvuru" b WHERE b."basvuruNo" = 14) = 'Kabul'
        AND NOT EXISTS (SELECT 1 FROM "Eslesme" e                   -- sayaçlar hâlâ tutarlı
                         WHERE e."gorusmeSayisi" <> (SELECT COUNT(*) FROM "Gorusme" g WHERE g."eslesmeNo" = e."eslesmeNo"));
    PERFORM pg_temp."testKaydet"('SON', 'Testler örnek veriyi bozmadı', 'Kisi 19, Eslesme 11, Gorusme 30, Hedef 13, Log 0', v_ok);
END $$;


-- =====================================================================
-- SONUÇ: tek sorgu. Alttaki son satır özet; beklenen: hepsi GEÇTİ, KALDI = 0.
-- =====================================================================
SELECT t."no", t."grup", t."test", t."beklenen", t."sonuc", t."ayrinti"
  FROM "TestSonuc" t
UNION ALL
SELECT 9999, 'ÖZET', 'Toplam ' || COUNT(*) || ' test',
       'KALDI = 0', COUNT(*) FILTER (WHERE "sonuc" = 'GEÇTİ') || ' geçti / '
                    || COUNT(*) FILTER (WHERE "sonuc" = 'KALDI') || ' kaldı', NULL
  FROM "TestSonuc"
ORDER BY 1;
