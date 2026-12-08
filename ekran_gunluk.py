# =====================================================================
# ekran_gunluk.py  -  İşlem günlüğü  (G-18: tetikleyici etkisi görünür)
# IslemLog satırlarını uygulama yazmaz; T4 tetikleyicisi Basvuru.durum
# her değiştiğinde otomatik ekler. Bu ekran yalnızca okur.
# =====================================================================
import streamlit as st

import db


def goster():
    st.title("İşlem Günlüğü")
    st.caption("Kayıtları T4 tetikleyicisi yazar: 'Başvuru ve Eşleştirme' ekranında bir başvurunun "
               "durumunu değiştir, sonra buraya dön.")
    # basvuruNo bilerek FK değil (başvuru silinse de günlük kalır); bu yüzden LEFT JOIN.
    satirlar = db.sorgula("""
        SELECT l."logNo", l."islemZamani", l."basvuruNo",
               k."adi" || ' ' || k."soyadi" AS "ogrenci", l."eskiDurum", l."yeniDurum"
          FROM "IslemLog" l
          LEFT JOIN "Basvuru" b ON b."basvuruNo" = l."basvuruNo"
          LEFT JOIN "Kisi" k ON k."kisiNo" = b."ogrenciNo"
         ORDER BY l."logNo" DESC""")
    st.dataframe(satirlar, width="stretch", hide_index=True,
                 column_config={"logNo": "Log No", "islemZamani": "Zaman", "basvuruNo": "Başvuru",
                                "ogrenci": "Öğrenci", "eskiDurum": "Eski durum", "yeniDurum": "Yeni durum"})
    st.caption(f"{len(satirlar)} kayıt.")
