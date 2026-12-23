-- 61. bölüm: Uygulamadan bağlanmak: .NET, Java, Python
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 61.1  Döngüyü tek sorguya çevir
--
-- Bir ekranın kodu kurumsal müşterileri okuyor, sonra her biri için şunu çalıştırıyor:
--
--     SELECT COUNT(*), MAX(kabul_tarihi)
--     FROM   gonderi
--     WHERE  gonderen_id = :musteri_id
--
-- Yedi müşteri, sekiz gidiş dönüş. Aynı listeyi tek sorguyla getir: musteri, kargo_sayisi, son_kabul.
-- Hiç kargosu olmayan müşteri de 0 ve boş tarihle listede kalsın. Müşteri numarasına göre sırala.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('61.1');

----------------------------------------------------------------------------------------------------
-- 61.2  Arama ekranının prosedürü
--
-- Ekranda iki kutu var: şehir ve müşteri tipi. İkisi de boş bırakılabilir, boş kutu "fark etmez" demek
-- ve prosedüre NULL gelir. musteri_ara prosedürünü yaz: p_liste uyan müşterileri (ad, sehir, tip) ada
-- göre sıralı versin, p_adet kaç kişi olduğunu söylesin.

CREATE OR REPLACE PROCEDURE musteri_ara (
  p_sehir IN  VARCHAR2,
  p_tip   IN  VARCHAR2,
  p_adet  OUT NUMBER,
  p_liste OUT SYS_REFCURSOR
) IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('61.2');

----------------------------------------------------------------------------------------------------
-- 61.3  Barkod okuyucu
--
-- Bu kez cevabı DBeaver'da değil, istediğin dilde bir programla vereceksin. Okuyucudan dört barkod
-- geldi: LK2600418, LK2602268, YANLIS-01, LK2602305.
--
-- Programın her barkod için odev_61_okutma tablosuna bir satır yazsın: takip_no ve kargo bulunduysa
-- gonderi_id. Bulunamayanın gonderi_id'si boş kalsın, program durmasın. Dört satırın hepsi tek
-- transaction'da kaydedilsin. Bitince DBeaver'da kontrol et. Yeniden denemek için aşağıdaki hazırlığı
-- tekrar çalıştır.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_61_okutma PURGE;

CREATE TABLE odev_61_okutma (
  okutma_id  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  takip_no   VARCHAR2(12) NOT NULL,
  gonderi_id NUMBER(8) REFERENCES gonderi
) ROWDEPENDENCIES;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('61.3');
