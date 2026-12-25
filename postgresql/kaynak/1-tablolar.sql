-- Bu dosya baştan sona yeniden çalıştırılabilir: Leylek Kargo tablolarını
-- silip ilk hâline getirir. Çözdüğün soruların kaydı silinmez.
DROP TABLE IF EXISTS sikayet, odeme, hareket, gonderi, tarife, musteri, calisan, sube,
                     kontrol_yanlis, kontrol_sart, kontrol_ek, kontrol_soru, kontrol_metin CASCADE;

CREATE TABLE sube (
  sube_id      integer      CONSTRAINT sube_pk PRIMARY KEY,
  ad           varchar(40)  NOT NULL,
  sehir        varchar(30)  NOT NULL,
  bolge        varchar(20)  NOT NULL,
  acilis       date         NOT NULL,
  ust_sube_id  integer      CONSTRAINT sube_ust_fk REFERENCES sube
);

CREATE TABLE calisan (
  calisan_id   integer       CONSTRAINT calisan_pk PRIMARY KEY,
  ad           varchar(30)   NOT NULL,
  soyad        varchar(30)   NOT NULL,
  gorev        varchar(30)   NOT NULL,
  sube_id      integer       NOT NULL CONSTRAINT calisan_sube_fk REFERENCES sube,
  yonetici_id  integer       CONSTRAINT calisan_yonetici_fk REFERENCES calisan,
  maas         numeric(9,2)  NOT NULL,
  prim         numeric(9,2),
  ise_giris    date          NOT NULL,
  ayrilis      date
);

CREATE TABLE musteri (
  musteri_id    integer      CONSTRAINT musteri_pk PRIMARY KEY,
  ad            varchar(60)  NOT NULL,
  tip           varchar(10)  NOT NULL CONSTRAINT musteri_tip_ck CHECK (tip IN ('KURUMSAL', 'BIREYSEL')),
  sehir         varchar(30)  NOT NULL,
  telefon       varchar(20),
  eposta        varchar(80),
  kayit_tarihi  date         NOT NULL
);

CREATE TABLE tarife (
  hizmet    varchar(10)   NOT NULL,
  desi_alt  integer       NOT NULL,
  desi_ust  integer       NOT NULL,
  fiyat     numeric(8,2)  NOT NULL,
  CONSTRAINT tarife_pk PRIMARY KEY (hizmet, desi_alt)
);

CREATE TABLE gonderi (
  gonderi_id      integer       CONSTRAINT gonderi_pk PRIMARY KEY,
  takip_no        varchar(12)   NOT NULL CONSTRAINT gonderi_takip_uk UNIQUE,
  gonderen_id     integer       NOT NULL CONSTRAINT gonderi_musteri_fk REFERENCES musteri,
  alici_ad        varchar(60)   NOT NULL,
  cikis_sube_id   integer       NOT NULL CONSTRAINT gonderi_cikis_fk REFERENCES sube,
  varis_sube_id   integer       NOT NULL CONSTRAINT gonderi_varis_fk REFERENCES sube,
  kurye_id        integer       CONSTRAINT gonderi_kurye_fk REFERENCES calisan,
  hizmet          varchar(10)   NOT NULL,
  agirlik         numeric(6,1)  NOT NULL,
  desi            integer       NOT NULL,
  durum           varchar(10)   NOT NULL,
  kabul_tarihi    timestamp     NOT NULL,
  soz_tarihi      date          NOT NULL,
  teslim_tarihi   timestamp,
  ucret           numeric(8,2)  NOT NULL
);

CREATE TABLE hareket (
  hareket_id  integer      CONSTRAINT hareket_pk PRIMARY KEY,
  gonderi_id  integer      NOT NULL CONSTRAINT hareket_gonderi_fk REFERENCES gonderi,
  sube_id     integer      NOT NULL CONSTRAINT hareket_sube_fk REFERENCES sube,
  islem       varchar(10)  NOT NULL,
  zaman       timestamp    NOT NULL
);

CREATE TABLE odeme (
  odeme_id      integer       CONSTRAINT odeme_pk PRIMARY KEY,
  gonderi_id    integer       NOT NULL CONSTRAINT odeme_gonderi_fk REFERENCES gonderi,
  yontem        varchar(10)   NOT NULL,
  tutar         numeric(8,2)  NOT NULL,
  odeme_tarihi  timestamp     NOT NULL
);

CREATE TABLE sikayet (
  sikayet_id  integer      CONSTRAINT sikayet_pk PRIMARY KEY,
  gonderi_id  integer      NOT NULL CONSTRAINT sikayet_gonderi_fk REFERENCES gonderi,
  konu        varchar(30)  NOT NULL,
  acilis      date         NOT NULL,
  kapanis     date,
  puan        integer
);

COMMENT ON TABLE sube IS 'Şubeler ve aktarma merkezleri';
COMMENT ON TABLE calisan IS 'Çalışanlar. yonetici_id aynı tablodaki başka bir çalışanı gösterir';
COMMENT ON TABLE musteri IS 'Gönderi veren müşteriler';
COMMENT ON TABLE tarife IS 'Hizmet ve desi aralığına göre liste fiyatı';
COMMENT ON TABLE gonderi IS 'Kargolar';
COMMENT ON TABLE hareket IS 'Bir kargonun geçtiği adımlar';
COMMENT ON TABLE odeme IS 'Kargolar için alınan ödemeler. Bir kargoya birden çok ödeme olabilir';
COMMENT ON TABLE sikayet IS 'Kargolar için açılan şikâyetler';
