-- İkinci örnek veri: Martı Belediyesi'nin personel kayıtları (hayali). 71. ve 72. bölümler kullanır.
-- Bütün tablo adları ik_ ile başlar. Leylek Kargo tablolarına dokunmaz.
BEGIN
  FOR n IN (
    SELECT object_name AS ad
    FROM   user_objects
    WHERE  object_name IN ('IK_DEGERLENDIRME', 'IK_CEZA', 'IK_ODUL', 'IK_EGITIM_KAYDI', 'IK_IZIN', 'IK_OGRENIM',
                           'IK_TERFI', 'IK_GOREVLENDIRME', 'IK_ATAMA', 'IK_PERSONEL', 'IK_BIRIM_AD', 'IK_BIRIM',
                           'IK_EGITIM', 'IK_OKUL', 'IK_CEZA_TUR', 'IK_ODUL_TUR', 'IK_DUZEY', 'IK_IZIN_TUR',
                           'IK_ATAMA_TUR', 'IK_KATSAYI', 'IK_DERECE', 'IK_UNVAN', 'IK_IL')
    AND    object_type = 'TABLE'
  ) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || n.ad || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
END;
/

-- Kod tabloları: numaranın ne demek olduğunu söylerler.
CREATE TABLE ik_il (
  il_id  NUMBER(2)          CONSTRAINT ik_il_pk PRIMARY KEY,
  ad     VARCHAR2(30 CHAR)  NOT NULL
);

CREATE TABLE ik_unvan (
  unvan_id  NUMBER(3)          CONSTRAINT ik_unvan_pk PRIMARY KEY,
  ad        VARCHAR2(40 CHAR)  NOT NULL,
  yonetici  VARCHAR2(1)        NOT NULL CONSTRAINT ik_unvan_yonetici_ck CHECK (yonetici IN ('E', 'H')),
  ek_puan   NUMBER(4)          NOT NULL
);

CREATE TABLE ik_derece (
  derece       NUMBER(1)  CONSTRAINT ik_derece_pk PRIMARY KEY,
  puan         NUMBER(4)  NOT NULL,
  bekleme_yil  NUMBER(1)
);

CREATE TABLE ik_katsayi (
  baslama  DATE         CONSTRAINT ik_katsayi_pk PRIMARY KEY,
  katsayi  NUMBER(6,2)  NOT NULL
);

CREATE TABLE ik_atama_tur (
  atama_tur_id  NUMBER(2)          CONSTRAINT ik_atama_tur_pk PRIMARY KEY,
  ad            VARCHAR2(30 CHAR)  NOT NULL
);

CREATE TABLE ik_izin_tur (
  izin_tur_id  NUMBER(2)          CONSTRAINT ik_izin_tur_pk PRIMARY KEY,
  ad           VARCHAR2(30 CHAR)  NOT NULL,
  ucretli      VARCHAR2(1)        NOT NULL CONSTRAINT ik_izin_tur_ucretli_ck CHECK (ucretli IN ('E', 'H'))
);

CREATE TABLE ik_duzey (
  duzey_id  NUMBER(1)          CONSTRAINT ik_duzey_pk PRIMARY KEY,
  ad        VARCHAR2(20 CHAR)  NOT NULL
);

CREATE TABLE ik_odul_tur (
  odul_tur_id  NUMBER(2)          CONSTRAINT ik_odul_tur_pk PRIMARY KEY,
  ad           VARCHAR2(30 CHAR)  NOT NULL
);

CREATE TABLE ik_ceza_tur (
  ceza_tur_id  NUMBER(2)          CONSTRAINT ik_ceza_tur_pk PRIMARY KEY,
  ad           VARCHAR2(30 CHAR)  NOT NULL,
  silinme_yil  NUMBER(1)          NOT NULL
);

CREATE TABLE ik_okul (
  okul_id  NUMBER(4)          CONSTRAINT ik_okul_pk PRIMARY KEY,
  ad       VARCHAR2(60 CHAR)  NOT NULL,
  il_id    NUMBER(2)          CONSTRAINT ik_okul_il_fk REFERENCES ik_il
);

CREATE TABLE ik_egitim (
  egitim_id       NUMBER(3)          CONSTRAINT ik_egitim_pk PRIMARY KEY,
  ad              VARCHAR2(60 CHAR)  NOT NULL,
  saat            NUMBER(3)          NOT NULL,
  zorunlu         VARCHAR2(1)        NOT NULL CONSTRAINT ik_egitim_zorunlu_ck CHECK (zorunlu IN ('E', 'H')),
  gecerlilik_yil  NUMBER(2)
);

-- Teşkilat
CREATE TABLE ik_birim (
  birim_id      NUMBER(4)          CONSTRAINT ik_birim_pk PRIMARY KEY,
  ad            VARCHAR2(60 CHAR)  NOT NULL,
  ust_birim_id  NUMBER(4)          CONSTRAINT ik_birim_ust_fk REFERENCES ik_birim,
  acilis        DATE               NOT NULL,
  kapanis       DATE
);

