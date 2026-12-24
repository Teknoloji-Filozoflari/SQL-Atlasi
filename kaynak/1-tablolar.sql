-- Bu dosya baştan sona yeniden çalıştırılabilir: Leylek Kargo tablolarını
-- silip ilk hâline getirir. Çözdüğün soruların kaydı silinmez.
BEGIN
  FOR n IN (
    SELECT object_type AS tur, object_name AS ad
    FROM   user_objects
    WHERE  object_name IN ('SIKAYET', 'ODEME', 'HAREKET', 'GONDERI', 'TARIFE',
                           'MUSTERI', 'CALISAN', 'SUBE',
                           'KONTROL_YANLIS', 'KONTROL_SART', 'KONTROL_EK', 'KONTROL_SORU')
    AND    object_type = 'TABLE'
  ) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || n.ad || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

CREATE TABLE sube (
  sube_id      NUMBER(4)          CONSTRAINT sube_pk PRIMARY KEY,
  ad           VARCHAR2(40 CHAR)  NOT NULL,
  sehir        VARCHAR2(30 CHAR)  NOT NULL,
  bolge        VARCHAR2(20 CHAR)  NOT NULL,
  acilis       DATE               NOT NULL,
  ust_sube_id  NUMBER(4)          CONSTRAINT sube_ust_fk REFERENCES sube
);

CREATE TABLE calisan (
  calisan_id   NUMBER(6)          CONSTRAINT calisan_pk PRIMARY KEY,
  ad           VARCHAR2(30 CHAR)  NOT NULL,
  soyad        VARCHAR2(30 CHAR)  NOT NULL,
  gorev        VARCHAR2(30 CHAR)  NOT NULL,
  sube_id      NUMBER(4)          NOT NULL CONSTRAINT calisan_sube_fk REFERENCES sube,
  yonetici_id  NUMBER(6)          CONSTRAINT calisan_yonetici_fk REFERENCES calisan,
  maas         NUMBER(9,2)        NOT NULL,
  prim         NUMBER(9,2),
  ise_giris    DATE               NOT NULL,
  ayrilis      DATE
);

CREATE TABLE musteri (
  musteri_id    NUMBER(6)          CONSTRAINT musteri_pk PRIMARY KEY,
  ad            VARCHAR2(60 CHAR)  NOT NULL,
  tip           VARCHAR2(10)       NOT NULL CONSTRAINT musteri_tip_ck CHECK (tip IN ('KURUMSAL', 'BIREYSEL')),
  sehir         VARCHAR2(30 CHAR)  NOT NULL,
  telefon       VARCHAR2(20),
  eposta        VARCHAR2(80),
  kayit_tarihi  DATE               NOT NULL
);

CREATE TABLE tarife (
  hizmet    VARCHAR2(10)  NOT NULL,
  desi_alt  NUMBER(3)     NOT NULL,
  desi_ust  NUMBER(3)     NOT NULL,
  fiyat     NUMBER(8,2)   NOT NULL,
  CONSTRAINT tarife_pk PRIMARY KEY (hizmet, desi_alt)
);

CREATE TABLE gonderi (
  gonderi_id      NUMBER(8)          CONSTRAINT gonderi_pk PRIMARY KEY,
  takip_no        VARCHAR2(12)       NOT NULL CONSTRAINT gonderi_takip_uk UNIQUE,
  gonderen_id     NUMBER(6)          NOT NULL CONSTRAINT gonderi_musteri_fk REFERENCES musteri,
  alici_ad        VARCHAR2(60 CHAR)  NOT NULL,
  cikis_sube_id   NUMBER(4)          NOT NULL CONSTRAINT gonderi_cikis_fk REFERENCES sube,
  varis_sube_id   NUMBER(4)          NOT NULL CONSTRAINT gonderi_varis_fk REFERENCES sube,
  kurye_id        NUMBER(6)          CONSTRAINT gonderi_kurye_fk REFERENCES calisan,
  hizmet          VARCHAR2(10)       NOT NULL,
  agirlik         NUMBER(6,1)        NOT NULL,
  desi            NUMBER(3)          NOT NULL,
  durum           VARCHAR2(10)       NOT NULL,
  kabul_tarihi    DATE               NOT NULL,
  soz_tarihi      DATE               NOT NULL,
  teslim_tarihi   DATE,
  ucret           NUMBER(8,2)        NOT NULL
);

CREATE TABLE hareket (
  hareket_id  NUMBER(10)    CONSTRAINT hareket_pk PRIMARY KEY,
  gonderi_id  NUMBER(8)     NOT NULL CONSTRAINT hareket_gonderi_fk REFERENCES gonderi,
  sube_id     NUMBER(4)     NOT NULL CONSTRAINT hareket_sube_fk REFERENCES sube,
  islem       VARCHAR2(10)  NOT NULL,
  zaman       DATE          NOT NULL
);

CREATE TABLE odeme (
  odeme_id      NUMBER(8)     CONSTRAINT odeme_pk PRIMARY KEY,
  gonderi_id    NUMBER(8)     NOT NULL CONSTRAINT odeme_gonderi_fk REFERENCES gonderi,
  yontem        VARCHAR2(10)  NOT NULL,
  tutar         NUMBER(8,2)   NOT NULL,
  odeme_tarihi  DATE          NOT NULL
);

CREATE TABLE sikayet (
  sikayet_id  NUMBER(6)          CONSTRAINT sikayet_pk PRIMARY KEY,
  gonderi_id  NUMBER(8)          NOT NULL CONSTRAINT sikayet_gonderi_fk REFERENCES gonderi,
  konu        VARCHAR2(30 CHAR)  NOT NULL,
  acilis      DATE               NOT NULL,
  kapanis     DATE,
  puan        NUMBER(1)
);

COMMENT ON TABLE sube IS 'Şubeler ve aktarma merkezleri';
COMMENT ON TABLE calisan IS 'Çalışanlar. yonetici_id aynı tablodaki başka bir çalışanı gösterir';
COMMENT ON TABLE musteri IS 'Gönderi veren müşteriler';
COMMENT ON TABLE tarife IS 'Hizmet ve desi aralığına göre liste fiyatı';
COMMENT ON TABLE gonderi IS 'Kargolar';
COMMENT ON TABLE hareket IS 'Bir kargonun geçtiği adımlar';
COMMENT ON TABLE odeme IS 'Kargolar için alınan ödemeler. Bir kargoya birden çok ödeme olabilir';
COMMENT ON TABLE sikayet IS 'Kargolar için açılan şikâyetler';
