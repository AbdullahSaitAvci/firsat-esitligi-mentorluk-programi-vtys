# =====================================================================
# ekran_gorusmeler.py  -  Görüşme / hedef ekle-sil, eşleşme durumu, sertifika  (G-03)
#
# Veritabanı nesneleri:
#   * T2 (BEFORE INSERT ON Gorusme) : siraNo atar, aktif eşleşme + saat çakışması kontrolü
#   * T3 (AFTER INSERT/DELETE ON Gorusme) : Eslesme.gorusmeSayisi'ni günceller
#   * T5 (BEFORE INSERT ON Hedef)   : siraNo atar
#   * eslesmeCheck4 (CHECK)         : 'Tamamlandı' için en az 4 görüşme
# =====================================================================
from datetime import date, datetime, time

import psycopg
import streamlit as st

import db


def goster():
    st.title("Görüşmeler ve Hedefler")
    db.mesaj_goster()

    eslesmeler = db.sorgula("""
        SELECT e."eslesmeNo", e."durum", e."gorusmeSayisi",
               ko."adi" || ' ' || ko."soyadi" AS "ogrenci",
               km."adi" || ' ' || km."soyadi" AS "mentor"
          FROM "Eslesme" e
          JOIN "Kisi" ko ON ko."kisiNo" = e."ogrenciNo"
          JOIN "Kisi" km ON km."kisiNo" = e."mentorNo"
         ORDER BY e."eslesmeNo" """)
    esoz = {e["eslesmeNo"]: e for e in eslesmeler}
    eno = st.selectbox("Eşleşme", list(esoz), format_func=lambda n:
                       f"#{n}  {esoz[n]['ogrenci']} ← {esoz[n]['mentor']}  [{esoz[n]['durum']}]")
    e = esoz[eno]
    c1, c2, c3 = st.columns(3)
    c1.metric("Durum", e["durum"])
    c2.metric("Görüşme sayısı (T3 ile tutulur)", e["gorusmeSayisi"])
    c3.metric("Tamamlanma için gereken", 4)

    sk_gorusme, sk_hedef, sk_durum = st.tabs(["💬 Görüşmeler", "🎯 Hedefler", "⚙️ Durum ve sertifika"])

    # ------------------------------------------------------- GÖRÜŞMELER
    with sk_gorusme:
        gorusmeler = db.sorgula("""
            SELECT "siraNo", "tarihSaat", "sureDk", "tur", "kisaNot"
              FROM "Gorusme" WHERE "eslesmeNo" = %s ORDER BY "siraNo" """, (eno,))
        st.dataframe(gorusmeler, width="stretch", hide_index=True,
                     column_config={"siraNo": "Sıra", "tarihSaat": "Tarih-saat", "sureDk": "Süre (dk)",
                                    "tur": "Tür", "kisaNot": "Not"})
        st.caption("Sıra numarasını T2 tetikleyicisi verir; biz göndermiyoruz.")
        with st.form("gorusme_ekle", clear_on_submit=True):
            s1, s2 = st.columns(2)
            gun = s1.date_input("Gün", value=date.today())
            saat = s2.time_input("Saat", value=time(15, 0), step=900)
            sure = s1.number_input("Süre (dk)", min_value=15, max_value=180, value=45, step=5)
            tur = s2.selectbox("Tür", ["Çevrim içi", "Yüz yüze"])
            kisa_not = st.text_input("Kısa not (isteğe bağlı)")
            ekle = st.form_submit_button("Görüşme ekle")
        if ekle:
            try:
                db.calistir("""INSERT INTO "Gorusme" ("eslesmeNo", "tarihSaat", "sureDk", "tur", "kisaNot")
                               VALUES (%s, %s, %s, %s, %s)""",
                            (eno, datetime.combine(gun, saat), int(sure), tur, kisa_not.strip() or None))
                db.mesaj_koy("Görüşme eklendi (sıra no T2, sayaç T3 ile güncellendi).")
                st.rerun()
            except psycopg.Error as ex:
                db.hata_goster(ex)

        if gorusmeler:
            sil_no = st.selectbox("Silinecek görüşme (sıra no)", [g["siraNo"] for g in gorusmeler], key="g_sil")
            if st.button("Görüşmeyi sil"):
                try:
                    db.calistir('DELETE FROM "Gorusme" WHERE "eslesmeNo" = %s AND "siraNo" = %s', (eno, sil_no))
                    db.mesaj_koy(f"Görüşme {sil_no} silindi (T3 sayacı düşürdü).")
                    st.rerun()
                except psycopg.Error as ex:
                    db.hata_goster(ex)

    # ------------------------------------------------------- HEDEFLER
    with sk_hedef:
        hedefler = db.sorgula("""SELECT "siraNo", "tanim", "hedefTarihi", "durum"
                                   FROM "Hedef" WHERE "eslesmeNo" = %s ORDER BY "siraNo" """, (eno,))
        st.dataframe(hedefler, width="stretch", hide_index=True,
                     column_config={"siraNo": "Sıra", "tanim": "Hedef", "hedefTarihi": "Hedef tarihi",
                                    "durum": "Durum"})
        with st.form("hedef_ekle", clear_on_submit=True):
            tanim = st.text_input("Hedef tanımı")
            tarih = st.date_input("Hedef tarihi", value=None)
            ekle_h = st.form_submit_button("Hedef ekle")
        if ekle_h:
            if not tanim.strip():
                st.warning("Hedef tanımı boş olamaz.")
            else:
                try:
                    db.calistir("""INSERT INTO "Hedef" ("eslesmeNo", "tanim", "hedefTarihi")
                                   VALUES (%s, %s, %s)""", (eno, tanim.strip(), tarih))
                    db.mesaj_koy("Hedef eklendi (sıra no T5 ile verildi).")
                    st.rerun()
                except psycopg.Error as ex:
                    db.hata_goster(ex)
        if hedefler:
            h_no = st.selectbox("Durumu değişecek hedef", [h["siraNo"] for h in hedefler], key="h_sec")
            h_durum = st.selectbox("Yeni durum", ["Sürüyor", "Tamamlandı", "İptal"], key="h_durum")
            if st.button("Hedef durumunu güncelle"):
                try:
                    db.calistir('UPDATE "Hedef" SET "durum" = %s WHERE "eslesmeNo" = %s AND "siraNo" = %s',
                                (h_durum, eno, h_no))
                    db.mesaj_koy("Hedef güncellendi.")
                    st.rerun()
                except psycopg.Error as ex:
                    db.hata_goster(ex)

    # ------------------------------------------------------- DURUM + SERTİFİKA
    with sk_durum:
        st.caption("'Tamamlandı' için en az 4 görüşme gerekir; yoksa eslesmeCheck4 kısıtı hata verir.")
        yeni = st.selectbox("Eşleşme durumu", ["Aktif", "Tamamlandı", "İptal"],
                            index=["Aktif", "Tamamlandı", "İptal"].index(e["durum"]), key="e_durum")
        if st.button("Eşleşme durumunu güncelle"):
            try:
                db.calistir('UPDATE "Eslesme" SET "durum" = %s WHERE "eslesmeNo" = %s', (yeni, eno))
                db.mesaj_koy(f"Eşleşme #{eno} durumu '{yeni}' yapıldı.")
                st.rerun()
            except psycopg.Error as ex:
                db.hata_goster(ex)

        st.divider()
        sertifika = db.sorgula('SELECT "sertifikaNo", "verilisTarihi" FROM "Sertifika" WHERE "eslesmeNo" = %s', (eno,))
        if sertifika:
            st.success(f"Sertifika verilmiş: No {sertifika[0]['sertifikaNo']}, tarih {sertifika[0]['verilisTarihi']}")
        elif e["durum"] == "Tamamlandı":
            if st.button("Sertifika ver"):
                try:
                    db.calistir('INSERT INTO "Sertifika" ("eslesmeNo") VALUES (%s)', (eno,))
                    db.mesaj_koy("Sertifika verildi.")
                    st.rerun()
                except psycopg.Error as ex:
                    db.hata_goster(ex)
        else:
            st.info("Sertifika yalnızca 'Tamamlandı' eşleşmeler için verilir.")
