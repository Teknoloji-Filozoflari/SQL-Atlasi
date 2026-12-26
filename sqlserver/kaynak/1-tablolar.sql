-- Bu dosya baştan sona yeniden çalıştırılabilir: Leylek Kargo tablolarını
-- silip ilk hâline getirir. Çözdüğün soruların kaydı silinmez.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

-- SQL Server, başka bir nesnenin sıkıca bağlandığı tabloyu silmez. Alıştırma yaparken kurduğun böyle görünümleri
-- (SCHEMABINDING) ve yabancı anahtarları önce kaldırır.
DECLARE @sil nvarchar(max) = N'';
SELECT @sil += CONCAT(N'DROP VIEW ', QUOTENAME(SCHEMA_NAME(v.schema_id)), N'.', QUOTENAME(v.name), N'; ')
FROM   sys.views v
WHERE  OBJECTPROPERTY(v.object_id, 'IsSchemaBound') = 1;
SELECT @sil += CONCAT(N'ALTER TABLE ', QUOTENAME(OBJECT_SCHEMA_NAME(f.parent_object_id)), N'.', QUOTENAME(OBJECT_NAME(f.parent_object_id)),
                      N' DROP CONSTRAINT ', QUOTENAME(f.name), N'; ')
FROM   sys.foreign_keys f
WHERE  OBJECT_NAME(f.referenced_object_id) IN (N'sube', N'calisan', N'musteri', N'gonderi');
EXEC (@sil);
GO

DROP TABLE IF EXISTS sikayet, odeme, hareket, gonderi, tarife, musteri, calisan, sube,
                     kontrol_yanlis, kontrol_sart, kontrol_ek, kontrol_soru;
GO

CREATE TABLE sube (
  sube_id      int           CONSTRAINT sube_pk PRIMARY KEY,
  ad           nvarchar(40)  NOT NULL,
  sehir        nvarchar(30)  NOT NULL,
  bolge        nvarchar(20)  NOT NULL,
  acilis       date          NOT NULL,
  ust_sube_id  int           CONSTRAINT sube_ust_fk REFERENCES sube
);

CREATE TABLE calisan (
  calisan_id   int           CONSTRAINT calisan_pk PRIMARY KEY,
  ad           nvarchar(30)  NOT NULL,
  soyad        nvarchar(30)  NOT NULL,
  gorev        nvarchar(30)  NOT NULL,
  sube_id      int           NOT NULL CONSTRAINT calisan_sube_fk REFERENCES sube,
  yonetici_id  int           CONSTRAINT calisan_yonetici_fk REFERENCES calisan,
  maas         decimal(9,2)  NOT NULL,
  prim         decimal(9,2),
  ise_giris    date          NOT NULL,
  ayrilis      date
);

CREATE TABLE musteri (
  musteri_id    int           CONSTRAINT musteri_pk PRIMARY KEY,
  ad            nvarchar(60)  NOT NULL,
  tip           nvarchar(10)  NOT NULL CONSTRAINT musteri_tip_ck CHECK (tip IN ('KURUMSAL', 'BIREYSEL')),
  sehir         nvarchar(30)  NOT NULL,
  telefon       nvarchar(20),
  eposta        nvarchar(80),
  kayit_tarihi  date          NOT NULL
);

CREATE TABLE tarife (
  hizmet    nvarchar(10)  NOT NULL,
  desi_alt  int           NOT NULL,
  desi_ust  int           NOT NULL,
  fiyat     decimal(8,2)  NOT NULL,
  CONSTRAINT tarife_pk PRIMARY KEY (hizmet, desi_alt)
);

CREATE TABLE gonderi (
  gonderi_id     int           CONSTRAINT gonderi_pk PRIMARY KEY,
  takip_no       nvarchar(12)  NOT NULL CONSTRAINT gonderi_takip_uk UNIQUE,
  gonderen_id    int           NOT NULL CONSTRAINT gonderi_musteri_fk REFERENCES musteri,
  alici_ad       nvarchar(60)  NOT NULL,
  cikis_sube_id  int           NOT NULL CONSTRAINT gonderi_cikis_fk REFERENCES sube,
  varis_sube_id  int           NOT NULL CONSTRAINT gonderi_varis_fk REFERENCES sube,
  kurye_id       int           CONSTRAINT gonderi_kurye_fk REFERENCES calisan,
  hizmet         nvarchar(10)  NOT NULL,
  agirlik        decimal(6,1)  NOT NULL,
  desi           int           NOT NULL,
  durum          nvarchar(10)  NOT NULL,
  kabul_tarihi   datetime2(0)  NOT NULL,
  soz_tarihi     date          NOT NULL,
  teslim_tarihi  datetime2(0),
  ucret          decimal(8,2)  NOT NULL
);

CREATE TABLE hareket (
  hareket_id  int           CONSTRAINT hareket_pk PRIMARY KEY,
  gonderi_id  int           NOT NULL CONSTRAINT hareket_gonderi_fk REFERENCES gonderi,
  sube_id     int           NOT NULL CONSTRAINT hareket_sube_fk REFERENCES sube,
  islem       nvarchar(10)  NOT NULL,
  zaman       datetime2(0)  NOT NULL
);

CREATE TABLE odeme (
  odeme_id      int           CONSTRAINT odeme_pk PRIMARY KEY,
  gonderi_id    int           NOT NULL CONSTRAINT odeme_gonderi_fk REFERENCES gonderi,
  yontem        nvarchar(10)  NOT NULL,
  tutar         decimal(8,2)  NOT NULL,
  odeme_tarihi  datetime2(0)  NOT NULL
);

CREATE TABLE sikayet (
  sikayet_id  int           CONSTRAINT sikayet_pk PRIMARY KEY,
  gonderi_id  int           NOT NULL CONSTRAINT sikayet_gonderi_fk REFERENCES gonderi,
  konu        nvarchar(30)  NOT NULL,
  acilis      date          NOT NULL,
  kapanis     date,
  puan        int
);

EXEC sp_addextendedproperty N'MS_Description', N'Şubeler ve aktarma merkezleri', N'SCHEMA', N'dbo', N'TABLE', N'sube';
EXEC sp_addextendedproperty N'MS_Description', N'Çalışanlar. yonetici_id aynı tablodaki başka bir çalışanı gösterir', N'SCHEMA', N'dbo', N'TABLE', N'calisan';
EXEC sp_addextendedproperty N'MS_Description', N'Gönderi veren müşteriler', N'SCHEMA', N'dbo', N'TABLE', N'musteri';
EXEC sp_addextendedproperty N'MS_Description', N'Hizmet ve desi aralığına göre liste fiyatı', N'SCHEMA', N'dbo', N'TABLE', N'tarife';
EXEC sp_addextendedproperty N'MS_Description', N'Kargolar', N'SCHEMA', N'dbo', N'TABLE', N'gonderi';
EXEC sp_addextendedproperty N'MS_Description', N'Bir kargonun geçtiği adımlar', N'SCHEMA', N'dbo', N'TABLE', N'hareket';
EXEC sp_addextendedproperty N'MS_Description', N'Kargolar için alınan ödemeler. Bir kargoya birden çok ödeme olabilir', N'SCHEMA', N'dbo', N'TABLE', N'odeme';
EXEC sp_addextendedproperty N'MS_Description', N'Kargolar için açılan şikâyetler', N'SCHEMA', N'dbo', N'TABLE', N'sikayet';
