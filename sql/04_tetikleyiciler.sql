-- =====================================================================
-- 04_tetikleyiciler.sql
-- Fırsat Eşitliği Mentorluk Programı Yönetim Sistemi (BSM211 VTYS)
-- İçerik    : 5 tetikleyici (trigger) ve tetikleyici fonksiyonları
--               T1  Eslesme  BEFORE INSERT          kapasite + kabul edilmiş başvuru
--               T2  Gorusme  BEFORE INSERT          aktif eşleşme, siraNo, mentor çakışması
--               T3  Gorusme  AFTER INSERT OR DELETE gorusmeSayisi'ni güncel tutar
--               T4  Basvuru  AFTER UPDATE           durum değişimini IslemLog'a yazar
--               T5  Hedef    BEFORE INSERT          siraNo'yu kendiliğinden verir
-- Önkoşul   : 01, 02, 03 çalışmış olmalı.
-- Gereksinim: en az 4 tetikleyici (burada 5). K-07 (E2-E5), K-09 (kapasite/dönem).
--
-- TETİKLEYİCİ nedir (kısa):
--   Bir tabloya INSERT / UPDATE / DELETE yapıldığında veritabanının kendiliğinden
--   çalıştırdığı fonksiyondur. İki parçadan oluşur: (1) RETURNS TRIGGER dönen bir
--   tetikleyici fonksiyonu, (2) onu tabloya bağlayan CREATE TRIGGER.
--
-- Kavramlar:
--   BEFORE : satır yazılmadan ÖNCE çalışır; kontrol yapar, NEW'i değiştirebilir,
--            hata verirse satır hiç yazılmaz.
--   AFTER  : satır yazıldıktan SONRA çalışır; başka tabloları güncellemek /
--            günlük tutmak için uygundur.
--   FOR EACH ROW : etkilenen her satır için bir kez çalışır.
--   NEW / OLD    : NEW = yazılacak (yeni) satır, OLD = eski satır.
--   RETURN NEW   : BEFORE tetikleyicide (değiştirilmiş) satırın yazılmasına izin
--                  verir. RETURN NULL satırı iptal ederdi. AFTER'da dönüş değeri
--                  önemsizdir.
--   EXECUTE FUNCTION: PostgreSQL 11+ sözdizimi. Derste EXECUTE PROCEDURE yazılır
--                  (Notlar s. 112); ikisi aynı işi yapar.
--
-- Adlandırma: tetikleyici fonksiyonları "tNAdi" biçiminde, tetikleyiciler
--   "tNAdiTR" biçiminde (T numarası A1/A2 belgeleriyle eşleşir).
-- =====================================================================

SET client_encoding TO 'UTF8';


-- ---------------------------------------------------------------------
-- T1  Eslesme BEFORE INSERT  -  "t1EslesmeKontrol"
-- Amaç      : Yeni eşleşmeyi yazmadan önce iki şeyi denetler:
--               (a) öğrencinin o dönem için KABUL edilmiş başvurusu var mı,
--               (b) mentorun o dönemdeki AKTİF eşleşme sayısı kapasitesinin
--                   altında mı (K-09: sayım dönem bazında).
--             Ayrıca yeni eşleşmenin gorusmeSayisi'ni 0'a sabitler.
-- Örnek     : INSERT INTO "Eslesme" ("ogrenciNo","mentorNo","donemNo")
--             VALUES (19, 6, 2);
-- Beklenen  : Kerem (6) kapasitesi 2 ve dönem 2'de 2 aktif eşleşmesi var ->
--             hata: "Mentörün kapasitesi dolu".
-- İş kuralı : İK-24 (kapasite), İK-30 (yalnızca kabul edilmiş başvuru eşleşir).
-- Neden CHECK değil: iki denetim de başka tablolara bakıyor; CHECK yalnızca
--             aynı satırdaki alanlara bakabilir.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "t1EslesmeKontrol"()
RETURNS TRIGGER
AS
$$
DECLARE
    v_kapasite SMALLINT;
    v_dolu     INTEGER;
