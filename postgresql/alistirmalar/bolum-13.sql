-- PostgreSQL, 13. bölüm: İç içe SELECT: her satır için yeniden
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 13.1  Kendi türünün ortalamasını geçenler
--
-- Ücreti, aynı hizmetteki kargoların ücret ortalamasından yüksek olan kargoların gonderi_id, hizmet,
-- ucret değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('13.1');

----------------------------------------------------------------------------------------------------
-- 13.2  Aynı gün hizmeti almış müşteriler
--
-- En az bir kere AYNI_GUN hizmetiyle kargo göndermiş müşterilerin ad ve tip değerlerini EXISTS
-- kullanarak getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('13.2');

----------------------------------------------------------------------------------------------------
-- 13.3  Sorunsuz şubeler
--
-- Çıkış yaptığı kargolardan hiçbirine şikâyet gelmemiş şubelerin adını getir. Hiç kargo çıkarmamış
-- şubeler de sayılsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('13.3');

----------------------------------------------------------------------------------------------------
-- 13.4  Eksik ödemeler
--
-- Ödenen toplamı ücretinden az olan kargoların gonderi_id, ucret ve odenen değerlerini getir. Hiç
-- ödemesi olmayanlar da listeye girsin ve odenen 0 görünsün.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('13.4');

----------------------------------------------------------------------------------------------------
-- 13.5  Kurye başına son teslimat
--
-- Her kuryenin en son teslim ettiği kargoyu getir: kurye_id, gonderi_id, teslim_tarihi.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('13.5');

----------------------------------------------------------------------------------------------------
-- 13.6  Herkes mi gelmiş?
--
-- Aşağıdaki sorgu Nilüfer şubesinde (sube_id 5) çalışanların taşıdığı kargoları getirsin diye
-- yazılmış. Hata vermiyor ama kuryesi olan bütün kargolar geliyor. Hatayı bul ve düzelt.

CREATE OR REPLACE VIEW cevap AS
SELECT gonderi_id, alici_ad
FROM   gonderi
WHERE  kurye_id IN (SELECT kurye_id
                    FROM   calisan
                    WHERE  sube_id = 5)
;

SELECT * FROM kontrol('13.6');

----------------------------------------------------------------------------------------------------
-- 13.7  Müşteri başına en pahalı iki kargo
--
-- Her müşterinin en pahalı iki kargosunu getir: ad, gonderi_id, ucret. Aynı ücrette iki kargo varsa
-- numarası küçük olan önce gelsin. Hiç kargo göndermemiş müşteriler de listede kalsın, kargo sütunları
-- boş olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('13.7');
