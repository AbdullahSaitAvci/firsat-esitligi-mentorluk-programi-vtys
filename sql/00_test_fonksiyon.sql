CREATE OR REPLACE FUNCTION "baglantiTesti"(ad TEXT)
RETURNS TEXT
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN 'Merhaba ' || ad || '! Veritabani: ' || current_database()
        || ', sunucu saati: ' || to_char(now(), 'DD.MM.YYYY HH24:MI');
END;
$$;
