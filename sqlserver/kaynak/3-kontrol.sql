-- Kontrol sistemi: cevabını gerçek veriyle sınar ve sonucu Türkçe anlatır.
IF OBJECT_ID(N'kontrol_gunluk') IS NULL
  CREATE TABLE kontrol_gunluk (
    soru   nvarchar(10)  NOT NULL,
    gecti  bit           NOT NULL,
    zaman  datetime2(3)  NOT NULL DEFAULT SYSDATETIME(),
    surum  nvarchar(60)            -- cevap prosedürünün o anki hâli
  );
GO

CREATE TABLE kontrol_soru (
  soru     nvarchar(10)   CONSTRAINT kontrol_soru_pk PRIMARY KEY,
  bolum    int            NOT NULL,
  baslik   nvarchar(200)  NOT NULL,
  tur      nvarchar(10)   NOT NULL,
  sirali   bit            NOT NULL,
  cozum    nvarchar(max),
  nesne    nvarchar(128),
  testler  nvarchar(max),
  ek       bit            NOT NULL
);

-- Cevabın metninde bulunması ya da bulunmaması gereken yazılışlar (soru "EXISTS ile çöz" diyorsa).
CREATE TABLE kontrol_sart (
  soru     nvarchar(10)   NOT NULL,
  sira     int            NOT NULL,
  gerekli  bit            NOT NULL,
  desen    nvarchar(400)  NOT NULL,
  mesaj    nvarchar(900)  NOT NULL,
  CONSTRAINT kontrol_sart_pk PRIMARY KEY (soru, sira)
);

-- İkinci denemede tablolara geçici olarak eklenen satırlar. soru '*' ise her soruda eklenir.
CREATE TABLE kontrol_ek (
  soru   nvarchar(10)   NOT NULL,
  sira   int            NOT NULL,
  komut  nvarchar(max)  NOT NULL,
  CONSTRAINT kontrol_ek_pk PRIMARY KEY (soru, sira)
);

CREATE TABLE kontrol_yanlis (
  soru      nvarchar(10)   NOT NULL,
  sira      int            NOT NULL,
  sorgu     nvarchar(max)  NOT NULL,
  aciklama  nvarchar(max)  NOT NULL,
  CONSTRAINT kontrol_yanlis_pk PRIMARY KEY (soru, sira)
);
GO

IF SCHEMA_ID(N'kontrol_motor') IS NULL EXEC (N'CREATE SCHEMA kontrol_motor');
GO

------------------------------------------------------------ değerleri metne çevir
CREATE OR ALTER FUNCTION kontrol_motor.sayi_yaz(@p decimal(38,6)) RETURNS nvarchar(50) AS
BEGIN
  RETURN REPLACE(TRIM(TRAILING '.' FROM TRIM(TRAILING '0' FROM CONVERT(varchar(50), @p))), '.', ',');
END;
GO

CREATE OR ALTER FUNCTION kontrol_motor.tarih_yaz(@p datetime2(0)) RETURNS nvarchar(20) AS
BEGIN
  RETURN REPLACE(CONVERT(varchar(19), @p, 120), ' 00:00:00', '');
END;
GO

CREATE OR ALTER FUNCTION kontrol_motor.deger_yaz(@p sql_variant) RETURNS nvarchar(4000) AS
BEGIN
  DECLARE @tur sysname = CONVERT(sysname, SQL_VARIANT_PROPERTY(@p, 'BaseType'));
  RETURN CASE
    WHEN @p IS NULL THEN N'(boş)'
    WHEN @tur IN ('float', 'real') THEN kontrol_motor.sayi_yaz(ROUND(CONVERT(float, @p), 6))
    WHEN @tur IN ('decimal', 'numeric', 'money', 'smallmoney', 'bigint', 'int', 'smallint', 'tinyint', 'bit') THEN kontrol_motor.sayi_yaz(CONVERT(decimal(38,6), @p))
    WHEN @tur IN ('date', 'datetime', 'datetime2', 'smalldatetime', 'datetimeoffset') THEN kontrol_motor.tarih_yaz(CONVERT(datetime2(0), @p))
    WHEN @tur = 'time' THEN CONVERT(nvarchar(8), CONVERT(time(0), @p))
    WHEN DATALENGTH(CONVERT(nvarchar(4000), @p)) = 0 THEN N''''''
    ELSE CONVERT(nvarchar(4000), @p)
  END;
