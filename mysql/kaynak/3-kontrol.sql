-- Kontrol sistemi: cevabını gerçek veriyle sınar ve sonucu Türkçe anlatır.
CREATE TABLE IF NOT EXISTS kontrol_gunluk (
  soru     varchar(10)  NOT NULL,
  gecti    boolean      NOT NULL,
  zaman    datetime     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  gorunum  varchar(80)            -- cevap görünümünün o anki hâli
);

CREATE TABLE kontrol_soru (
  soru     varchar(10)   PRIMARY KEY,
  bolum    int           NOT NULL,
  baslik   varchar(200)  NOT NULL,
  tur      varchar(10)   NOT NULL,
  sirali   boolean       NOT NULL,
  cozum    text,
  nesne    varchar(64),
  testler  json,                  -- [[komut, komut], [komut]]: her iç dizi bir test bloğu
  ek       boolean       NOT NULL
);

-- Cevabın metninde bulunması ya da bulunmaması gereken yazılışlar (soru "EXISTS ile çöz" diyorsa).
CREATE TABLE kontrol_sart (
  soru     varchar(10)   NOT NULL,
  sira     int           NOT NULL,
  gerekli  boolean       NOT NULL,
  desen    varchar(400)  NOT NULL,
  mesaj    varchar(900)  NOT NULL,
  PRIMARY KEY (soru, sira)
);

-- İkinci denemede tablolara geçici olarak eklenen satırlar. soru '*' ise her soruda eklenir.
CREATE TABLE kontrol_ek (
  soru   varchar(10)  NOT NULL,
  sira   int          NOT NULL,
  komut  text         NOT NULL,
  PRIMARY KEY (soru, sira)
);

CREATE TABLE kontrol_yanlis (
  soru      varchar(10)  NOT NULL,
  sira      int          NOT NULL,
  sorgu     text         NOT NULL,
  aciklama  text         NOT NULL,
  PRIMARY KEY (soru, sira)
);

DROP PROCEDURE IF EXISTS kontrol_yaz;
DROP PROCEDURE IF EXISTS kontrol_isle;
DROP PROCEDURE IF EXISTS kontrol_esit;
DROP PROCEDURE IF EXISTS kontrol_dogru;
DROP PROCEDURE IF EXISTS kontrol_hata_bekle;
DROP PROCEDURE IF EXISTS kontrol_kur;
DROP PROCEDURE IF EXISTS kontrol_oku;
DROP PROCEDURE IF EXISTS kontrol_karsilastir;
DROP PROCEDURE IF EXISTS kontrol_yazilis;
DROP PROCEDURE IF EXISTS kontrol_neden;
DROP PROCEDURE IF EXISTS kontrol_farki_anlat;
DROP PROCEDURE IF EXISTS kontrol_sorgu;
DROP PROCEDURE IF EXISTS kontrol_test;
DROP PROCEDURE IF EXISTS kontrol;

DELIMITER //

-- Ekrana yazılacak satırları biriktirir. En sonda kontrol hepsini tek sonuç olarak verir.
CREATE PROCEDURE kontrol_yaz(p_durum text, p_aciklama text) SQL SECURITY INVOKER
BEGIN
  SET @kontrol_cikti = JSON_ARRAY_APPEND(@kontrol_cikti, '$', JSON_ARRAY(p_durum, p_aciklama));
END//

-- ---------------------------------------------------------- testlerin içinde kullanılan yardımcılar
CREATE PROCEDURE kontrol_isle(p_tuttu boolean, p_mesaj text) SQL SECURITY INVOKER
BEGIN
  IF p_tuttu THEN
    SET @kontrol_tamam = @kontrol_tamam + 1;
  ELSE
    SET @kontrol_kalan = JSON_ARRAY_APPEND(@kontrol_kalan, '$', LEFT(p_mesaj, 900));
  END IF;
END//

