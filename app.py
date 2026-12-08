# =====================================================================
# app.py  -  Uygulamanın giriş noktası ve üst menü
# Çalıştırma:  streamlit run app.py
#
# Her ekran ayrı bir dosyadadır (ekran_*.py) ve goster() fonksiyonu sunar.
# st.navigation üst menüyü kurar; seçilen ekranın goster() işlevi çalışır.
# =====================================================================
import streamlit as st

import ekran_ogrenciler
import ekran_eslestirme
import ekran_gorusmeler
import ekran_rapor
import ekran_gunluk

st.set_page_config(page_title="Mentorluk Programı", page_icon="🎓", layout="wide")

menu = st.navigation(
    [
        st.Page(ekran_ogrenciler.goster, title="Öğrenciler", icon="🧑‍🎓", url_path="ogrenciler"),
        st.Page(ekran_eslestirme.goster, title="Başvuru ve Eşleştirme", icon="🤝", url_path="eslestirme"),
        st.Page(ekran_gorusmeler.goster, title="Görüşmeler ve Hedefler", icon="💬", url_path="gorusmeler"),
        st.Page(ekran_rapor.goster, title="Dönem Raporu", icon="📊", url_path="rapor"),
        st.Page(ekran_gunluk.goster, title="İşlem Günlüğü", icon="📜", url_path="gunluk"),
    ],
    position="top",
)
menu.run()