END;
GO

------------------------------------------------------------ testlerin içinde kullanılan yardımcılar
-- Sonuçlar oturum değişkenlerinde (SESSION_CONTEXT) birikir: testlerin yaptığı her şey geri alınırken onlar kalır.
CREATE OR ALTER PROCEDURE kontrol_motor.isle @tuttu bit, @mesaj nvarchar(4000) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @ad nvarchar(128) = IIF(@tuttu = 1, N'kontrol_tamam', N'kontrol_kalan');
  DECLARE @n int = ISNULL(CONVERT(int, SESSION_CONTEXT(@ad)), 0) + 1;
  EXEC sp_set_session_context @ad, @n;
  IF @ad = N'kontrol_kalan'
  BEGIN
    SET @ad = CONCAT(N'kontrol_kalan_', @n);
    SET @mesaj = LEFT(@mesaj, 900);
    EXEC sp_set_session_context @ad, @mesaj;
  END;
END;
GO

CREATE OR ALTER PROCEDURE kontrol_motor.esit @ad nvarchar(400), @gelen sql_variant, @beklenen sql_variant AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @g nvarchar(4000) = kontrol_motor.deger_yaz(@gelen), @b nvarchar(4000) = kontrol_motor.deger_yaz(@beklenen);
  DECLARE @tuttu bit = IIF(@g = @b COLLATE Latin1_General_100_BIN2, 1, 0), @mesaj nvarchar(4000) = CONCAT(@ad, N' → beklenen: ', @b, N', gelen: ', @g);
  EXEC kontrol_motor.isle @tuttu, @mesaj;
END;
GO

CREATE OR ALTER PROCEDURE kontrol_motor.dogru @ad nvarchar(400), @kosul bit AS
BEGIN
  SET NOCOUNT ON;
  EXEC kontrol_motor.isle @kosul, @ad;
END;
GO

-- Komutun verilen numarayla hata vermesini bekler. Komutun yaptığı her durumda geri alınır.
CREATE OR ALTER PROCEDURE kontrol_motor.hata_bekle @ad nvarchar(400), @komut nvarchar(max), @kod int AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @gelen int = 0, @mesaj nvarchar(4000), @tuttu bit;
  SAVE TRANSACTION kontrol_hata;
  BEGIN TRY
    EXEC (@komut);
  END TRY
  BEGIN CATCH
    SELECT @gelen = ERROR_NUMBER(), @mesaj = ERROR_MESSAGE();
  END CATCH;
  IF XACT_STATE() = 1 ROLLBACK TRANSACTION kontrol_hata;
  -- Tekrar eden değer kısıtta 2627, tekil index'te 2601 verir. Sığmayan metin 2628, eski uyumluluk düzeyinde 8152.
  SET @tuttu = IIF(@gelen = @kod OR (@kod = 2627 AND @gelen = 2601) OR (@kod = 2628 AND @gelen = 8152), 1, 0);
  SET @mesaj = CONCAT(@ad, N' → ', @kod, IIF(@gelen = 0, N' numaralı hata bekleniyordu, hiç hata çıkmadı', CONCAT(N' numaralı hata bekleniyordu, gelen: ', @gelen, N' ', @mesaj)));
  EXEC kontrol_motor.isle @tuttu, @mesaj;
END;
GO