-- Sayılar metne çevrilip gelir: 12.50 ile 12.5 aynı sayılsın diye sondaki sıfırlar atılır.
CREATE PROCEDURE kontrol_esit(p_ad text, p_gelen text, p_beklenen text) SQL SECURITY INVOKER
BEGIN
  DECLARE g text DEFAULT IF(p_gelen REGEXP '^-?[0-9]+\\.[0-9]+$', TRIM(TRAILING '.' FROM TRIM(TRAILING '0' FROM p_gelen)), p_gelen);
  DECLARE b text DEFAULT IF(p_beklenen REGEXP '^-?[0-9]+\\.[0-9]+$', TRIM(TRAILING '.' FROM TRIM(TRAILING '0' FROM p_beklenen)), p_beklenen);
  CALL kontrol_isle(g COLLATE utf8mb4_0900_bin <=> b COLLATE utf8mb4_0900_bin,
                    CONCAT(p_ad, ' → beklenen: ', COALESCE(b, '(boş)'), ', gelen: ', COALESCE(IF(g = '', '''''', g), '(boş)')));
END//

CREATE PROCEDURE kontrol_dogru(p_ad text, p_kosul boolean) SQL SECURITY INVOKER
BEGIN
  CALL kontrol_isle(COALESCE(p_kosul, false), p_ad);
END//

-- Komutun verilen hata numarasıyla durmasını bekler. Komutun yaptığı her durumda geri alınır.
CREATE PROCEDURE kontrol_hata_bekle(p_ad text, p_komut text, p_kod int) SQL SECURITY INVOKER
BEGIN
  DECLARE v_kod  int DEFAULT 0;
  DECLARE v_msj  text;
  SAVEPOINT kontrol_hata;
  BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_kod = MYSQL_ERRNO, v_msj = MESSAGE_TEXT;
    SET @kontrol_hk = p_komut;
    PREPARE kontrol_hp FROM @kontrol_hk;
    EXECUTE kontrol_hp;
  END;
  ROLLBACK TO SAVEPOINT kontrol_hata;
  CALL kontrol_isle(v_kod = p_kod, CONCAT(p_ad, ' → ', p_kod,
       IF(v_kod = 0, ' hatası bekleniyordu, hiç hata çıkmadı', CONCAT(' bekleniyordu, gelen: ', v_kod, ' ', COALESCE(v_msj, '')))));
END//