BEGIN
    -- (a) Kabul edilmiş başvuru şartı.
    IF NOT EXISTS (SELECT 1
                     FROM "Basvuru" b
                    WHERE b."ogrenciNo" = NEW."ogrenciNo"
                      AND b."donemNo"   = NEW."donemNo"
                      AND b."durum"     = 'Kabul') THEN
        RAISE EXCEPTION 'Öğrencinin (%) bu dönem (%) için kabul edilmiş başvurusu yok',
                        NEW."ogrenciNo", NEW."donemNo";
    END IF;

    -- (b) Kapasite şartı (yalnızca aktif açılan eşleşmeler için).
    IF NEW."durum" = 'Aktif' THEN
        -- FOR UPDATE: mentor satırını kilitler. Aynı mentora aynı anda iki eşleşme
        -- eklenirse ikincisi birincinin bitmesini bekler; böylece kapasite aşılmaz.
        SELECT m."kapasite" INTO v_kapasite
          FROM "Mentor" m
         WHERE m."kisiNo" = NEW."mentorNo"
           FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Mentor bulunamadı: %', NEW."mentorNo";
        END IF;

        SELECT COUNT(*) INTO v_dolu
          FROM "Eslesme" e
         WHERE e."mentorNo" = NEW."mentorNo"
           AND e."donemNo"  = NEW."donemNo"
           AND e."durum"    = 'Aktif';

        IF v_dolu >= v_kapasite THEN
            RAISE EXCEPTION 'Mentörün kapasitesi dolu (mentor %, kapasite %, dönemdeki aktif eşleşme %)',
                            NEW."mentorNo", v_kapasite, v_dolu;
        END IF;
    END IF;

    -- Yeni eşleşmede görüşme yoktur; sayaç T3 ile artacak.
    NEW."gorusmeSayisi" := 0;

    RETURN NEW;   -- değiştirilmiş satırın yazılmasına izin ver
END;
$$
LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "t1EslesmeKontrolTR" ON "Eslesme";
CREATE TRIGGER "t1EslesmeKontrolTR"
    BEFORE INSERT ON "Eslesme"
    FOR EACH ROW
    EXECUTE FUNCTION "t1EslesmeKontrol"();


-- ---------------------------------------------------------------------
-- T2  Gorusme BEFORE INSERT  -  "t2GorusmeKontrol"
-- Amaç      : Yeni görüşmeyi yazmadan önce:
--               (1) eşleşme 'Aktif' mi (E3, K-07),
--               (2) siraNo boşsa o eşleşmedeki en büyük sıra + 1'i ata (E5, K-07),
--               (3) aynı mentorun başka bir görüşmesiyle zaman çakışması var mı.
-- Zaman çakışması: iki görüşme [başlangıç, başlangıç + süre) aralıkları
--             kesişiyorsa çakışır: yeniBaşlangıç < eskiBitiş VE eskiBaşlangıç < yeniBitiş.
-- Örnek     : INSERT INTO "Gorusme" ("eslesmeNo","tarihSaat","sureDk","tur")
--             VALUES (6, '2026-12-10 15:00', 45, 'Çevrim içi');   -- siraNo verilmedi
-- Beklenen  : siraNo = 5 atanır (6 numaralı eşleşmede 4 görüşme vardı) ve T3
--             gorusmeSayisi'ni 5 yapar.
-- Hata      : İptal / tamamlanmış eşleşmeye görüşme eklenemez; mentorun o saatte
--             başka bir görüşmesi varsa eklenemez.
-- İş kuralı : İK-09 (görüşme), İK-33 (mentor çakışması ve aktif eşleşme).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "t2GorusmeKontrol"()
RETURNS TRIGGER
AS
$$
DECLARE
    v_durum    VARCHAR(12);
    v_mentorno INTEGER;