------------------------------------------------------------ bir sorgunun sonucunu metne çevir
-- Sonucu çağıranın #satir tablosuna yazar: her satır, değerleri | ile ayrılmış tek bir metin olur.
-- kim: s = senin cevabın, b = beklenen, y = bilinen bir yanlış
CREATE OR ALTER PROCEDURE kontrol_motor.oku @kim nchar(1), @sorgu nvarchar(max), @sutun nvarchar(max) = NULL OUTPUT, @sutun_sayisi int = NULL OUTPUT AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @kur nvarchar(max), @adlar nvarchar(max), @yaz nvarchar(max), @komut nvarchar(max);
  DELETE FROM #satir WHERE kim = @kim;

  SELECT @sutun_sayisi = COUNT(*),
         @sutun = STRING_AGG(CONVERT(nvarchar(max), ISNULL(NULLIF(name, N''), N'(adsız)')), N', ') WITHIN GROUP (ORDER BY column_ordinal),
         @adlar = STRING_AGG(CONVERT(nvarchar(max), c), N', ') WITHIN GROUP (ORDER BY column_ordinal),
         @kur = STRING_AGG(CONVERT(nvarchar(max), CONCAT(c, N' ', system_type_name, IIF(collation_name IS NULL, N'', N' COLLATE ' + collation_name), N' NULL')), N', ')
                WITHIN GROUP (ORDER BY column_ordinal),
         @yaz = STRING_AGG(CONVERT(nvarchar(max), CONCAT(N'ISNULL(', CASE
                  WHEN tur IN ('float', 'real') THEN CONCAT(N'kontrol_motor.sayi_yaz(ROUND(', c, N', 6))')
                  WHEN tur IN ('decimal', 'numeric', 'money', 'smallmoney', 'bigint', 'int', 'smallint', 'tinyint', 'bit') THEN CONCAT(N'kontrol_motor.sayi_yaz(', c, N')')
                  WHEN tur IN ('date', 'datetime', 'datetime2', 'smalldatetime', 'datetimeoffset') THEN CONCAT(N'kontrol_motor.tarih_yaz(', c, N')')
                  WHEN tur = 'time' THEN CONCAT(N'CONVERT(nvarchar(8), ', c, N', 108)')
                  WHEN tur IN ('binary', 'varbinary', 'timestamp') THEN CONCAT(N'CONVERT(nvarchar(max), CONVERT(varbinary(max), ', c, N'), 1)')
                  WHEN tur IN ('char', 'nchar') THEN CONCAT(N'CONVERT(nvarchar(max), RTRIM(', c, N'))')
                  ELSE CONCAT(N'CASE WHEN DATALENGTH(', c, N') = 0 THEN N'''''''''''' ELSE LEFT(CONVERT(nvarchar(max), ', c, N'), 1000) END') END,
                N', N''(boş)'')')), N', N'' | '', ') WITHIN GROUP (ORDER BY column_ordinal)
  FROM  (SELECT *, CONCAT(N'c', column_ordinal) AS c, LEFT(system_type_name, CHARINDEX('(', system_type_name + '(') - 1) AS tur
         FROM   sys.dm_exec_describe_first_result_set(@sorgu, NULL, 0)
         WHERE  system_type_name IS NOT NULL AND is_hidden = 0) x;

  IF @sutun_sayisi = 0
  BEGIN                                     -- sorgu çalışmıyor: çalıştırıp SQL Server'ın kendi hatasını çıkar
    CREATE TABLE #yok (x int);
    INSERT INTO #yok EXEC (@sorgu);
    THROW 50001, N'Sorgu bir sonuç tablosu döndürmüyor.', 1;
  END;
  SET @komut = CONCAT(N'CREATE TABLE #x (n int IDENTITY, ', @kur, N'); INSERT INTO #x (', @adlar, N') EXEC (@sorgu);
    INSERT INTO #satir (kim, n, satir) SELECT TOP (5000) @kim, n, LEFT(CONCAT(N'''', ', @yaz, N'), 1300) FROM #x ORDER BY n;');
  EXEC sp_executesql @komut, N'@sorgu nvarchar(max), @kim nchar(1)', @sorgu, @kim;
END;
GO

-- #satir içindeki iki sonucu karşılaştırır (tekrar sayısı da sayılır)
CREATE OR ALTER PROCEDURE kontrol_motor.karsilastir @a nchar(1), @b nchar(1), @sirali bit, @tuttu bit OUTPUT,
  @eksik int = NULL OUTPUT, @fazla int = NULL OUTPUT, @ilk_eksik nvarchar(1300) = NULL OUTPUT, @ilk_fazla nvarchar(1300) = NULL OUTPUT AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @fark TABLE (kim nchar(1), n int, satir nvarchar(1300));
  INSERT INTO @fark
  SELECT x.kim, x.n, x.satir
  FROM  (SELECT kim, n, satir, ROW_NUMBER() OVER (PARTITION BY kim, satir ORDER BY n) AS kacinci FROM #satir WHERE kim IN (@a, @b)) x
  LEFT   JOIN (SELECT kim, satir, COUNT(*) AS adet FROM #satir WHERE kim IN (@a, @b) GROUP BY kim, satir) y ON y.satir = x.satir AND y.kim <> x.kim
  WHERE  x.kacinci > ISNULL(y.adet, 0);
  SELECT @eksik = ISNULL(SUM(IIF(kim = @b, 1, 0)), 0), @fazla = ISNULL(SUM(IIF(kim = @a, 1, 0)), 0) FROM @fark;
  SET @ilk_eksik = (SELECT TOP (1) satir FROM @fark WHERE kim = @b ORDER BY n);
  SET @ilk_fazla = (SELECT TOP (1) satir FROM @fark WHERE kim = @a ORDER BY n);
  SET @tuttu = IIF(@eksik + @fazla = 0, 1, 0);
  IF @tuttu = 1 AND @sirali = 1 AND EXISTS (SELECT 1 FROM #satir x JOIN #satir y ON y.n = x.n AND y.kim = @b WHERE x.kim = @a AND x.satir <> y.satir)
    SET @tuttu = 0;
END;
GO

------------------------------------------------------------ yazılış koşulları
-- Cevabın metni. Yorumlar ve baştaki CREATE ... AS atılır: "-- JOIN yok" yazan ceza yemesin,
-- "WITH ile başlasın" diyen koşul da sorgunun kendisine baksın.
CREATE OR ALTER FUNCTION kontrol_motor.cevap_metni(@nesne nvarchar(128)) RETURNS nvarchar(4000) AS
BEGIN
  DECLARE @m nvarchar(4000) = CONVERT(nvarchar(4000), OBJECT_DEFINITION(OBJECT_ID(@nesne)));
  SET @m = REGEXP_REPLACE(@m, N'/\*.*?\*/', N' ', 1, 0, 's');
  SET @m = REGEXP_REPLACE(@m, N'--[^\n]*', N' ');
  RETURN REGEXP_REPLACE(@m, N'^\s*CREATE\s+(OR\s+ALTER\s+)?(PROCEDURE|PROC|VIEW)\s+[^\s(]+\s*(\([^)]*\)\s*)?AS\s', N'', 1, 1, 'i');
END;
GO

------------------------------------------------------------ SORGU
-- Aynı sonucu veren bilinen bir yanlış varsa açıklaması
CREATE OR ALTER PROCEDURE kontrol_motor.neden @soru nvarchar(10), @sirali bit, @neden nvarchar(max) OUTPUT AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @sira int = 0, @sorgu nvarchar(max), @aciklama nvarchar(max), @tuttu bit;
  SET @neden = NULL;
  WHILE 1 = 1
  BEGIN
    SELECT TOP (1) @sira = sira, @sorgu = sorgu, @aciklama = aciklama FROM kontrol_yanlis WHERE soru = @soru AND sira > @sira ORDER BY sira;
    IF @@ROWCOUNT = 0 RETURN;
    SET @tuttu = 0;
    BEGIN TRY
      EXEC kontrol_motor.oku N'y', @sorgu;
      EXEC kontrol_motor.karsilastir N's', N'y', @sirali, @tuttu OUTPUT;
    END TRY
    BEGIN CATCH
      IF XACT_STATE() = -1 RETURN;          -- örnek yanlış sorgu çalışmadıysa atla
    END CATCH;
    IF @tuttu = 1
    BEGIN
      SET @neden = @aciklama;
      RETURN;
    END;
  END;
END;
GO

-- Tutmayan bir sonucu anlatır. @ek: karşılaştırma eklenen deneme satırlarıyla yapıldı
CREATE OR ALTER PROCEDURE kontrol_motor.farki_anlat @soru nvarchar(10), @sirali bit, @ek bit, @s_sutun nvarchar(max), @b_sutun nvarchar(max) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @tuttu bit, @eksik int, @fazla int, @ilk_eksik nvarchar(1300), @ilk_fazla nvarchar(1300), @neden nvarchar(max), @sirada bit, @n int,
          @s_say int = (SELECT COUNT(*) FROM #satir WHERE kim = N's'), @b_say int = (SELECT COUNT(*) FROM #satir WHERE kim = N'b');
  EXEC kontrol_motor.karsilastir N's', N'b', 0, @tuttu OUTPUT, @eksik OUTPUT, @fazla OUTPUT, @ilk_eksik OUTPUT, @ilk_fazla OUTPUT;
  SET @sirada = IIF(@sirali = 1 AND @eksik + @fazla = 0, 1, 0);

  INSERT INTO #sonuc (durum, aciklama)
  SELECT CASE WHEN @ek = 1 THEN N'BU VERİDE DOĞRU, AMA' WHEN @sirada = 1 THEN N'AZ KALDI' ELSE N'HENÜZ DEĞİL' END,
         CASE WHEN @ek = 1 THEN CONCAT(N'Tablolardaki satırlarla sonuç tutuyor. Kontrol birkaç deneme satırı ekleyip sorgunu bir kere daha çalıştırdı, ',
                                       IIF(@sirada = 1, N'bu sefer sıralama ayrıldı.', N'bu sefer sonuç ayrıldı.'), N' Eklenen satırlar geri alındı.')
              WHEN @sirada = 1 THEN N'Satırların hepsi doğru, sıralaması farklı. ORDER BY kısmına bak.'
              WHEN @s_say <> @b_say THEN CONCAT(N'Satır sayısı farklı: sende ', @s_say, N', beklenen ', @b_say, N'.')
              ELSE CONCAT(N'Satır sayısı doğru (', @b_say, N'), ama ', @eksik, N' satırın içeriği farklı.') END;

  EXEC kontrol_motor.neden @soru, @sirada, @neden OUTPUT;
  IF @neden IS NOT NULL
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'NEDEN', @neden);
  ELSE IF @s_sutun <> @b_sutun AND NOT EXISTS (SELECT value FROM STRING_SPLIT(@b_sutun, N',') EXCEPT SELECT value FROM STRING_SPLIT(N' ' + @s_sutun, N',')
                                              EXCEPT SELECT LTRIM(value) FROM STRING_SPLIT(@s_sutun, N','))
  BEGIN
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'NEDEN', CONCAT(N'Sütunların sırası farklı. Beklenen sıra: ', @b_sutun));
    RETURN;
  END;
  IF @sirada = 1
  BEGIN
    IF @ek = 1
    BEGIN
      SELECT TOP (1) @n = x.n, @ilk_fazla = x.satir, @ilk_eksik = y.satir
      FROM   #satir x JOIN #satir y ON y.n = x.n AND y.kim = N'b' WHERE x.kim = N's' AND x.satir <> y.satir ORDER BY x.n;
      INSERT INTO #sonuc (durum, aciklama) VALUES (CONCAT(N'BEKLENEN ', @n, N'. SATIR'), @ilk_eksik), (CONCAT(N'SENDEKİ ', @n, N'. SATIR'), @ilk_fazla);
    END;
    RETURN;
  END;
  IF @eksik > 0 INSERT INTO #sonuc (durum, aciklama) VALUES (N'SENDE OLMAYAN SATIR', @ilk_eksik);
  IF @fazla > 0 INSERT INTO #sonuc (durum, aciklama) VALUES (N'SENDE FAZLA OLAN SATIR', @ilk_fazla);
END;
GO

-- Eldeki veride rastlantıyla tutan cevabı yakalar: tablolara sınırda duran, boş ya da tekrar eden
-- satırlar ekler, iki sorguyu yeniden karşılaştırır, sonra eklediği her şeyi geri alır.
-- Geri alırken #sonuc tablosuna yazılanlar da gider, bu yüzden sonuç önce bir değişkene alınır.
CREATE OR ALTER PROCEDURE kontrol_motor.ek_satirlarda @soru nvarchar(10), @sirali bit, @cozum nvarchar(max) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @kendi bit = IIF(@@TRANCOUNT = 0, 1, 0), @sonuc nvarchar(max), @hata nvarchar(max), @komut nvarchar(max), @tuttu bit,
          @s_sutun nvarchar(max), @b_sutun nvarchar(max), @i int = 0;
  DECLARE @ekler TABLE (i int, komut nvarchar(max));
  INSERT INTO @ekler SELECT ROW_NUMBER() OVER (ORDER BY IIF(soru = N'*', 0, 1), sira), komut FROM kontrol_ek WHERE soru IN (N'*', @soru);
  IF @kendi = 1 BEGIN TRANSACTION ELSE SAVE TRANSACTION kontrol_ek;
  BEGIN TRY
    WHILE @i < (SELECT COUNT(*) FROM @ekler)
    BEGIN
      SET @i += 1;
      SET @komut = (SELECT komut FROM @ekler WHERE i = @i);
      EXEC (@komut);
    END;
    EXEC kontrol_motor.oku N'b', @cozum, @b_sutun OUTPUT;
    BEGIN TRY
      EXEC kontrol_motor.oku N's', N'EXEC cevap', @s_sutun OUTPUT;
    END TRY
    BEGIN CATCH
      SET @hata = ERROR_MESSAGE();
    END CATCH;
    IF @hata IS NULL
    BEGIN
      EXEC kontrol_motor.karsilastir N's', N'b', @sirali, @tuttu OUTPUT;
      IF @tuttu = 0 EXEC kontrol_motor.farki_anlat @soru, @sirali, 1, @s_sutun, @b_sutun;
    END;
    SET @sonuc = (SELECT durum, aciklama FROM #sonuc ORDER BY sira FOR JSON PATH);
  END TRY
  BEGIN CATCH
    SET @sonuc = NULL;                      -- tablolar değiştirilmiş olabilir: ikinci deneme yapılmaz
  END CATCH;
  IF @kendi = 1 OR XACT_STATE() = -1 ROLLBACK TRANSACTION ELSE ROLLBACK TRANSACTION kontrol_ek;
  IF @hata IS NOT NULL
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'BU VERİDE DOĞRU, AMA', N'Tablolardaki satırlarla sonuç tutuyor. Kontrol birkaç deneme satırı ekleyince sorgun hata verdi. Eklenen satırlar geri alındı.'),
           (N'SQL SERVER HATASI', @hata);
  ELSE IF @sonuc IS NOT NULL
    INSERT INTO #sonuc (durum, aciklama)
    SELECT JSON_VALUE(value, '$.durum'), JSON_VALUE(value, '$.aciklama') FROM OPENJSON(@sonuc) ORDER BY CONVERT(int, [key]);
END;
GO

CREATE OR ALTER PROCEDURE kontrol_motor.sorgu_denetle @soru nvarchar(10) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @sirali bit, @cozum nvarchar(max), @ek bit, @surum nvarchar(60), @onceki nvarchar(10), @tuttu bit, @gecti bit = 0, @mesaj nvarchar(max),
          @s_sutun nvarchar(max), @b_sutun nvarchar(max), @s_kac int, @b_kac int, @n int;
  SELECT @sirali = sirali, @cozum = cozum, @ek = ek FROM kontrol_soru WHERE soru = @soru;

  -- cevap prosedürü en son ne zaman kuruldu? Her CREATE OR ALTER bu değeri değiştirir.
  SELECT @surum = CONCAT(object_id, N':', CONVERT(nvarchar(30), modify_date, 126)) FROM sys.procedures WHERE object_id = OBJECT_ID(N'cevap');
  IF @surum IS NULL
  BEGIN
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'CEVAP YOK', N'Önce sorgunu CREATE OR ALTER PROCEDURE cevap AS satırının altına yazıp çalıştır, sonra kontrol et.');
    RETURN;
  END;
  SELECT TOP (1) @onceki = soru FROM kontrol_gunluk WHERE surum = @surum AND gecti = 1 AND soru <> @soru ORDER BY zaman DESC;

  BEGIN TRY
    EXEC kontrol_motor.oku N's', N'EXEC cevap', @s_sutun OUTPUT, @s_kac OUTPUT;
  END TRY
  BEGIN CATCH
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'SQL SERVER HATASI', ERROR_MESSAGE());
    RETURN;
  END CATCH;
  EXEC kontrol_motor.oku N'b', @cozum, @b_sutun OUTPUT, @b_kac OUTPUT;
  EXEC kontrol_motor.karsilastir N's', N'b', @sirali, @tuttu OUTPUT;

  IF @onceki IS NOT NULL AND (@s_kac <> @b_kac OR @tuttu = 0)
  BEGIN
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'ESKİ CEVAP', CONCAT(N'cevap prosedüründe hâlâ ', @onceki, N' sorusunun cevabı duruyor. ', @soru,
                                  N' için yazdığın CREATE OR ALTER PROCEDURE komutunu çalıştır. Çalıştırdıysan ve hata verdiyse önce onu düzelt.'));
    RETURN;
  END;

  IF @s_kac <> @b_kac
  BEGIN
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'HENÜZ DEĞİL', CONCAT(N'Sütun sayısı farklı: sende ', @s_kac, N', beklenen ', @b_kac, N'.'));
    EXEC kontrol_motor.neden @soru, 0, @mesaj OUTPUT;
    IF @mesaj IS NOT NULL INSERT INTO #sonuc (durum, aciklama) VALUES (N'NEDEN', @mesaj);
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'BEKLENEN SÜTUNLAR', @b_sutun);
  END
  ELSE IF @tuttu = 0
    EXEC kontrol_motor.farki_anlat @soru, @sirali, 0, @s_sutun, @b_sutun;
  ELSE
  BEGIN
    SELECT TOP (1) @mesaj = mesaj FROM kontrol_sart
    WHERE  soru = @soru AND gerekli <> CASE WHEN REGEXP_LIKE(kontrol_motor.cevap_metni(N'cevap'), desen, 'i') THEN 1 ELSE 0 END ORDER BY sira;
    SET @n = (SELECT COUNT(*) FROM #satir WHERE kim = N's');
    IF @mesaj IS NOT NULL
      INSERT INTO #sonuc (durum, aciklama) VALUES (N'SONUÇ DOĞRU, AMA', @mesaj);
    ELSE IF @ek = 1
      EXEC kontrol_motor.ek_satirlarda @soru, @sirali, @cozum;
    IF NOT EXISTS (SELECT 1 FROM #sonuc)
    BEGIN
      SET @gecti = 1;
      INSERT INTO #sonuc (durum, aciklama) VALUES (N'DOĞRU', IIF(@n = 1, N'Tek satırlık sonuç tutuyor.', CONCAT(@n, N' satırın hepsi tutuyor.')));
    END;
  END;
  INSERT INTO kontrol_gunluk (soru, gecti, surum) VALUES (@soru, @gecti, @surum);
END;
GO

------------------------------------------------------------ NESNE, VERI
CREATE OR ALTER PROCEDURE kontrol_motor.test_denetle @soru nvarchar(10) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @nesne nvarchar(128), @testler nvarchar(max), @ayrac nvarchar(5) = NCHAR(10) + N'---' + NCHAR(10), @blok nvarchar(max), @son int, @ad sysname,
          @kendi bit = IIF(@@TRANCOUNT = 0, 1, 0), @tamam int, @kalan int, @gecti bit = 0, @mesaj nvarchar(4000), @i int = 0, @anahtar nvarchar(128);
  SELECT @nesne = nesne, @testler = testler + @ayrac FROM kontrol_soru WHERE soru = @soru;

  IF @nesne IS NOT NULL AND OBJECT_ID(@nesne) IS NULL
  BEGIN
    SELECT TOP (1) @ad = name FROM sys.objects WHERE name COLLATE Latin1_General_CI_AI = @nesne COLLATE Latin1_General_CI_AI;
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'BULUNAMADI', IIF(@ad IS NULL, @nesne + N' adında bir nesne yok. Önce onu oluşturan komutu çalıştır, adını da kontrol et.',
                               CONCAT(N'Adını ', @ad, N' diye yazmışsın. Bu veritabanı Türkçe alfabeyle çalışıyor, I ile i ayrı harf. Adı küçük harfle yaz: ', @nesne)));
    RETURN;
  END;

  EXEC sp_set_session_context N'kontrol_tamam', 0;
  EXEC sp_set_session_context N'kontrol_kalan', 0;
  IF @kendi = 1 BEGIN TRANSACTION ELSE SAVE TRANSACTION kontrol_test;      -- testlerin değiştirdiği her şey geri alınır
  WHILE LEN(@testler) > 0
  BEGIN
    SET @son = CHARINDEX(@ayrac, @testler);
    SET @blok = N'DECLARE @a sql_variant, @b sql_variant, @d bit; ' + LEFT(@testler, @son - 1);
    SET @testler = SUBSTRING(@testler, @son + 5, 2147483647);
    SAVE TRANSACTION kontrol_blok;
    BEGIN TRY
      EXEC (@blok);
    END TRY
    BEGIN CATCH
      SET @mesaj = N'Test çalışırken hata çıktı: ' + ERROR_MESSAGE();
      EXEC kontrol_motor.isle 0, @mesaj;
      IF XACT_STATE() = -1
      BEGIN
        ROLLBACK TRANSACTION;
        BEGIN TRANSACTION;
        SAVE TRANSACTION kontrol_blok;
        SET @kendi = 1;
      END;
    END CATCH;
    ROLLBACK TRANSACTION kontrol_blok;       -- her test bloğu tabloyu baştaki haliyle görür
  END;
  IF @kendi = 1 ROLLBACK TRANSACTION ELSE ROLLBACK TRANSACTION kontrol_test;

  SELECT @tamam = CONVERT(int, SESSION_CONTEXT(N'kontrol_tamam')), @kalan = CONVERT(int, SESSION_CONTEXT(N'kontrol_kalan')), @mesaj = NULL;
  IF @kalan = 0 AND @tamam > 0
  BEGIN
    SELECT TOP (1) @mesaj = mesaj FROM kontrol_sart
    WHERE  soru = @soru AND gerekli <> CASE WHEN REGEXP_LIKE(kontrol_motor.cevap_metni(@nesne), desen, 'i') THEN 1 ELSE 0 END ORDER BY sira;
    SET @gecti = IIF(@mesaj IS NULL, 1, 0);
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (IIF(@gecti = 1, N'DOĞRU', N'SONUÇ DOĞRU, AMA'), IIF(@gecti = 1, CONCAT(@tamam, N' testin hepsi geçti.'), @mesaj));
  END
  ELSE
  BEGIN
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'HENÜZ DEĞİL', CONCAT(@kalan + @tamam, N' testten ', @tamam, N' tanesi geçti.'));
    WHILE @i < @kalan AND @i < 5
    BEGIN
      SET @i += 1;
      SET @anahtar = CONCAT(N'kontrol_kalan_', @i);
      INSERT INTO #sonuc (durum, aciklama) VALUES (N'TUTMAYAN TEST', CONVERT(nvarchar(4000), SESSION_CONTEXT(@anahtar)));
    END;
  END;
  INSERT INTO kontrol_gunluk (soru, gecti) VALUES (@soru, @gecti);
