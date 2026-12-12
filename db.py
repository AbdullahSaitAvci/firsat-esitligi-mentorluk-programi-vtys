# =====================================================================
# db.py  -  Veritabanı bağlantısı ve ortak yardımcılar
# Mentorluk Programı Yönetim Sistemi (BSM211 VTYS)  |  A3: uygulama
#
# Database-First (G-05): veritabanı 01..05 betikleriyle ÖNCE kuruldu; bu
# uygulama mevcut şemaya bağlanır, tablo üretmez.
# Tüm sorgular PARAMETRELİDİR: kullanıcı girdisi SQL metnine eklenmez,
# %s yer tutucularıyla sürücüye ayrıca verilir (SQL enjeksiyonuna karşı).
#
# Lejant: PK/FK = birincil/yabancı anahtar, T1..T5 = tetikleyiciler (04).
# =====================================================================
import psycopg
from psycopg.rows import dict_row
import streamlit as st


def baglan():
    """Yeni bağlantı açar. Bilgiler .streamlit/secrets.toml içindeki [db]
    bölümünden gelir (depoya girmez, bkz. .gitignore).
    dict_row: satırlar sütun adıyla okunur (satir["adi"])."""
    return psycopg.connect(**st.secrets["db"], row_factory=dict_row)


def sorgula(sql, params=None):
    """SELECT çalıştırır, satırları sözlük listesi olarak döndürür.
    Fonksiyon çağrıları da buradan yapılır: SELECT "donemRaporu"(%s)."""
    # 'with' bağlantıyı iş bitince kapatır; hata olursa ROLLBACK, yoksa COMMIT yapar.
    with baglan() as con:
        with con.cursor() as cur:
            cur.execute(sql, params)
            return cur.fetchall()


def calistir(sql, params=None):
    """INSERT / UPDATE / DELETE / CALL çalıştırır, etkilenen satır sayısını verir.
    Tetikleyici ya da kısıt hata verirse psycopg.Error fırlar (ekranlar yakalar)."""
    with baglan() as con:
        with con.cursor() as cur:
            cur.execute(sql, params)
            return cur.rowcount


def toplu_calistir(komutlar):
    """Birkaç komutu TEK işlemde çalıştırır: biri hata verirse hepsi geri alınır.
    komutlar = [(sql, params), (sql, params), ...]"""
    with baglan() as con:
        with con.cursor() as cur:
            for sql, params in komutlar:
                cur.execute(sql, params)


def hata_goster(e):
    """Veritabanı hatasını kullanıcıya gösterir. Tetikleyicilerin RAISE EXCEPTION
    mesajı message_primary'de gelir (ör. "Mentörün kapasitesi dolu ...");
    kısıt ihlallerinde kısıt adı da yazılır (ör. eslesmeCheck4)."""
    st.error(e.diag.message_primary or str(e))
    if e.diag.constraint_name:
        st.caption(f"İhlal edilen kısıt: {e.diag.constraint_name}")


def mesaj_koy(metin):
    """Başarı mesajını saklar; ekran yeniden çizilince (st.rerun) mesaj_goster() gösterir.
    Böylece tablolar güncellenir ama kullanıcı mesajı görmeye devam eder."""
    st.session_state["_mesaj"] = metin


def mesaj_goster():
    """Saklanan başarı mesajını gösterir.
    ÖNEMLİ: st.empty() her çalıştırmada, mesaj olsun olmasın, sayfada AYNI yerde
    tek bir öğe oluşturur. Mesaj olduğu çalıştırmada st.success'i doğrudan
    eklersek sekmelerin üstündeki öğe sayısı değişir; Streamlit sekmeleri yeni
    öğe sanıp ilk sekmeye döner ve alttaki hata mesajı görünmez olurdu
    (ör. başarılı eklemeden hemen sonra aynı e-postayı tekrar eklemek)."""
    yer = st.empty()
    metin = st.session_state.pop("_mesaj", None)
    if metin:
        yer.success(metin)
