-- 38. bölüm: Trigger
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 38.1  Durum değişikliğinin izi
--
-- deneme_kargo tablosunda durum her değiştiğinde durum_izi tablosuna kargo numarasını, eski ve yeni
-- durumu yazan trg_durum_izi trigger'ını yaz. Aynı değer yeniden yazılırsa iz oluşmasın.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_kargo PURGE;
CREATE TABLE deneme_kargo AS SELECT gonderi_id, durum FROM gonderi;
DROP TABLE IF EXISTS durum_izi PURGE;
CREATE TABLE durum_izi (gonderi_id NUMBER, eski VARCHAR2(20), yeni VARCHAR2(20), ne_zaman DATE DEFAULT SYSDATE);

-- Komutunu buraya yaz:


SELECT * FROM kontrol('38.1');

----------------------------------------------------------------------------------------------------
-- 38.2  Yazılırken düzelt
--
-- deneme_telefon tablosuna kayıt eklenirken ya da güncellenirken telefon içindeki rakam olmayan her
-- şeyi silen ve başındaki 0'ı atan trg_telefon trigger'ını yaz. 0 (532) 111-22 33 şuna dönsün:
-- 5321112233.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_telefon PURGE;
CREATE TABLE deneme_telefon (no NUMBER, telefon VARCHAR2(30));

-- Komutunu buraya yaz:


SELECT * FROM kontrol('38.2');
