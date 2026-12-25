-- PostgreSQL, 70. bölüm: Çok katlı sorgular: o tarihte geçerli kayıt
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 70.1  CASE'in iki kolu
--
-- Her şikâyet için sikayet_id ve bilgi getir. Şikâyet kapandıysa (kapanis dolu) bilgi sütununda
-- Kapandı yazsın, açıksa kargoyu taşıyan kuryenin adı yazsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('70.1');

----------------------------------------------------------------------------------------------------
-- 70.2  Ödeme alınırken kargo neredeydi?
--
-- Her ödeme için odeme_id, gonderi_id ve ödeme anında kargonun bulunduğu sube_id. Aynı anda birden çok
-- hareket varsa hareket_id'si büyük olan geçerli. Öncesinde hiç hareket yoksa sube_id boş kalsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('70.2');

----------------------------------------------------------------------------------------------------
-- 70.3  15 Şubat akşamı
--
-- Bütün kargolar için gonderi_id ve son_islem: 15 Şubat 2026 günü bittiğinde kargonun son hareketi
-- neydi? O güne kadar hiç hareketi yoksa Henüz yok yazsın. Aynı kargonun aynı anda iki hareketi
-- olmadığını varsayabilirsin.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('70.3');

----------------------------------------------------------------------------------------------------
-- 70.4  İki tablo, tek öykü
--
-- 1031 numaralı kargonun hareketlerini ve ödemelerini tek listede topla: tarih, olay, sube_id.
-- Hareketlerde olay işlemin adı, ödemelerde ODEME olsun. Ödeme satırında sube_id, ödeme anında geçerli
-- olan şube.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('70.4');

----------------------------------------------------------------------------------------------------
-- 70.5  Derindeki hatayı bul
--
-- Bu sorgu her şikâyetin yanına, şikâyet açıldığında kargonun bulunduğu şubenin adını yazmalıydı. Hata
-- vermiyor ama sube sütunu boş geliyor. Hangi katta ne eksik? Düzelt.

CREATE OR REPLACE VIEW cevap AS
SELECT k.sikayet_id,
       (SELECT s.ad
        FROM   sube s
        WHERE  s.sube_id =
               (SELECT h.sube_id
                FROM   hareket h
                WHERE  h.gonderi_id = k.gonderi_id
                AND    h.zaman = (SELECT MAX(x.zaman)
                                  FROM   hareket x
                                  WHERE  x.zaman <= k.acilis))) AS sube
FROM   sikayet k
;

SELECT * FROM kontrol('70.5');

----------------------------------------------------------------------------------------------------
-- 70.6  Katları azalt
--
-- Aşağıdaki sorgu doğru çalışıyor: her ödemenin yanına, ödeme anında kargonun bulunduğu şubenin
-- müdürünü yazıyor. Müdürü olmayan şubede Müdür yok, öncesinde hareket yoksa Hareket yok yazıyor. Aynı
-- sonucu veren, WITH kullanan ve şubeyi tek yerde bulan bir hale getir.

CREATE OR REPLACE VIEW cevap AS
SELECT o.odeme_id,
       CASE
         WHEN (SELECT MAX(h.sube_id) FROM hareket h
               WHERE  h.gonderi_id = o.gonderi_id
               AND    h.zaman <= o.odeme_tarihi) IS NULL
         THEN 'Hareket yok'
         ELSE COALESCE((SELECT c.ad FROM calisan c
                   WHERE  c.gorev = 'Şube Müdürü'
                   AND    c.sube_id =
                          (SELECT h.sube_id FROM hareket h
                           WHERE  h.hareket_id =
                                  (SELECT MAX(y.hareket_id) FROM hareket y
                                   WHERE  y.gonderi_id = o.gonderi_id
                                   AND    y.zaman =
                                          (SELECT MAX(x.zaman) FROM hareket x
                                           WHERE  x.gonderi_id = o.gonderi_id
                                           AND    x.zaman <= o.odeme_tarihi)))),
                  'Müdür yok')
       END AS mudur
FROM   odeme o
;

SELECT * FROM kontrol('70.6');

----------------------------------------------------------------------------------------------------
-- 70.7  Son tarih
--
-- Her kargo için gonderi_id ve son_tarih: kabul, teslim ve son ödeme tarihinin en yenisi. Aşağıdaki
-- sorgu teslim edilmemiş ya da ödemesi olmayan kargolarda yanılabiliyor. Düzelt. Hangisi boş olursa
-- olsun, dolu olanların en yenisi gelmeli.

CREATE OR REPLACE VIEW cevap AS
SELECT x.gonderi_id,
       CASE
         WHEN x.teslim_tarihi >= x.odeme
          AND x.teslim_tarihi >= x.kabul_tarihi THEN x.teslim_tarihi
         WHEN x.odeme >= x.teslim_tarihi
          AND x.odeme >= x.kabul_tarihi         THEN x.odeme
         ELSE x.kabul_tarihi
       END AS son_tarih
FROM  (SELECT g.gonderi_id, g.kabul_tarihi, g.teslim_tarihi,
              (SELECT MAX(o.odeme_tarihi)
               FROM   odeme o
               WHERE  o.gonderi_id = g.gonderi_id) AS odeme
       FROM   gonderi g) x
;

SELECT * FROM kontrol('70.7');

----------------------------------------------------------------------------------------------------
-- 70.8  Başkasının sorgusunda saklı hata
--
-- Bir iş arkadaşın kurye raporunu bırakıp izne çıktı. Rapor hatasız çalışıyor ama hiçbir kurye için
-- şikâyet göstermiyor. Oysa şikâyetler var. sikayetli, kuryenin şikâyet gelen kargolarının sayısı
-- olmalı. Tek bir yeri değiştirerek düzelt. Sütunlar aynı kalsın: calisan_id, ad, teslim, sikayetli,
-- durum.

CREATE OR REPLACE VIEW cevap AS
SELECT t.calisan_id, t.ad, t.teslim, t.sikayetli,
       CASE
         WHEN t.sikayetli >= 2 THEN 'Görüşülecek'
         WHEN t.sikayetli = 1  THEN 'İzlenecek'
         WHEN t.teslim = 0     THEN 'Teslimatı yok'
         ELSE 'İyi'
       END AS durum
FROM  (SELECT c.calisan_id, c.ad,
              (SELECT COUNT(*)
               FROM   gonderi g
               WHERE  g.kurye_id = c.calisan_id
               AND    g.durum = 'TESLIM') AS teslim,
              (SELECT COUNT(*)
               FROM   gonderi g
               WHERE  g.kurye_id = c.calisan_id
               AND    g.gonderi_id IN
                      (SELECT k.sikayet_id
                       FROM   sikayet k)) AS sikayetli
       FROM   calisan c
       WHERE  c.gorev = 'Kurye') t
;

SELECT * FROM kontrol('70.8');
