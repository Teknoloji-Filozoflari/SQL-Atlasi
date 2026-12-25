-- 26. bölüm: Transaction, kilit ve geçmişe bakmak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 26.1  Yalnızca silmeyi geri al
--
-- deneme_tarife üzerinde sırayla: bütün HIZLI fiyatları 20 artır, on_silme adında bir savepoint koy,
-- bütün AYNI_GUN satırlarını sil, savepoint'e dön, COMMIT et. DBeaver'da hepsini seçip birlikte
-- çalıştır (Alt+X). ORA-01086 çıkarsa bağlantın Auto kalmıştır, Manual commit'e geç.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_tarife PURGE;
CREATE TABLE deneme_tarife AS SELECT * FROM tarife;

UPDATE deneme_tarife SET ;

SAVEPOINT ;

SELECT * FROM kontrol('26.1');

----------------------------------------------------------------------------------------------------
-- 26.2  Kaybolanı bul
--
-- silinen_deneme tablosundan yanlışlıkla satır silindi ve COMMIT edildi. Silmeden önceki halinden
-- eksik satırları geri ekle. Hazırlığın son satırı sana silmeden birkaç saniye önceki anı yazdırır,
-- onu kullan.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS silinen_deneme PURGE;
CREATE TABLE silinen_deneme AS SELECT sube_id, ad, sehir FROM sube WHERE sube_id <= 10;
BEGIN
  DBMS_SESSION.SLEEP(20);
END;
/
DELETE FROM silinen_deneme WHERE sube_id > 5;
COMMIT;
SELECT TO_CHAR(SYSTIMESTAMP - INTERVAL '8' SECOND, 'YYYY-MM-DD HH24:MI:SS') AS silmeden_once FROM dual;

INSERT INTO silinen_deneme
SELECT *
FROM   silinen_deneme AS OF TIMESTAMP 
WHERE  ;

SELECT * FROM kontrol('26.2');
