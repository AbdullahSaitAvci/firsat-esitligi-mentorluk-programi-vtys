# app.py — Ortam testi: Streamlit arayüzünden PostgreSQL fonksiyonu çağırma.
# A3'te bu dosya ana uygulamaya dönüşecek.
import psycopg            # PostgreSQL sürücüsü (psycopg 3)
import streamlit as st    # web arayüzü

st.title("Bağlantı testi")
ad = st.text_input("Adın", value="Abdullah")

if st.button("Fonksiyonu çağır"):
    try:
        # Bağlantı bilgileri secrets.toml'dan okunur; şifre kodun içinde durmaz.
        with psycopg.connect(**st.secrets["db"]) as conn:
            with conn.cursor() as cur:
                # Parametreli sorgu: girdi %s yerine ayrı gönderilir, SQL metnine yapıştırılmaz
                # (SQL enjeksiyonunu önler). Fonksiyon adı çift tırnakta: tırnaksız yazılsa
                # PostgreSQL adı küçük harfe çevirirdi.
                cur.execute('SELECT "baglantiTesti"(%s)', (ad,))
                sonuc = cur.fetchone()[0]   # tek satır, tek sütun
        st.success(sonuc)
    except psycopg.Error as hata:
        st.error(f"Veritabanı hatası: {hata}")