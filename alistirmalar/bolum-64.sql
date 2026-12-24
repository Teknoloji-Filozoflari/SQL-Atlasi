-- 64. bölüm: MODEL: satırlar arasında formül
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 64.1  Nisan hedefi
--
-- Aylık gelirin altına, MODEL ile dördüncü ayı ekle: Mart gelirinin yüzde 20 fazlası. Sütunlar ay ve
-- gelir, aya göre sıralı.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('64.1');

----------------------------------------------------------------------------------------------------
-- 64.2  Hizmet hizmet üç ay
--
-- Her hizmet için 4, 5 ve 6. ayların gelirini tahmin et: her ay bir önceki ayın yüzde 5 fazlası, tam
-- liraya yuvarlanmış. Yalnızca tahmin satırları gelsin. Sütunlar hizmet, ay, gelir. Hizmete, sonra aya
-- göre sırala.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('64.2');

----------------------------------------------------------------------------------------------------
-- 64.3  Ödeme planı
--
-- Leylek Kargo 9.000 liralık bir borcu aylık yüzde 1,9 faizle, ayda 2.000 lira ödeyerek kapatacak. Ay
-- ay kalan borcu göster. İlk satır ay = 0, kalan = 9000 olsun, son satırda kalan 0 olsun. Her ay önce
-- faiz eklenir (kuruşa yuvarla), sonra ödeme düşülür. Sütunlar ay, kalan. MODEL ya da kendini çağıran
-- WITH, hangisi kolayına gelirse.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('64.3');
