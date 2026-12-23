-- 50. bölüm: Oracle'ın içi: bellek, süreçler ve dosyalar
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 50.1  Elle değiştirilmiş ayarlar
--
-- Yeni devraldığın bir sunucuda ilk soru şudur: buraya kim, neyi ayarlamış? V$PARAMETER'da varsayılan
-- değerinde olmayan ayarları getir. Adı alt çizgiyle başlayanlar (Oracle'ın gizli ayarları) listede
-- olmasın. Sütunlar: name, value. Ada göre sırala.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('50.1');

----------------------------------------------------------------------------------------------------
-- 50.2  Bellek kime gitmiş?
--
-- SGA'nın büyüyüp küçülebilen parçaları (V$SGAINFO, resizeable = 'Yes') belleği nasıl paylaşmış?
-- Boyutu sıfır olanları alma. Sütunlar: name, mb (tam sayı), listedeki toplam içindeki yüzdesi pay
-- (tam sayı). Büyükten küçüğe, eşitlikte ada göre sırala.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('50.2');

----------------------------------------------------------------------------------------------------
-- 50.3  Doğru yerde miyim?
--
-- Canlı veritabanı sanıp test veritabanında (ya da tam tersi) çalışmak pahalı bir hatadır. Tek satır
-- döndüren odev_50_neredeyim view'ını yaz: kullanici, pdb, servis (küçük harf), acik_kalma
-- (instance'ın açık kaldığı tam gün sayısı).

-- Komutunu buraya yaz:


SELECT * FROM kontrol('50.3');
