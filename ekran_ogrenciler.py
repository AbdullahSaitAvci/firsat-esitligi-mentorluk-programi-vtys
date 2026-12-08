# =====================================================================
# ekran_ogrenciler.py  -  Öğrenci ara / ekle / güncelle / sil  (G-03)
#
# Veritabanı nesneleri:
#   * Ekle    -> "ogrenciEkle" FONKSİYONU (Kisi + Ogrenci birlikte; İK-13)
#   * Sil     -> Kisi satırı silinince Ogrenci satırı CASCADE ile silinir (kalıtım)
# =====================================================================
from datetime import date

import psycopg
import streamlit as st

import db


def goster():
    st.title("Öğrenciler")
    db.mesaj_goster()

    iller = db.sorgula('SELECT "ilNo", "ilAdi" FROM "Il" ORDER BY "ilAdi"')
    okullar = db.sorgula('SELECT "okulNo", "okulAdi" FROM "Okul" ORDER BY "okulAdi"')
    il_adi = {i["ilNo"]: i["ilAdi"] for i in iller}
    okul_adi = {o["okulNo"]: o["okulAdi"] for o in okullar}

    sekme_ara, sekme_ekle, sekme_guncelle, sekme_sil = st.tabs(
        ["🔎 Ara / Listele", "➕ Ekle", "✏️ Güncelle", "🗑️ Sil"])

    # ------------------------------------------------------------ ARAMA
    with sekme_ara:
        st.caption("Ad, soyad ya da e-postanın bir parçasını yaz; il'e göre de süzebilirsin.")
        kelime = st.text_input("Ad / soyad / e-posta", key="ara_kelime")
        il_secimi = st.selectbox("İl", [None] + list(il_adi), key="ara_il",
                                 format_func=lambda n: "Tümü" if n is None else il_adi[n])

        # WHERE'i parça parça kuruyoruz ama kullanıcı girdisi YALNIZCA %s ile giriyor.
        kosullar, parametreler = [], []
        if kelime.strip():
            kosullar.append('(k."adi" ILIKE %s OR k."soyadi" ILIKE %s OR k."ePosta" ILIKE %s)')
            parametreler += [f"%{kelime.strip()}%"] * 3
        if il_secimi is not None:
            kosullar.append('k."ilNo" = %s')
            parametreler.append(il_secimi)
        where = ("WHERE " + " AND ".join(kosullar)) if kosullar else ""

        satirlar = db.sorgula(f"""
            SELECT k."kisiNo" AS "No", k."adi" AS "Adı", k."soyadi" AS "Soyadı",
                   k."ePosta" AS "E-posta", il."ilAdi" AS "İl",
                   ok."okulAdi" AS "Okul", o."sinif" AS "Sınıf",
                   CASE WHEN k."mentorMu" THEN 'Evet' ELSE '' END AS "Aynı zamanda mentor"
              FROM "Ogrenci" o
              JOIN "Kisi" k  ON k."kisiNo" = o."kisiNo"
              JOIN "Il" il   ON il."ilNo"  = k."ilNo"
              JOIN "Okul" ok ON ok."okulNo" = o."okulNo"
              {where}
             ORDER BY k."soyadi", k."adi"
        """, parametreler)
        st.dataframe(satirlar, width="stretch", hide_index=True)
        st.caption(f"{len(satirlar)} öğrenci listelendi.")

    # ------------------------------------------------------------ EKLEME
    with sekme_ekle:
        st.caption("Veritabanı nesnesi: ogrenciEkle() fonksiyonu Kisi ve Ogrenci kayıtlarını tek seferde açar.")
        with st.form("ogrenci_ekle", clear_on_submit=True):
            sutun1, sutun2 = st.columns(2)
            adi = sutun1.text_input("Adı")
            soyadi = sutun2.text_input("Soyadı")
            dogum = sutun1.date_input("Doğum tarihi", value=date(2008, 1, 1),
                                      min_value=date(1990, 1, 1), max_value=date.today())
            eposta = sutun2.text_input("E-posta")
            il_no = sutun1.selectbox("İl", list(il_adi), format_func=lambda n: il_adi[n])
            okul_no = sutun2.selectbox("Okul", list(okul_adi), format_func=lambda n: okul_adi[n])
            sinif = sutun1.number_input("Sınıf", min_value=1, max_value=12, value=9, step=1)
            telefon = sutun2.text_input("Telefon (isteğe bağlı)")
            gonder = st.form_submit_button("Öğrenciyi ekle")

        if gonder:
            if not (adi.strip() and soyadi.strip() and eposta.strip()):
                st.warning("Ad, soyad ve e-posta boş olamaz.")
            else:
                try:
                    # Fonksiyon SELECT ile çağrılır ve yeni kisiNo'yu döndürür.
                    yeni = db.sorgula(
                        'SELECT "ogrenciEkle"(%s, %s, %s, %s, %s, %s, %s, %s) AS "kisiNo"',
                        (adi.strip(), soyadi.strip(), dogum, eposta.strip(),
                         il_no, okul_no, int(sinif), telefon.strip() or None))
                    db.mesaj_koy(f"{adi.strip()} {soyadi.strip()} eklendi (kişi no: {yeni[0]['kisiNo']}).")
                    st.rerun()
                except psycopg.Error as e:
                    db.hata_goster(e)

    # ------------------------------------------------------------ GÜNCELLEME
    with sekme_guncelle:
        ogrenciler = db.sorgula("""
            SELECT k."kisiNo", k."adi" || ' ' || k."soyadi" AS "adSoyad",
                   k."telefon", o."okulNo", o."sinif"
              FROM "Ogrenci" o JOIN "Kisi" k ON k."kisiNo" = o."kisiNo"
             ORDER BY k."soyadi", k."adi" """)
        sozluk = {o["kisiNo"]: o for o in ogrenciler}
        secilen = st.selectbox("Güncellenecek öğrenci", list(sozluk), key="gun_sec",
                               format_func=lambda n: f"{sozluk[n]['adSoyad']} (No {n})")
        mevcut = sozluk[secilen]
        # key'e kisiNo'yu katıyoruz: öğrenci değişince form alanları o öğrencinin değerleriyle yenilenir.
        with st.form(f"ogrenci_guncelle_{secilen}"):
            okul_listesi = list(okul_adi)
            yeni_okul = st.selectbox("Okul", okul_listesi, index=okul_listesi.index(mevcut["okulNo"]),
                                     format_func=lambda n: okul_adi[n])
            yeni_sinif = st.number_input("Sınıf", min_value=1, max_value=12,
                                         value=int(mevcut["sinif"]), step=1)
            yeni_telefon = st.text_input("Telefon", value=mevcut["telefon"] or "")
            kaydet = st.form_submit_button("Güncelle")
        if kaydet:
            try:
                # İki tablo tek işlemde güncellenir: biri hata verirse ikisi de geri alınır.
                db.toplu_calistir([
                    ('UPDATE "Kisi" SET "telefon" = %s WHERE "kisiNo" = %s',
                     (yeni_telefon.strip() or None, secilen)),
                    ('UPDATE "Ogrenci" SET "okulNo" = %s, "sinif" = %s WHERE "kisiNo" = %s',
                     (yeni_okul, int(yeni_sinif), secilen)),
                ])
                db.mesaj_koy(f"{mevcut['adSoyad']} güncellendi.")
                st.rerun()
            except psycopg.Error as e:
                db.hata_goster(e)

    # ------------------------------------------------------------ SİLME
    with sekme_sil:
        st.caption("Başvurusu, eşleşmesi ya da desteği olan öğrenci silinemez (yabancı anahtar kuralı, "
                   "NO ACTION). Kisi silinince Ogrenci satırı CASCADE ile birlikte silinir.")
        silinecek = st.selectbox("Silinecek öğrenci", list(sozluk), key="sil_sec",
                                 format_func=lambda n: f"{sozluk[n]['adSoyad']} (No {n})")
        onay = st.checkbox("Silmek istediğimden eminim", key="sil_onay")
        if st.button("Öğrenciyi sil", disabled=not onay):
            try:
                # Hem mentor olan kişi (kalıtım çakışması) buradan silinmez: mentor kaydı da giderdi.
                adet = db.calistir('DELETE FROM "Kisi" WHERE "kisiNo" = %s AND NOT "mentorMu"', (silinecek,))
                if adet == 0:
                    st.warning("Bu kişi aynı zamanda mentor; buradan silinmez.")
                else:
                    db.mesaj_koy(f"{sozluk[silinecek]['adSoyad']} silindi.")
                    st.rerun()
            except psycopg.Error as e:
                db.hata_goster(e)