CREATE TABLE ik_birim_ad (
  birim_id  NUMBER(4)          NOT NULL CONSTRAINT ik_birim_ad_birim_fk REFERENCES ik_birim,
  ad        VARCHAR2(60 CHAR)  NOT NULL,
  baslama   DATE               NOT NULL,
  bitis     DATE,
  CONSTRAINT ik_birim_ad_pk PRIMARY KEY (birim_id, baslama)
);

-- Kişi ve zamana bağlı kayıtları
CREATE TABLE ik_personel (
  personel_id     NUMBER(6)          CONSTRAINT ik_personel_pk PRIMARY KEY,
  sicil_no        VARCHAR2(10)       NOT NULL CONSTRAINT ik_personel_sicil_uk UNIQUE,
  ad              VARCHAR2(30 CHAR)  NOT NULL,
  soyad           VARCHAR2(30 CHAR)  NOT NULL,
  dogum_tarihi    DATE               NOT NULL,
  dogum_il_id     NUMBER(2)          CONSTRAINT ik_personel_il_fk REFERENCES ik_il,
  giris           DATE               NOT NULL,
  ayrilis         DATE,
  ayrilis_nedeni  VARCHAR2(20 CHAR)
);

CREATE TABLE ik_atama (
  atama_id      NUMBER(6)  CONSTRAINT ik_atama_pk PRIMARY KEY,
  personel_id   NUMBER(6)  NOT NULL CONSTRAINT ik_atama_personel_fk REFERENCES ik_personel,
  birim_id      NUMBER(4)  NOT NULL CONSTRAINT ik_atama_birim_fk REFERENCES ik_birim,
  unvan_id      NUMBER(3)  NOT NULL CONSTRAINT ik_atama_unvan_fk REFERENCES ik_unvan,
  atama_tur_id  NUMBER(2)  NOT NULL CONSTRAINT ik_atama_tur_fk REFERENCES ik_atama_tur,
  baslama       DATE       NOT NULL,
  bitis         DATE
);

CREATE TABLE ik_gorevlendirme (
  gorevlendirme_id  NUMBER(6)    CONSTRAINT ik_gorevlendirme_pk PRIMARY KEY,
  personel_id       NUMBER(6)    NOT NULL CONSTRAINT ik_gorevlendirme_personel_fk REFERENCES ik_personel,
  birim_id          NUMBER(4)    NOT NULL CONSTRAINT ik_gorevlendirme_birim_fk REFERENCES ik_birim,
  unvan_id          NUMBER(3)    NOT NULL CONSTRAINT ik_gorevlendirme_unvan_fk REFERENCES ik_unvan,
  vekalet           VARCHAR2(1)  NOT NULL CONSTRAINT ik_gorevlendirme_vekalet_ck CHECK (vekalet IN ('E', 'H')),
  baslama           DATE         NOT NULL,
  bitis             DATE
);

CREATE TABLE ik_terfi (
  personel_id  NUMBER(6)  NOT NULL CONSTRAINT ik_terfi_personel_fk REFERENCES ik_personel,
  tarih        DATE       NOT NULL,
  derece       NUMBER(1)  NOT NULL CONSTRAINT ik_terfi_derece_fk REFERENCES ik_derece,
  CONSTRAINT ik_terfi_pk PRIMARY KEY (personel_id, tarih)
);

CREATE TABLE ik_ogrenim (
  ogrenim_id      NUMBER(6)          CONSTRAINT ik_ogrenim_pk PRIMARY KEY,
  personel_id     NUMBER(6)          NOT NULL CONSTRAINT ik_ogrenim_personel_fk REFERENCES ik_personel,
  okul_id         NUMBER(4)          NOT NULL CONSTRAINT ik_ogrenim_okul_fk REFERENCES ik_okul,
  duzey_id        NUMBER(1)          NOT NULL CONSTRAINT ik_ogrenim_duzey_fk REFERENCES ik_duzey,
  bolum           VARCHAR2(60 CHAR),
  mezuniyet_yili  NUMBER(4)          NOT NULL
);

CREATE TABLE ik_izin (
  izin_id       NUMBER(6)  CONSTRAINT ik_izin_pk PRIMARY KEY,
  personel_id   NUMBER(6)  NOT NULL CONSTRAINT ik_izin_personel_fk REFERENCES ik_personel,
  izin_tur_id   NUMBER(2)  NOT NULL CONSTRAINT ik_izin_tur_fk REFERENCES ik_izin_tur,
  baslama       DATE       NOT NULL,
  bitis         DATE       NOT NULL,
  onaylayan_id  NUMBER(6)  CONSTRAINT ik_izin_onaylayan_fk REFERENCES ik_personel
);

