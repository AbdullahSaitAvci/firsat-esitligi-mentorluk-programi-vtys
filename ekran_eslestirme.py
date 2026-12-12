# =====================================================================
# ekran_eslestirme.py  -  Başvuru listesi, durum değiştirme, eşleştirme  (G-03, G-18)
#
# Veritabanı nesneleri:
#   * uygunMentorlar(öğrenci, dönem)  FONKSİYON : önerilen mentör listesi
#   * eslestir(başvuru, mentör)       YORDAM    : CALL ile çağrılır
#   * T1 (BEFORE INSERT ON Eslesme)   : kapasite / kabul kontrolü
#   * T4 (AFTER UPDATE OF durum)      : başvuru durum değişimini IslemLog'a yazar
# =====================================================================
import psycopg
import streamlit as st

import db


def goster():
    st.title("Başvuru ve Eşleştirme")
    db.mesaj_goster()

    donemler = db.sorgula('SELECT "donemNo", "donemAdi" FROM "Donem" ORDER BY "donemNo" DESC')
    donem_adi = {d["donemNo"]: d["donemAdi"] for d in donemler}
    donem = st.selectbox("Dönem", list(donem_adi), format_func=lambda n: donem_adi[n])

    basvurular = db.sorgula("""
        SELECT b."basvuruNo", b."ogrenciNo", k."adi" || ' ' || k."soyadi" AS "adSoyad",
               b."basvuruTarihi", b."durum"
          FROM "Basvuru" b JOIN "Kisi" k ON k."kisiNo" = b."ogrenciNo"
         WHERE b."donemNo" = %s
         ORDER BY b."basvuruNo" """, (donem,))
    st.dataframe(basvurular, width="stretch", hide_index=True,
                 column_config={"basvuruNo": "Başvuru No", "ogrenciNo": "Öğrenci No",
                                "adSoyad": "Öğrenci", "basvuruTarihi": "Tarih", "durum": "Durum"})

    sekme_yeni, sekme_durum, sekme_esles = st.tabs(
        ["➕ Başvuru ekle", "🔁 Durum değiştir", "🤝 Eşleştir"])

    # ------------------------------------------------------- BAŞVURU EKLE
    with sekme_yeni:
        # Bu dönemde başvurusu olmayan öğrenciler (basvuruUnique ihlali olmasın diye).
        adaylar = db.sorgula("""
            SELECT k."kisiNo", k."adi" || ' ' || k."soyadi" AS "adSoyad"
              FROM "Ogrenci" o JOIN "Kisi" k ON k."kisiNo" = o."kisiNo"
             WHERE NOT EXISTS (SELECT 1 FROM "Basvuru" b
                                WHERE b."ogrenciNo" = o."kisiNo" AND b."donemNo" = %s)
             ORDER BY k."soyadi", k."adi" """, (donem,))
        if not adaylar:
            st.info("Bu dönemde başvurmamış öğrenci kalmadı.")
        else:
            sozluk = {a["kisiNo"]: a["adSoyad"] for a in adaylar}
            ogr = st.selectbox("Öğrenci", list(sozluk), format_func=lambda n: sozluk[n], key="bv_ogr")
            if st.button("Başvuru oluştur"):
                try:
                    db.calistir('INSERT INTO "Basvuru" ("ogrenciNo", "donemNo") VALUES (%s, %s)',
                                (ogr, donem))
                    db.mesaj_koy(f"{sozluk[ogr]} için başvuru oluşturuldu (durum: Beklemede).")
                    st.rerun()
                except psycopg.Error as e:
                    db.hata_goster(e)

    # ------------------------------------------------------- DURUM DEĞİŞTİR
    with sekme_durum:
        st.caption("Durum değişince T4 tetikleyicisi eski/yeni durumu İşlem Günlüğü'ne yazar. "
                   "'Eşleşti' durumu yalnızca eşleştirme yordamıyla verilir.")
        degisebilir = [b for b in basvurular if b["durum"] != "Eşleşti"]
        if not degisebilir:
            st.info("Durumu değiştirilebilecek başvuru yok.")
        else:
            bsoz = {b["basvuruNo"]: b for b in degisebilir}
            bno = st.selectbox("Başvuru", list(bsoz), key="dr_bv",
                               format_func=lambda n: f"#{n} - {bsoz[n]['adSoyad']} ({bsoz[n]['durum']})")
            yeni_durum = st.selectbox("Yeni durum", ["Beklemede", "Kabul", "Red"], key="dr_yeni")
            if st.button("Durumu güncelle"):
                try:
                    db.calistir('UPDATE "Basvuru" SET "durum" = %s WHERE "basvuruNo" = %s',
                                (yeni_durum, bno))
                    db.mesaj_koy(f"Başvuru #{bno} durumu '{yeni_durum}' yapıldı (günlük kaydı T4 ile atıldı).")
                    st.rerun()
                except psycopg.Error as e:
                    db.hata_goster(e)

    # ------------------------------------------------------- EŞLEŞTİR
    with sekme_esles:
        kabuller = [b for b in basvurular if b["durum"] == "Kabul"]
        if not kabuller:
            st.info("Bu dönemde eşleştirilmeyi bekleyen (Kabul) başvuru yok.")
            return
        ksoz = {b["basvuruNo"]: b for b in kabuller}
        bno = st.selectbox("Kabul edilmiş başvuru", list(ksoz), key="es_bv",
                           format_func=lambda n: f"#{n} - {ksoz[n]['adSoyad']}")
        secili = ksoz[bno]

        tum_mentorlar = st.checkbox("Uygunluğa bakmadan tüm mentörleri göster "
                                    "(kapasite doluysa T1 hata verir)", key="es_hepsi")
        if tum_mentorlar:
            # Süzme YOK: öğrencinin kendisi dışında bütün mentorlar listelenir. Ortak alan ve
            # boş kapasite yine hesaplanır (uygunMentorlar ile aynı sayım), böylece kimin
            # dolu olduğu tabloda görülür. Üç %s sırayla: öğrenci (ortak alan),
            # dönem (aktif eşleşme sayısı), öğrenci (kendisini hariç tut).
            mentorlar = db.sorgula("""
                SELECT m."kisiNo" AS "mentorNo", k."adi" || ' ' || k."soyadi" AS "adSoyad",
                       m."unvan",
                       -- ortak alan: mentorun uzmanlık alanlarından öğrencinin ilgi alanlarıyla eşleşenler
                       (SELECT COUNT(*) FROM "MentorAlan" ma
                          JOIN "OgrenciAlan" oa ON oa."alanNo" = ma."alanNo"
                         WHERE ma."mentorNo" = m."kisiNo" AND oa."ogrenciNo" = %s) AS "ortakAlanSayisi",
                       -- boş kapasite: kapasite - bu dönemdeki AKTİF eşleşme sayısı (T1'deki sayımla aynı)
                       m."kapasite" - (SELECT COUNT(*) FROM "Eslesme" e
                                        WHERE e."mentorNo" = m."kisiNo" AND e."donemNo" = %s
                                          AND e."durum" = 'Aktif') AS "bosKapasite"
                  FROM "Mentor" m JOIN "Kisi" k ON k."kisiNo" = m."kisiNo"
                 WHERE m."kisiNo" <> %s ORDER BY k."soyadi" """,
                (secili["ogrenciNo"], donem, secili["ogrenciNo"]))
        else:
            st.caption("Veritabanı nesnesi: uygunMentorlar() fonksiyonu (ortak alan + boş kapasite).")
            mentorlar = db.sorgula('SELECT * FROM "uygunMentorlar"(%s, %s)', (secili["ogrenciNo"], donem))

        if not mentorlar:
            st.warning("Bu öğrenci için uygun mentör bulunamadı.")
            return
        st.dataframe(mentorlar, width="stretch", hide_index=True,
                     column_config={"mentorNo": "Mentör No", "adSoyad": "Ad Soyad", "unvan": "Unvan",
                                    "ortakAlanSayisi": "Ortak alan", "bosKapasite": "Boş kapasite"})
        msoz = {m["mentorNo"]: m["adSoyad"] for m in mentorlar}
        mno = st.selectbox("Mentör", list(msoz), format_func=lambda n: f"{msoz[n]} (No {n})", key="es_mentor")

        st.caption("Veritabanı nesnesi: eslestir() YORDAMI → CALL eslestir(başvuru, mentör).")
        if st.button("Eşleştir"):
            try:
                # Yordam CALL ile çağrılır; değer döndürmez. İçinde Eslesme INSERT'i (T1 devreye girer)
                # ve Basvuru durumunun 'Eşleşti' yapılması (T4 günlüğe yazar) vardır.
                db.calistir('CALL "eslestir"(%s, %s)', (bno, mno))
                db.mesaj_koy(f"{secili['adSoyad']} → {msoz[mno]} eşleştirildi.")
                st.rerun()
            except psycopg.Error as e:
                db.hata_goster(e)