BEGIN
    -- Eşleşme satırını kilitleyerek oku: aynı eşleşmeye aynı anda iki görüşme
    -- eklenirse siraNo hesapları birbirine karışmaz (sıraya girerler).
    SELECT e."durum", e."mentorNo"
      INTO v_durum, v_mentorno
      FROM "Eslesme" e
     WHERE e."eslesmeNo" = NEW."eslesmeNo"
       FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Eşleşme bulunamadı: %', NEW."eslesmeNo";
    END IF;

    -- (1) E3: yalnızca aktif eşleşmeye görüşme eklenir.
    IF v_durum <> 'Aktif' THEN
        RAISE EXCEPTION 'Yalnızca aktif eşleşmeye görüşme eklenebilir (eşleşme %, durum: %)',
                        NEW."eslesmeNo", v_durum;
    END IF;

    -- (2) E5: sıra numarası verilmediyse kendiliğinden ver.
    IF NEW."siraNo" IS NULL THEN
        SELECT COALESCE(MAX(g."siraNo"), 0) + 1
          INTO NEW."siraNo"
          FROM "Gorusme" g
         WHERE g."eslesmeNo" = NEW."eslesmeNo";
    END IF;

    -- (3) Mentor çakışması: bu mentorun TÜM eşleşmelerindeki görüşmelere bak.
    IF EXISTS (SELECT 1
                 FROM "Gorusme" g
                 JOIN "Eslesme" e ON e."eslesmeNo" = g."eslesmeNo"
                WHERE e."mentorNo" = v_mentorno
                  AND g."tarihSaat" < NEW."tarihSaat" + NEW."sureDk" * INTERVAL '1 minute'
                  AND g."tarihSaat" + g."sureDk" * INTERVAL '1 minute' > NEW."tarihSaat") THEN
        RAISE EXCEPTION 'Mentorun (%) bu saatte başka bir görüşmesi var: %',
                        v_mentorno, NEW."tarihSaat";
    END IF;

    RETURN NEW;
END;
$$
LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "t2GorusmeKontrolTR" ON "Gorusme";
CREATE TRIGGER "t2GorusmeKontrolTR"
    BEFORE INSERT ON "Gorusme"
    FOR EACH ROW
    EXECUTE FUNCTION "t2GorusmeKontrol"();


-- ---------------------------------------------------------------------
-- T3  Gorusme AFTER INSERT OR DELETE  -  "t3GorusmeSayisiGuncelle"
-- Amaç      : Eslesme.gorusmeSayisi (türetilmiş, bilinçli tekrar; Notlar s. 129)
--             değerini Gorusme satırlarıyla tutarlı tutar.
-- Yöntem    : "+1 / -1" yerine eşleşmenin görüşmelerini YENİDEN SAYAR. Bir kez
--             bozulan sayaç bu yöntemle bir sonraki işlemde kendiliğinden düzelir.
-- Örnek     : DELETE FROM "Gorusme" WHERE "eslesmeNo" = 9 AND "siraNo" = 1;
-- Beklenen  : Eşleşme 9'un gorusmeSayisi 1'den 0'a düşer.
-- Dikkat    : 'Tamamlandı' eşleşmenin görüşmesi silinip sayı 4'ün altına
--             düşerse eslesmeCheck4 (E2) hata verir; yani tamamlanmış bir
--             eşleşmenin görüşme kaydı silinemez. İstenen davranış budur.
-- İş kuralı : İK-08 (görüşme sayısı), E2 (K-07).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "t3GorusmeSayisiGuncelle"()
RETURNS TRIGGER
AS
$$
DECLARE
    v_eslesmeno INTEGER;
BEGIN
    -- INSERT'te yeni satırın, DELETE'te silinen satırın eşleşmesi etkilenir.
    IF TG_OP = 'INSERT' THEN
        v_eslesmeno := NEW."eslesmeNo";
    ELSE
        v_eslesmeno := OLD."eslesmeNo";
    END IF;

    -- Eşleşme silinirken CASCADE ile giden görüşmelerde Eslesme satırı artık
    -- yoktur; UPDATE 0 satır etkiler ve hata vermez.
    UPDATE "Eslesme" e
       SET "gorusmeSayisi" = (SELECT COUNT(*)
                                FROM "Gorusme" g
                               WHERE g."eslesmeNo" = v_eslesmeno)
     WHERE e."eslesmeNo" = v_eslesmeno;

    RETURN NULL;   -- AFTER tetikleyicide dönüş değeri kullanılmaz
