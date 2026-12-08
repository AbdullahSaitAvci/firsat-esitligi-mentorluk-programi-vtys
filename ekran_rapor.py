# =====================================================================
# ekran_rapor.py  -  Dönem raporu  (G-18)
# Veritabanı nesnesi: donemRaporu(dönem) FONKSİYONU, SELECT ile çağrılır.
# =====================================================================
import streamlit as st

import db


def goster():
    st.title("Dönem Raporu")
    donemler = db.sorgula('SELECT "donemNo", "donemAdi" FROM "Donem" ORDER BY "donemNo" DESC')
    adi = {d["donemNo"]: d["donemAdi"] for d in donemler}
    donem = st.selectbox("Dönem", list(adi), format_func=lambda n: adi[n])

    st.caption("Veritabanı nesnesi: donemRaporu() fonksiyonu - mentör başına eşleşme ve görüşme özeti.")
    satirlar = db.sorgula('SELECT * FROM "donemRaporu"(%s)', (donem,))
    if not satirlar:
        st.info("Bu dönem için veri yok.")
        return

    c1, c2, c3 = st.columns(3)
    c1.metric("Aktif eşleşme", sum(s["aktifEslesme"] for s in satirlar))
    c2.metric("Tamamlanan eşleşme", sum(s["tamamlananEslesme"] for s in satirlar))
    c3.metric("Toplam görüşme", sum(s["toplamGorusme"] for s in satirlar))

    st.dataframe(satirlar, width="stretch", hide_index=True,
                 column_config={"mentorNo": "Mentör No", "mentorAdSoyad": "Mentör", "kapasite": "Kapasite",
                                "aktifEslesme": "Aktif", "tamamlananEslesme": "Tamamlanan",
                                "toplamGorusme": "Görüşme"})
    st.bar_chart({s["mentorAdSoyad"]: s["toplamGorusme"] for s in satirlar}, y_label="Görüşme sayısı")
