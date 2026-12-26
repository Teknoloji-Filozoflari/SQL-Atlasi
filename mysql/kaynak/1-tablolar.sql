-- Bu dosya baştan sona yeniden çalıştırılabilir: Leylek Kargo tablolarını
-- silip ilk hâline getirir. Çözdüğün soruların kaydı silinmez.
SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS sikayet, odeme, hareket, gonderi, tarife, musteri, calisan, sube,
                     kontrol_yanlis, kontrol_sart, kontrol_ek, kontrol_soru;
SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE sube (
  sube_id      int          PRIMARY KEY,
  ad           varchar(40)  NOT NULL,
  sehir        varchar(30)  NOT NULL,
  bolge        varchar(20)  NOT NULL,
  acilis       date         NOT NULL,
  ust_sube_id  int,
  CONSTRAINT sube_ust_fk FOREIGN KEY (ust_sube_id) REFERENCES sube (sube_id)
) COMMENT 'Şubeler ve aktarma merkezleri';

CREATE TABLE calisan (
  calisan_id   int           PRIMARY KEY,
  ad           varchar(30)   NOT NULL,
  soyad        varchar(30)   NOT NULL,
  gorev        varchar(30)   NOT NULL,
  sube_id      int           NOT NULL,
  yonetici_id  int,
  maas         decimal(9,2)  NOT NULL,
  prim         decimal(9,2),
  ise_giris    date          NOT NULL,
  ayrilis      date,
  CONSTRAINT calisan_sube_fk FOREIGN KEY (sube_id) REFERENCES sube (sube_id),
  CONSTRAINT calisan_yonetici_fk FOREIGN KEY (yonetici_id) REFERENCES calisan (calisan_id)
) COMMENT 'Çalışanlar. yonetici_id aynı tablodaki başka bir çalışanı gösterir';

CREATE TABLE musteri (
  musteri_id    int          PRIMARY KEY,
  ad            varchar(60)  NOT NULL,
  tip           varchar(10)  NOT NULL,
  sehir         varchar(30)  NOT NULL,
  telefon       varchar(20),
  eposta        varchar(80),
  kayit_tarihi  date         NOT NULL,
  CONSTRAINT musteri_tip_ck CHECK (tip IN ('KURUMSAL', 'BIREYSEL'))
) COMMENT 'Gönderi veren müşteriler';

CREATE TABLE tarife (
  hizmet    varchar(10)   NOT NULL,
  desi_alt  int           NOT NULL,
  desi_ust  int           NOT NULL,
  fiyat     decimal(8,2)  NOT NULL,
  CONSTRAINT tarife_pk PRIMARY KEY (hizmet, desi_alt)
) COMMENT 'Hizmet ve desi aralığına göre liste fiyatı';

CREATE TABLE gonderi (
  gonderi_id     int           PRIMARY KEY,
  takip_no       varchar(12)   NOT NULL,
  gonderen_id    int           NOT NULL,
  alici_ad       varchar(60)   NOT NULL,
  cikis_sube_id  int           NOT NULL,
  varis_sube_id  int           NOT NULL,
  kurye_id       int,
  hizmet         varchar(10)   NOT NULL,
  agirlik        decimal(6,1)  NOT NULL,
  desi           int           NOT NULL,
  durum          varchar(10)   NOT NULL,
  kabul_tarihi   datetime      NOT NULL,
  soz_tarihi     date          NOT NULL,
  teslim_tarihi  datetime,
  ucret          decimal(8,2)  NOT NULL,
  CONSTRAINT gonderi_takip_uk UNIQUE (takip_no),
  CONSTRAINT gonderi_musteri_fk FOREIGN KEY (gonderen_id) REFERENCES musteri (musteri_id),
  CONSTRAINT gonderi_cikis_fk FOREIGN KEY (cikis_sube_id) REFERENCES sube (sube_id),
  CONSTRAINT gonderi_varis_fk FOREIGN KEY (varis_sube_id) REFERENCES sube (sube_id),
  CONSTRAINT gonderi_kurye_fk FOREIGN KEY (kurye_id) REFERENCES calisan (calisan_id)
) COMMENT 'Kargolar';

CREATE TABLE hareket (
  hareket_id  int          PRIMARY KEY,
  gonderi_id  int          NOT NULL,
  sube_id     int          NOT NULL,
  islem       varchar(10)  NOT NULL,
  zaman       datetime     NOT NULL,
  CONSTRAINT hareket_gonderi_fk FOREIGN KEY (gonderi_id) REFERENCES gonderi (gonderi_id),
  CONSTRAINT hareket_sube_fk FOREIGN KEY (sube_id) REFERENCES sube (sube_id)
) COMMENT 'Bir kargonun geçtiği adımlar';

CREATE TABLE odeme (
  odeme_id      int           PRIMARY KEY,
  gonderi_id    int           NOT NULL,
  yontem        varchar(10)   NOT NULL,
  tutar         decimal(8,2)  NOT NULL,
  odeme_tarihi  datetime      NOT NULL,
  CONSTRAINT odeme_gonderi_fk FOREIGN KEY (gonderi_id) REFERENCES gonderi (gonderi_id)
) COMMENT 'Kargolar için alınan ödemeler. Bir kargoya birden çok ödeme olabilir';

CREATE TABLE sikayet (
  sikayet_id  int          PRIMARY KEY,
  gonderi_id  int          NOT NULL,
  konu        varchar(30)  NOT NULL,
  acilis      date         NOT NULL,
  kapanis     date,
  puan        int,
  CONSTRAINT sikayet_gonderi_fk FOREIGN KEY (gonderi_id) REFERENCES gonderi (gonderi_id)
) COMMENT 'Kargolar için açılan şikâyetler';
