-- 66. bölüm: Kuyruklar
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 66.1  Sıradaki bildirimi al
--
-- bildirim tablosunda bildirim_id, metin ve durum var. bildirim_al(p_id OUT NUMBER) prosedürünü yaz:
-- durumu BEKLIYOR olan bildirimlerin en küçük numaralısını başka çalışanın kilitlediklerini atlayarak
-- alsın, durumunu ISLENIYOR yapsın, numarasını p_id ile versin. Bekleyen yoksa p_id boş kalsın. COMMIT
-- etme, onu çağıran yapacak.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS bildirim PURGE;
CREATE TABLE bildirim (bildirim_id NUMBER PRIMARY KEY, metin VARCHAR2(100), durum VARCHAR2(10) DEFAULT 'BEKLIYOR' NOT NULL);
INSERT INTO bildirim VALUES (3, 'Kargon yola çıktı', 'BEKLIYOR');
INSERT INTO bildirim VALUES (1, 'Kargon teslim edildi', 'GITTI');
INSERT INTO bildirim VALUES (2, 'Kargon şubede', 'BEKLIYOR');
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('66.1');

----------------------------------------------------------------------------------------------------
-- 66.2  Takılanları kurtar
--
-- Çalışan program mesajı ISLENIYOR yapıp kapandıysa mesaj sonsuza kadar öyle kalır. is_kuyrugu
-- tablosunda durumu ISLENIYOR olan ve alindi zamanı 10 dakikadan eski satırları tek UPDATE ile kurtar:
-- deneme bir artsın, yeni deneme 3 ya da üstüyse durum HATALI, değilse BEKLIYOR olsun. Diğer satırlara
-- dokunma.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS is_kuyrugu PURGE;
CREATE TABLE is_kuyrugu (is_id NUMBER PRIMARY KEY, durum VARCHAR2(10) NOT NULL, deneme NUMBER NOT NULL, alindi DATE);
INSERT INTO is_kuyrugu VALUES (1, 'ISLENIYOR', 0, SYSDATE - INTERVAL '40' MINUTE);
INSERT INTO is_kuyrugu VALUES (2, 'ISLENIYOR', 2, SYSDATE - INTERVAL '25' MINUTE);
INSERT INTO is_kuyrugu VALUES (3, 'ISLENIYOR', 1, SYSDATE - INTERVAL '30' MINUTE);
INSERT INTO is_kuyrugu VALUES (4, 'ISLENIYOR', 2, SYSDATE);
INSERT INTO is_kuyrugu VALUES (5, 'GITTI', 1, SYSDATE - INTERVAL '90' MINUTE);
INSERT INTO is_kuyrugu VALUES (6, 'BEKLIYOR', 0, NULL);
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('66.2');
