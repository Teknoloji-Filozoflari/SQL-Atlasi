-- 41. bölüm: Dinamik SQL ve SQL injection
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 41.1  Güvenli hale getir
--
-- kargo_say fonksiyonu p_durum alıp o durumdaki kargo sayısını döndürüyor ama değeri metne
-- yapıştırıyor. Bind değişkeni kullanacak şekilde yeniden yaz. EXECUTE IMMEDIATE kalsın.

CREATE OR REPLACE FUNCTION kargo_say(p_durum IN VARCHAR2) RETURN NUMBER IS
  v_adet NUMBER;
BEGIN
  EXECUTE IMMEDIATE
    'SELECT COUNT(*) FROM gonderi WHERE durum = ''' || p_durum || ''''
    INTO v_adet;
  RETURN v_adet;
END;
/

SELECT * FROM kontrol('41.1');

----------------------------------------------------------------------------------------------------
-- 41.2  Güvenli sıralama
--
-- musteri_listesi adında bir fonksiyon yaz: p_sirala alsın ve müşterilerin musteri_id, ad listesini o
-- sütuna göre sıralı bir SYS_REFCURSOR olarak döndürsün. Yalnızca AD, SEHIR ve KAYIT_TARIHI kabul
-- edilsin (büyük küçük harf fark etmesin). Başka bir şey gelirse -20400 hatası versin. Eşitlik olursa
-- musteri_id'ye göre sıralansın.

CREATE OR REPLACE FUNCTION musteri_listesi(p_sirala IN VARCHAR2) RETURN SYS_REFCURSOR IS
  c SYS_REFCURSOR;
BEGIN

  RETURN c;
END;
/

SELECT * FROM kontrol('41.2');