END;
GO

------------------------------------------------------------ giriş
CREATE OR ALTER PROCEDURE kontrol @soru nvarchar(20) AS
BEGIN
  SET NOCOUNT ON;
  SET XACT_ABORT OFF;
  DECLARE @acik int = @@TRANCOUNT, @tur nvarchar(10);
  SET IMPLICIT_TRANSACTIONS OFF;
  EXEC sp_set_session_context N'kontrol_acik', @acik;      -- sorulardan biri açık kalmış transaction arar
  CREATE TABLE #sonuc (sira int IDENTITY, durum nvarchar(60) COLLATE DATABASE_DEFAULT, aciklama nvarchar(max) COLLATE DATABASE_DEFAULT);
  CREATE TABLE #satir (kim nchar(1) COLLATE Latin1_General_100_BIN2, n int, satir nvarchar(1300) COLLATE Latin1_General_100_BIN2);
  SET @soru = TRIM(@soru);
  SET @tur = (SELECT tur FROM kontrol_soru WHERE soru = @soru);
  IF @tur IS NULL
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'SORU YOK', CONCAT(N'"', @soru, N'" numaralı soru bulunamadı. Numarayı tırnak içinde, bölüm.soru biçiminde yaz, örneğin ''11.2''.'));
  ELSE IF @tur = N'SORGU'
    EXEC kontrol_motor.sorgu_denetle @soru;
  ELSE
    EXEC kontrol_motor.test_denetle @soru;
  SELECT durum, CONVERT(nvarchar(4000), aciklama) AS aciklama FROM #sonuc ORDER BY sira;
END;
GO

CREATE OR ALTER VIEW ilerleme AS
SELECT q.bolum,
       COUNT(*)       AS soru_sayisi,
       SUM(IIF(g.soru IS NULL, 0, 1)) AS cozulen,
       STRING_AGG(IIF(g.soru IS NULL, q.soru, NULL), N', ') WITHIN GROUP (ORDER BY CONVERT(int, PARSENAME(q.soru, 1))) AS kalan
FROM   kontrol_soru q
LEFT   JOIN (SELECT DISTINCT soru FROM kontrol_gunluk WHERE gecti = 1) g ON g.soru = q.soru
GROUP  BY q.bolum;
GO