-- ---------------------------------------------------------- bir sorgunun sonucunu metne çevir
-- Verilen sorguyu p_ad adıyla görünüm yapar (sorgu boşsa görünüm zaten vardır), yanına p_ad_s adında ikinci bir
-- görünüm koyar: her satırı tek bir metin olarak gösterir, böylece iki sonuç kolayca karşılaştırılır.
CREATE PROCEDURE kontrol_kur(p_ad varchar(40), p_sorgu text, OUT p_sutunlar text) SQL SECURITY INVOKER
BEGIN
  DECLARE v_bitti  boolean DEFAULT false;
  DECLARE v_ad     varchar(64);
  DECLARE v_tur    varchar(64);
  DECLARE x        text;
  DECLARE v_ifade  longtext;
  DECLARE c CURSOR FOR SELECT COLUMN_NAME, DATA_TYPE FROM information_schema.COLUMNS
                       WHERE  TABLE_SCHEMA = DATABASE() AND TABLE_NAME = p_ad ORDER BY ORDINAL_POSITION;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_bitti = true;
  IF p_sorgu IS NOT NULL THEN
    SET @kontrol_ks = CONCAT('CREATE OR REPLACE VIEW ', p_ad, ' AS\n', p_sorgu);
    PREPARE kontrol_kp FROM @kontrol_ks;
    EXECUTE kontrol_kp;
  END IF;
  OPEN c;
  dongu: LOOP
    FETCH c INTO v_ad, v_tur;
    IF v_bitti THEN
      LEAVE dongu;
    END IF;
    SET x = CONCAT('`', REPLACE(v_ad, '`', '``'), '`');
    SET p_sutunlar = CONCAT_WS(', ', p_sutunlar, v_ad);
    SET v_ifade = CONCAT_WS(', ', v_ifade, CONCAT('COALESCE(CONVERT(', CASE
      WHEN v_tur IN ('int', 'bigint', 'smallint', 'mediumint', 'tinyint', 'year') THEN x
      WHEN v_tur IN ('decimal', 'double', 'float') THEN
        CONCAT('REPLACE(TRIM(TRAILING ''.'' FROM TRIM(TRAILING ''0'' FROM CAST(', x, ' AS decimal(50, 6)))), ''.'', '','')')
      WHEN v_tur IN ('datetime', 'timestamp') THEN
        CONCAT('DATE_FORMAT(', x, ', IF(TIME(', x, ') = 0, ''%Y-%m-%d'', ''%Y-%m-%d %H:%i:%s''))')
      WHEN v_tur IN ('date', 'time', 'json') THEN x
      ELSE CONCAT('CASE WHEN ', x, ' = '''' THEN '''''''''''' WHEN LEFT(', x, ', 1) = ''{'' AND JSON_VALID(', x, ') THEN CAST(', x, ' AS json) ELSE LEFT(', x, ', 1000) END')
      END, ' USING utf8mb4), ''(boş)'') COLLATE utf8mb4_0900_bin'));
  END LOOP;
  CLOSE c;
  SET @kontrol_ks = CONCAT('CREATE OR REPLACE VIEW ', p_ad, '_s AS SELECT ', COALESCE(CONCAT('LEFT(CONCAT_WS('' | '', ', v_ifade, '), 1300) AS s'), '*'), ' FROM ', p_ad);
  PREPARE kontrol_kp FROM @kontrol_ks;
  EXECUTE kontrol_kp;
  DEALLOCATE PREPARE kontrol_kp;
END//

-- Satırları geçici tabloya sırasıyla alır. INSERT ... SELECT görünümdeki ORDER BY'ı dikkate almaz, imleç alır.
CREATE PROCEDURE kontrol_oku(p_hangi varchar(10)) SQL SECURITY INVOKER
BEGIN
  DECLARE v_bitti  boolean DEFAULT false;
  DECLARE v        text CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_bin;
  DECLARE i        int DEFAULT 0;
  DECLARE c CURSOR FOR SELECT s FROM cevap_s;
  DECLARE b CURSOR FOR SELECT s FROM kontrol_beklenen_s;
  DECLARE y CURSOR FOR SELECT s FROM kontrol_yanlisi_s;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_bitti = true;
  CASE p_hangi WHEN 'cevap' THEN OPEN c; WHEN 'beklenen' THEN OPEN b; ELSE OPEN y; END CASE;
  dongu: LOOP
    CASE p_hangi WHEN 'cevap' THEN FETCH c INTO v; WHEN 'beklenen' THEN FETCH b INTO v; ELSE FETCH y INTO v; END CASE;
    IF v_bitti OR i = 5000 THEN
      LEAVE dongu;
    END IF;
    SET i = i + 1;
    IF p_hangi = 'cevap' THEN
      INSERT INTO kontrol_a VALUES (i, v);
    ELSE
      INSERT INTO kontrol_b VALUES (i, v);
    END IF;
  END LOOP;
END//

-- cevap ile p_hangi görünümünü karşılaştırır. p_ek: önce deneme satırlarını ekle. Her durumda sonunda ROLLBACK.
-- Sonuç: {"a": satır, "b": satır, "eksik": kaç, "fazla": kaç, "eksik1": ..., "fazla1": ..., "fark": sırası ayrılan ilk satır, "farka", "farkb", "hata"}
CREATE PROCEDURE kontrol_karsilastir(p_soru varchar(10), p_ek boolean, p_hangi varchar(10), OUT p json) SQL SECURITY INVOKER
BEGIN
  DECLARE v_adim   varchar(10) DEFAULT 'ek';
  DECLARE v_bitti  boolean DEFAULT false;
  DECLARE v_msj    text;
  DECLARE v_kod    int;
  DECLARE v_komut  text;
  DECLARE na, nb, v_eksik, v_fazla, v_fark int DEFAULT 0;
  DECLARE v_eksik1, v_fazla1, v_farka, v_farkb text;
  DECLARE e CURSOR FOR SELECT komut FROM kontrol_ek WHERE soru IN ('*', p_soru) ORDER BY soru = p_soru, sira;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_bitti = true;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    GET DIAGNOSTICS CONDITION 1 v_kod = MYSQL_ERRNO, v_msj = MESSAGE_TEXT;
    ROLLBACK;
    SET p = JSON_OBJECT('hata', CONCAT(v_kod, ': ', v_msj), 'adim', v_adim);
  END;

  CREATE TEMPORARY TABLE IF NOT EXISTS kontrol_a (n int PRIMARY KEY, v text COLLATE utf8mb4_0900_bin NOT NULL);
  CREATE TEMPORARY TABLE IF NOT EXISTS kontrol_b (n int PRIMARY KEY, v text COLLATE utf8mb4_0900_bin NOT NULL);
  START TRANSACTION;
  DELETE FROM kontrol_a;
  DELETE FROM kontrol_b;
  IF p_ek THEN
    OPEN e;
    dongu: LOOP
      FETCH e INTO v_komut;
      IF v_bitti THEN
        LEAVE dongu;
      END IF;
      SET @kontrol_ks = v_komut;
      PREPARE kontrol_ep FROM @kontrol_ks;
      EXECUTE kontrol_ep;
    END LOOP;
    CLOSE e;
  END IF;
  SET v_adim = p_hangi;
  CALL kontrol_oku(p_hangi);
  SET v_adim = 'cevap';
  CALL kontrol_oku('cevap');
  SET v_adim = 'son';
  SELECT COUNT(*) INTO na FROM kontrol_a;
  SELECT COUNT(*) INTO nb FROM kontrol_b;
  -- Aynı satır iki tarafta farklı sayıda geçebilir: a'daki +1, b'deki -1 sayılır, toplamı sıfır olmayan ayrılır.
  SELECT COALESCE(SUM(GREATEST(-t, 0)), 0), COALESCE(SUM(GREATEST(t, 0)), 0) INTO v_eksik, v_fazla
  FROM  (SELECT v, SUM(y) AS t FROM (SELECT v, 1 AS y FROM kontrol_a UNION ALL SELECT v, -1 FROM kontrol_b) u GROUP BY v) f;
  IF v_eksik + v_fazla > 0 THEN
    SELECT MAX(IF(t < 0 AND sb = 1, v, NULL)), MAX(IF(t > 0 AND sa = 1, v, NULL)) INTO v_eksik1, v_fazla1
    FROM  (SELECT v, t, ROW_NUMBER() OVER (PARTITION BY SIGN(t) ORDER BY ia) AS sa, ROW_NUMBER() OVER (PARTITION BY SIGN(t) ORDER BY ib) AS sb
           FROM  (SELECT v, SUM(y) AS t, MIN(IF(y = 1, n, NULL)) AS ia, MIN(IF(y = -1, n, NULL)) AS ib
                  FROM  (SELECT v, 1 AS y, n FROM kontrol_a UNION ALL SELECT v, -1, n FROM kontrol_b) u GROUP BY v) f) g;
  ELSE
    SELECT a.n, a.v, b.v INTO v_fark, v_farka, v_farkb FROM kontrol_a a JOIN kontrol_b b ON b.n = a.n WHERE a.v <> b.v ORDER BY a.n LIMIT 1;
  END IF;
  ROLLBACK;
  SET p = JSON_OBJECT('a', na, 'b', nb, 'eksik', v_eksik, 'fazla', v_fazla, 'eksik1', v_eksik1, 'fazla1', v_fazla1,
                      'fark', v_fark, 'farka', v_farka, 'farkb', v_farkb);
END//

-- ---------------------------------------------------------- yazılış koşulları
-- Tutmayan ilk koşulun mesajı, hepsi tutuyorsa NULL. MySQL görünümü yorumsuz ve kendi yazışıyla saklar, desenler ona göre yazılır.
CREATE PROCEDURE kontrol_yazilis(p_soru varchar(10), p_nesne varchar(64), OUT p_mesaj text) SQL SECURITY INVOKER
BEGIN
  DECLARE v_metin  longtext;
  SELECT REPLACE(REPLACE(MAX(VIEW_DEFINITION), CONCAT('`', DATABASE(), '`.'), ''), '`', '') INTO v_metin
  FROM   information_schema.VIEWS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = p_nesne;
  SET p_mesaj = (SELECT mesaj FROM kontrol_sart
                 WHERE  soru = p_soru AND REGEXP_LIKE(COALESCE(v_metin, ''), desen, 'i') <> gerekli
                 ORDER  BY sira LIMIT 1);
END//

-- ---------------------------------------------------------- SORGU
-- Aynı sonucu veren bilinen bir yanlış varsa açıklaması
CREATE PROCEDURE kontrol_neden(p_soru varchar(10), p_ek boolean, p_sirali boolean, OUT p_neden text) SQL SECURITY INVOKER
BEGIN
  DECLARE v_bitti  boolean DEFAULT false;
  DECLARE v_sorgu, v_aciklama, v_sut text;
  DECLARE f        json;
  DECLARE c CURSOR FOR SELECT sorgu, aciklama FROM kontrol_yanlis WHERE soru = p_soru ORDER BY sira;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_bitti = true;
  OPEN c;
  dongu: LOOP
    FETCH c INTO v_sorgu, v_aciklama;
    IF v_bitti THEN
      LEAVE dongu;
    END IF;
    SET f = NULL;
    BEGIN
      DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN END;     -- örnek yanlış sorgu çalışmadıysa atla
      CALL kontrol_kur('kontrol_yanlisi', v_sorgu, v_sut);
      CALL kontrol_karsilastir(p_soru, p_ek, 'yanlis', f);
    END;
    SET v_bitti = false;
    IF f->'$.eksik' = 0 AND f->'$.fazla' = 0 AND (NOT p_sirali OR f->'$.fark' = 0) THEN
      SET p_neden = v_aciklama;
      LEAVE dongu;
    END IF;
  END LOOP;
END//

-- Tutmayan bir sonucu anlatır. p_ek: karşılaştırma eklenen deneme satırlarıyla yapıldı
CREATE PROCEDURE kontrol_farki_anlat(p_soru varchar(10), p_sirali boolean, p_ek boolean, f json, s_sut text, b_sut text) SQL SECURITY INVOKER
BEGIN
  DECLARE v_sirada  boolean DEFAULT p_sirali AND f->'$.eksik' = 0 AND f->'$.fazla' = 0;
  DECLARE v_neden   text;
  IF p_ek THEN
    CALL kontrol_yaz('BU VERİDE DOĞRU, AMA', CONCAT('Tablolardaki satırlarla sonuç tutuyor. Kontrol birkaç deneme satırı ekleyip sorgunu bir kere daha çalıştırdı, ',
      IF(v_sirada, 'bu sefer sıralama ayrıldı.', 'bu sefer sonuç ayrıldı.'), ' Eklenen satırlar geri alındı.'));
  ELSEIF v_sirada THEN
    CALL kontrol_yaz('AZ KALDI', 'Satırların hepsi doğru, sıralaması farklı. ORDER BY kısmına bak.');
  ELSE
    CALL kontrol_yaz('HENÜZ DEĞİL', IF(f->'$.a' <> f->'$.b',
      CONCAT('Satır sayısı farklı: sende ', f->'$.a', ', beklenen ', f->'$.b', '.'),
      CONCAT('Satır sayısı doğru (', f->'$.b', '), ama ', f->'$.eksik', ' satırın içeriği farklı.')));
  END IF;

  CALL kontrol_neden(p_soru, p_ek, v_sirada, v_neden);
  IF v_neden IS NOT NULL THEN
    CALL kontrol_yaz('NEDEN', v_neden);
  ELSEIF s_sut <> b_sut AND NOT EXISTS (
      SELECT 1 FROM JSON_TABLE(CONCAT('["', REPLACE(REPLACE(REPLACE(b_sut, '\\', '\\\\'), '"', '\\"'), ', ', '","'), '"]'), '$[*]' COLUMNS (ad text PATH '$')) x
      WHERE  FIND_IN_SET(x.ad COLLATE utf8mb4_0900_bin, REPLACE(s_sut, ', ', ',') COLLATE utf8mb4_0900_bin) = 0) THEN
    CALL kontrol_yaz('NEDEN', CONCAT('Sütunların sırası farklı. Beklenen sıra: ', b_sut));
    SET v_sirada = NULL;
  END IF;
  IF v_sirada AND p_ek THEN
    CALL kontrol_yaz(CONCAT('BEKLENEN ', f->'$.fark', '. SATIR'), f->>'$.farkb');
    CALL kontrol_yaz(CONCAT('SENDEKİ ', f->'$.fark', '. SATIR'), f->>'$.farka');
  ELSEIF v_sirada = false THEN
    IF f->'$.eksik' > 0 THEN
      CALL kontrol_yaz('SENDE OLMAYAN SATIR', f->>'$.eksik1');
    END IF;
    IF f->'$.fazla' > 0 THEN
      CALL kontrol_yaz('SENDE FAZLA OLAN SATIR', f->>'$.fazla1');
    END IF;
  END IF;
END//

CREATE PROCEDURE kontrol_sorgu(p_soru varchar(10), p_sirali boolean, p_cozum text, p_ek boolean) SQL SECURITY INVOKER
govde: BEGIN
  DECLARE v_an      varchar(80);
  DECLARE v_onceki  varchar(10);
  DECLARE v_neden, s_sut, b_sut, v_msj text;
  DECLARE v_kod, ns, nb int DEFAULT 0;
  DECLARE v_gecti   boolean DEFAULT false;
  DECLARE f         json;
  -- cevap görünümü en son ne zaman kuruldu?
  SELECT CONCAT(MAX(t.CREATE_TIME), ' ', LEFT(SHA2(MAX(v.VIEW_DEFINITION), 256), 32)) INTO v_an
  FROM   information_schema.VIEWS v JOIN information_schema.TABLES t ON t.TABLE_SCHEMA = v.TABLE_SCHEMA AND t.TABLE_NAME = v.TABLE_NAME
  WHERE  v.TABLE_SCHEMA = DATABASE() AND v.TABLE_NAME = 'cevap';
  IF v_an IS NULL THEN
    CALL kontrol_yaz('CEVAP YOK', 'Önce sorgunu CREATE OR REPLACE VIEW cevap AS satırının altına yazıp çalıştır, sonra kontrol et.');
    LEAVE govde;
  END IF;
  SET v_onceki = (SELECT soru FROM kontrol_gunluk WHERE gorunum = v_an AND gecti AND soru <> p_soru ORDER BY zaman DESC LIMIT 1);

  CALL kontrol_kur('kontrol_beklenen', p_cozum, b_sut);
  BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION GET DIAGNOSTICS CONDITION 1 v_kod = MYSQL_ERRNO, v_msj = MESSAGE_TEXT;
    CALL kontrol_kur('cevap', NULL, s_sut);
  END;
  IF v_kod = 0 THEN
    CALL kontrol_karsilastir(p_soru, false, 'beklenen', f);
    SET v_msj = f->>'$.hata';
  ELSE
    SET v_msj = CONCAT(v_kod, ': ', v_msj);
  END IF;
  IF v_msj IS NOT NULL THEN
    CALL kontrol_yaz('MYSQL HATASI', v_msj);
    LEAVE govde;
  END IF;
  SELECT SUM(TABLE_NAME = 'cevap'), SUM(TABLE_NAME = 'kontrol_beklenen') INTO ns, nb
  FROM   information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME IN ('cevap', 'kontrol_beklenen');

  IF ns = nb AND f->'$.eksik' = 0 AND f->'$.fazla' = 0 AND (NOT p_sirali OR f->'$.fark' = 0) THEN
    CALL kontrol_yazilis(p_soru, 'cevap', v_neden);
    IF v_neden IS NOT NULL THEN
      CALL kontrol_yaz('SONUÇ DOĞRU, AMA', v_neden);
    ELSE
      -- Eldeki veride rastlantıyla tutan cevabı yakalar: tablolara sınırda duran, boş ya da tekrar eden satırlar
      -- ekler, iki sorguyu yeniden karşılaştırır, sonra eklediği her şeyi geri alır.
      SET v_gecti = true, ns = f->'$.a';
      IF p_ek THEN
        CALL kontrol_karsilastir(p_soru, true, 'beklenen', f);
        IF f->>'$.adim' = 'cevap' THEN
          SET v_gecti = false;
          CALL kontrol_yaz('BU VERİDE DOĞRU, AMA', 'Tablolardaki satırlarla sonuç tutuyor. Kontrol birkaç deneme satırı ekleyince sorgun hata verdi. Eklenen satırlar geri alındı.');
          CALL kontrol_yaz('MYSQL HATASI', f->>'$.hata');
        ELSEIF f->'$.eksik' > 0 OR f->'$.fazla' > 0 OR p_sirali AND f->'$.fark' > 0 THEN
          SET v_gecti = false;
          CALL kontrol_farki_anlat(p_soru, p_sirali, true, f, s_sut, b_sut);
        END IF;                    -- satırlar eklenemediyse (tablolar değiştirilmiş) ikinci deneme yapılmaz
      END IF;
      IF v_gecti THEN
        CALL kontrol_yaz('DOĞRU', IF(ns = 1, 'Tek satırlık sonuç tutuyor.', CONCAT(ns, ' satırın hepsi tutuyor.')));
      END IF;
    END IF;
  ELSEIF v_onceki IS NOT NULL THEN
    CALL kontrol_yaz('ESKİ CEVAP', CONCAT('cevap görünümünde hâlâ ', v_onceki, ' sorusunun cevabı duruyor. ',
      p_soru, ' için yazdığın CREATE OR REPLACE VIEW komutunu çalıştır. Çalıştırdıysan ve hata verdiyse önce onu düzelt.'));
    LEAVE govde;
  ELSEIF ns <> nb THEN
    CALL kontrol_yaz('HENÜZ DEĞİL', CONCAT('Sütun sayısı farklı: sende ', ns, ', beklenen ', nb, '.'));
    CALL kontrol_neden(p_soru, false, false, v_neden);
    IF v_neden IS NOT NULL THEN
      CALL kontrol_yaz('NEDEN', v_neden);
    END IF;
    CALL kontrol_yaz('BEKLENEN SÜTUNLAR', b_sut);
  ELSE
    CALL kontrol_farki_anlat(p_soru, p_sirali, false, f, s_sut, b_sut);
  END IF;
  INSERT INTO kontrol_gunluk (soru, gecti, gorunum) VALUES (p_soru, v_gecti, v_an);
END//

-- ---------------------------------------------------------- NESNE, VERI
CREATE PROCEDURE kontrol_test(p_soru varchar(10), p_nesne varchar(64), p_testler json) SQL SECURITY INVOKER
govde: BEGIN
  DECLARE v_ad     varchar(64);
  DECLARE v_uyari, v_msj text;
  DECLARE v_acik   boolean DEFAULT true;
  DECLARE v_gecti  boolean DEFAULT false;
  DECLARE i, j, v_kalan int DEFAULT 0;
  IF p_nesne IS NOT NULL THEN
    SET v_ad = (SELECT ad FROM (SELECT TABLE_NAME AS ad FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE()
                                UNION ALL
                                SELECT ROUTINE_NAME FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = DATABASE()) x
                WHERE  LOWER(ad) = p_nesne ORDER BY BINARY ad = BINARY p_nesne DESC LIMIT 1);
    IF v_ad IS NULL THEN
      CALL kontrol_yaz('BULUNAMADI', CONCAT(p_nesne, ' adında bir nesne yok. Önce onu oluşturan komutu çalıştır, adını da kontrol et.'));
      LEAVE govde;
    ELSEIF BINARY v_ad <> BINARY p_nesne THEN
      CALL kontrol_yaz('BULUNAMADI', CONCAT('Adını ', v_ad, ' diye yazmışsın. Bu sunucuda tablo adlarında büyük küçük harf ayrıdır, küçük harfle yaz.'));
      LEAVE govde;
    END IF;
  END IF;

  -- Testlerin değiştirdiği her şey geri alınır. Senin açık bir transaction'ın varsa ona dokunulmaz, SAVEPOINT'e dönülür.
  BEGIN
    DECLARE CONTINUE HANDLER FOR 1305 SET v_acik = false;
    SAVEPOINT kontrol_yer;
    ROLLBACK TO SAVEPOINT kontrol_yer;
  END;
  IF NOT v_acik THEN
    START TRANSACTION;
  END IF;
  SET @kontrol_tamam = 0, @kontrol_kalan = JSON_ARRAY(), @kontrol_acik = v_acik;
  WHILE i < JSON_LENGTH(p_testler) DO
    SET j = 0;
    BEGIN
      DECLARE EXIT HANDLER FOR SQLEXCEPTION
      BEGIN
        GET DIAGNOSTICS CONDITION 1 v_msj = MESSAGE_TEXT;
        CALL kontrol_isle(false, CONCAT('Test çalışırken hata çıktı: ', v_msj));
      END;
      WHILE j < JSON_LENGTH(p_testler, CONCAT('$[', i, ']')) DO
        SET @kontrol_tk = JSON_UNQUOTE(JSON_EXTRACT(p_testler, CONCAT('$[', i, '][', j, ']')));
        PREPARE kontrol_tp FROM @kontrol_tk;
        EXECUTE kontrol_tp;
        SET j = j + 1;
      END WHILE;
    END;
    SET i = i + 1;
  END WHILE;
  IF v_acik THEN
    ROLLBACK TO SAVEPOINT kontrol_yer;
  ELSE
    ROLLBACK;
  END IF;

  SET v_kalan = JSON_LENGTH(@kontrol_kalan);
  IF v_kalan = 0 AND @kontrol_tamam > 0 THEN
    CALL kontrol_yazilis(p_soru, p_nesne, v_uyari);
    SET v_gecti = v_uyari IS NULL;
    CALL kontrol_yaz(IF(v_gecti, 'DOĞRU', 'SONUÇ DOĞRU, AMA'), COALESCE(v_uyari, CONCAT(@kontrol_tamam, ' testin hepsi geçti.')));
  ELSE
    CALL kontrol_yaz('HENÜZ DEĞİL', CONCAT(v_kalan + @kontrol_tamam, ' testten ', @kontrol_tamam, ' tanesi geçti.'));
    SET i = 0;
    WHILE i < LEAST(v_kalan, 5) DO
      CALL kontrol_yaz('TUTMAYAN TEST', JSON_UNQUOTE(JSON_EXTRACT(@kontrol_kalan, CONCAT('$[', i, ']'))));
      SET i = i + 1;
    END WHILE;
  END IF;
  INSERT INTO kontrol_gunluk (soru, gecti) VALUES (p_soru, v_gecti);
END//

-- ---------------------------------------------------------- giriş
CREATE PROCEDURE kontrol(p_soru varchar(20)) SQL SECURITY INVOKER
BEGIN
  DECLARE v_soru   varchar(10);
  DECLARE v_tur    varchar(10);
  DECLARE v_sirali, v_ek boolean;
  DECLARE v_cozum  text;
  DECLARE v_nesne  varchar(64);
  DECLARE v_test   json;
  SET @kontrol_cikti = JSON_ARRAY();
  SELECT soru, tur, sirali, ek, cozum, nesne, testler INTO v_soru, v_tur, v_sirali, v_ek, v_cozum, v_nesne, v_test
  FROM   kontrol_soru WHERE soru = TRIM(p_soru);
  IF v_soru IS NULL THEN
    CALL kontrol_yaz('SORU YOK', CONCAT('"', TRIM(p_soru), '" numaralı soru bulunamadı. Numarayı bölüm.soru biçiminde yaz, örneğin 11.2.'));
  ELSEIF v_tur = 'SORGU' THEN
    CALL kontrol_sorgu(v_soru, v_sirali, v_cozum, v_ek);
    DROP VIEW IF EXISTS cevap_s, kontrol_beklenen_s, kontrol_beklenen, kontrol_yanlisi_s, kontrol_yanlisi;
  ELSE
    CALL kontrol_test(v_soru, v_nesne, v_test);
  END IF;
  SELECT durum, aciklama
  FROM   JSON_TABLE(@kontrol_cikti, '$[*]' COLUMNS (n FOR ORDINALITY, durum varchar(100) PATH '$[0]', aciklama text PATH '$[1]')) x
  ORDER  BY n;
END//

DELIMITER ;

CREATE OR REPLACE SQL SECURITY INVOKER VIEW ilerleme AS
SELECT q.bolum,
       COUNT(*)       AS soru_sayisi,
       COUNT(g.soru)  AS cozulen,
       GROUP_CONCAT(CASE WHEN g.soru IS NULL THEN q.soru END ORDER BY CAST(SUBSTRING_INDEX(q.soru, '.', -1) AS unsigned) SEPARATOR ', ') AS kalan
FROM   kontrol_soru q
LEFT   JOIN (SELECT DISTINCT soru FROM kontrol_gunluk WHERE gecti) g ON g.soru = q.soru
GROUP  BY q.bolum
ORDER  BY q.bolum;