END;
$$
LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "t3GorusmeSayisiGuncelleTR" ON "Gorusme";
CREATE TRIGGER "t3GorusmeSayisiGuncelleTR"
    AFTER INSERT OR DELETE ON "Gorusme"
    FOR EACH ROW
    EXECUTE FUNCTION "t3GorusmeSayisiGuncelle"();


-- ---------------------------------------------------------------------
-- T4  Basvuru AFTER UPDATE  -  "t4BasvuruDurumLogla"
-- Amaç      : Başvurunun durumu değiştiğinde eski ve yeni durumu IslemLog'a yazar
--             (denetim izi). Uygulamada "Log" ekranında görülür.
-- WHEN      : Tetikleyici yalnızca durum GERÇEKTEN değiştiğinde çalışır
--             (OLD.durum IS DISTINCT FROM NEW.durum). Aynı değerle UPDATE log üretmez.
-- Örnek     : UPDATE "Basvuru" SET "durum" = 'Kabul' WHERE "basvuruNo" = 12;
-- Beklenen  : IslemLog'a (12, 'Beklemede', 'Kabul', şimdiki zaman) satırı eklenir.
-- İş kuralı : İK-34 (durum değişikliği günlüğü). IslemLog.basvuruNo bilerek FK
--             olmadığı için başvuru silinse bile kayıt kalır.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "t4BasvuruDurumLogla"()
RETURNS TRIGGER
AS
$$
BEGIN
    INSERT INTO "IslemLog" ("basvuruNo", "eskiDurum", "yeniDurum")
    VALUES (NEW."basvuruNo", OLD."durum", NEW."durum");   -- islemZamani DEFAULT NOW()

    RETURN NULL;
END;
$$
LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "t4BasvuruDurumLoglaTR" ON "Basvuru";
CREATE TRIGGER "t4BasvuruDurumLoglaTR"
    AFTER UPDATE OF "durum" ON "Basvuru"
    FOR EACH ROW
    WHEN (OLD."durum" IS DISTINCT FROM NEW."durum")
    EXECUTE FUNCTION "t4BasvuruDurumLogla"();


-- ---------------------------------------------------------------------
-- T5  Hedef BEFORE INSERT  -  "t5HedefSiraNoVer"
-- Amaç      : siraNo verilmediyse o eşleşmedeki en büyük hedef sırası + 1'i atar
--             (E5, K-07). Gorusme için aynı iş T2'nin içindedir.
-- Örnek     : INSERT INTO "Hedef" ("eslesmeNo","tanim") VALUES (6, 'Mülakat çalış');
-- Beklenen  : siraNo = 3 atanır (6 numaralı eşleşmede 2 hedef vardı).
-- İş kuralı : İK-10 (hedef), E5.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "t5HedefSiraNoVer"()
RETURNS TRIGGER
AS
$$
BEGIN
    IF NEW."siraNo" IS NULL THEN
        -- Eşleşme satırını kilitle: aynı eşleşmeye eş zamanlı iki hedef eklenirse
        -- ikisi de aynı sırayı almasın.
        PERFORM 1 FROM "Eslesme" e WHERE e."eslesmeNo" = NEW."eslesmeNo" FOR UPDATE;

        SELECT COALESCE(MAX(h."siraNo"), 0) + 1
          INTO NEW."siraNo"
          FROM "Hedef" h
         WHERE h."eslesmeNo" = NEW."eslesmeNo";
    END IF;

    RETURN NEW;
END;
$$
LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "t5HedefSiraNoVerTR" ON "Hedef";
CREATE TRIGGER "t5HedefSiraNoVerTR"
    BEFORE INSERT ON "Hedef"
    FOR EACH ROW
    EXECUTE FUNCTION "t5HedefSiraNoVer"();

-- Betik sonu. Kontrol (beklenen: 5 satır):
--   SELECT tgname FROM pg_trigger WHERE NOT tgisinternal ORDER BY tgname;