CREATE TABLE ik_egitim_kaydi (
  kayit_id     NUMBER(6)  CONSTRAINT ik_egitim_kaydi_pk PRIMARY KEY,
  personel_id  NUMBER(6)  NOT NULL CONSTRAINT ik_egitim_kaydi_personel_fk REFERENCES ik_personel,
  egitim_id    NUMBER(3)  NOT NULL CONSTRAINT ik_egitim_kaydi_egitim_fk REFERENCES ik_egitim,
  tarih        DATE       NOT NULL,
  puan         NUMBER(3)
);

CREATE TABLE ik_odul (
  odul_id      NUMBER(6)  CONSTRAINT ik_odul_pk PRIMARY KEY,
  personel_id  NUMBER(6)  NOT NULL CONSTRAINT ik_odul_personel_fk REFERENCES ik_personel,
  odul_tur_id  NUMBER(2)  NOT NULL CONSTRAINT ik_odul_tur_fk REFERENCES ik_odul_tur,
  tarih        DATE       NOT NULL
);

CREATE TABLE ik_ceza (
  ceza_id      NUMBER(6)  CONSTRAINT ik_ceza_pk PRIMARY KEY,
  personel_id  NUMBER(6)  NOT NULL CONSTRAINT ik_ceza_personel_fk REFERENCES ik_personel,
  ceza_tur_id  NUMBER(2)  NOT NULL CONSTRAINT ik_ceza_tur_fk REFERENCES ik_ceza_tur,
  tarih        DATE       NOT NULL,
  silinme      DATE
);

CREATE TABLE ik_degerlendirme (
  personel_id       NUMBER(6)  NOT NULL CONSTRAINT ik_degerlendirme_personel_fk REFERENCES ik_personel,
  yil               NUMBER(4)  NOT NULL,
  puan              NUMBER(3)  NOT NULL,
  degerlendiren_id  NUMBER(6)  CONSTRAINT ik_degerlendirme_amir_fk REFERENCES ik_personel,
  CONSTRAINT ik_degerlendirme_pk PRIMARY KEY (personel_id, yil)
);

COMMENT ON TABLE ik_il IS 'Kod: iller (yalnızca kullanılanlar)';
COMMENT ON TABLE ik_unvan IS 'Kod: unvanlar. Ek puan maaşa eklenir';
COMMENT ON TABLE ik_derece IS 'Kod: dereceler. 9 giriş, 1 en yüksek. Bekleme yılı: sonraki dereceye kadar geçmesi gereken süre';
COMMENT ON TABLE ik_katsayi IS 'Maaş katsayısının geçmişi. Her satır, sonraki satıra kadar geçerlidir';
COMMENT ON TABLE ik_atama_tur IS 'Kod: atamanın türü';
COMMENT ON TABLE ik_izin_tur IS 'Kod: izin türleri';
COMMENT ON TABLE ik_duzey IS 'Kod: öğrenim düzeyleri. Büyük numara daha yüksek düzeydir';
COMMENT ON TABLE ik_odul_tur IS 'Kod: ödül türleri';
COMMENT ON TABLE ik_ceza_tur IS 'Kod: ceza türleri. Silinme yılı: ceza kaç yıl sonra dosyadan silinir';
COMMENT ON TABLE ik_okul IS 'Kod: okullar. Yurt dışındaki ve uzaktan okulların ili boştur';
COMMENT ON TABLE ik_egitim IS 'Kod: hizmet içi eğitimler. Geçerlilik yılı boşsa süresizdir';
COMMENT ON TABLE ik_birim IS 'Teşkilat ağacı, bugünkü adlarla';
COMMENT ON TABLE ik_birim_ad IS 'Birimlerin ad geçmişi. Bitiş son gündür, boşsa ad hâlâ geçerlidir';
COMMENT ON TABLE ik_personel IS 'Kişiler. Ayrılış son iş günüdür, boşsa kişi çalışıyordur';
COMMENT ON TABLE ik_atama IS 'Kişinin kadrosu: hangi birimde, hangi unvanla. Bitiş son gündür, boşsa sürüyor';
COMMENT ON TABLE ik_gorevlendirme IS 'Kadrosu değişmeden geçici olarak yaptığı iş. Vekalet E ise yönetici yerine bakıyor';
COMMENT ON TABLE ik_terfi IS 'Derece geçmişi. Her satır, kişinin sonraki satırına kadar geçerlidir';
COMMENT ON TABLE ik_ogrenim IS 'Kişinin bitirdiği okullar';
COMMENT ON TABLE ik_izin IS 'İzinler. İki uç da izne dahildir';
COMMENT ON TABLE ik_egitim_kaydi IS 'Kim hangi eğitimi ne zaman aldı';
COMMENT ON TABLE ik_odul IS 'Verilen ödüller';
COMMENT ON TABLE ik_ceza IS 'Verilen cezalar. Silinme doluysa ceza dosyadan silinmiştir';
COMMENT ON TABLE ik_degerlendirme IS 'Yıllık değerlendirme puanı';
