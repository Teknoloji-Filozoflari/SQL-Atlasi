-- Kontrol sistemi: cevabını gerçek veriyle sınar ve sonucu Türkçe anlatır.
CREATE TABLE IF NOT EXISTS kontrol_gunluk (
  soru          VARCHAR2(10)  NOT NULL,
  gecti         VARCHAR2(1)   NOT NULL,
  zaman         DATE          DEFAULT SYSDATE NOT NULL,
  gorunum_ani   DATE
);

CREATE TABLE kontrol_soru (
  soru      VARCHAR2(10)         CONSTRAINT kontrol_soru_pk PRIMARY KEY,
  bolum     NUMBER(3)            NOT NULL,
  baslik    VARCHAR2(200 CHAR)   NOT NULL,
  tur       VARCHAR2(10)         NOT NULL,
  sirali    VARCHAR2(1)          DEFAULT 'H' NOT NULL,
  cozum     CLOB,
  nesne     VARCHAR2(128),
  testler   CLOB,
  sart      VARCHAR2(400 CHAR),
  sart_msj  VARCHAR2(400 CHAR)
);

CREATE TABLE kontrol_yanlis (
  soru      VARCHAR2(10)          NOT NULL,
  sira      NUMBER(2)             NOT NULL,
  sorgu     CLOB                  NOT NULL,
  aciklama  VARCHAR2(1000 CHAR)   NOT NULL,
  CONSTRAINT kontrol_yanlis_pk PRIMARY KEY (soru, sira)
);

CREATE OR REPLACE TYPE kontrol_satir FORCE AS OBJECT (
  durum     VARCHAR2(40 CHAR),
  aciklama  VARCHAR2(4000)
);
/

CREATE OR REPLACE TYPE kontrol_sonuc AS TABLE OF kontrol_satir;
/

CREATE OR REPLACE PACKAGE kontrol_motor AS
  FUNCTION denetle(p_soru VARCHAR2) RETURN kontrol_sonuc;

  -- Testlerin içinde kullanılan yardımcılar
  PROCEDURE esit(p_ad VARCHAR2, p_gelen NUMBER,   p_beklenen NUMBER);
  PROCEDURE esit(p_ad VARCHAR2, p_gelen VARCHAR2, p_beklenen VARCHAR2);
  PROCEDURE esit(p_ad VARCHAR2, p_gelen DATE,     p_beklenen DATE);
  PROCEDURE dogru(p_ad VARCHAR2, p_kosul BOOLEAN);
  PROCEDURE hata_bekle(p_ad VARCHAR2, p_blok VARCHAR2, p_kod NUMBER);
  FUNCTION  say(p_sorgu VARCHAR2) RETURN NUMBER;
  FUNCTION  plan_metni(p_sorgu VARCHAR2) RETURN VARCHAR2;
END kontrol_motor;
/

CREATE OR REPLACE PACKAGE BODY kontrol_motor AS
  TYPE metinler IS TABLE OF VARCHAR2(4000) INDEX BY PLS_INTEGER;
  TYPE sayac    IS TABLE OF PLS_INTEGER    INDEX BY VARCHAR2(4000);

  g_kalan  metinler;      -- tutmayan testlerin açıklamaları
  g_tamam  PLS_INTEGER;   -- tutan test sayısı

  ------------------------------------------------------------ yardımcılar
  FUNCTION sayi_yaz(p NUMBER) RETURN VARCHAR2 IS
    v VARCHAR2(100);
  BEGIN
    v := TO_CHAR(ROUND(p, 6), 'TM9', 'NLS_NUMERIC_CHARACTERS='',.''');
    RETURN REGEXP_REPLACE(v, '^(-?),', '\10,');
  END;

  FUNCTION tarih_yaz(p DATE) RETURN VARCHAR2 IS
  BEGIN
    RETURN TO_CHAR(p, CASE WHEN p = TRUNC(p) THEN 'YYYY-MM-DD' ELSE 'YYYY-MM-DD HH24:MI:SS' END);
  END;

  PROCEDURE isle(p_ad VARCHAR2, p_tuttu BOOLEAN, p_gelen VARCHAR2, p_beklenen VARCHAR2) IS
  BEGIN
    IF p_tuttu THEN
      g_tamam := g_tamam + 1;
    ELSE
      g_kalan(g_kalan.COUNT + 1) := SUBSTR(p_ad || ' → beklenen: ' || NVL(p_beklenen, '(boş)')
                                    || ', gelen: ' || NVL(p_gelen, '(boş)'), 1, 900);
    END IF;
  END;

  PROCEDURE esit(p_ad VARCHAR2, p_gelen NUMBER, p_beklenen NUMBER) IS
  BEGIN
    isle(p_ad, (p_gelen IS NULL AND p_beklenen IS NULL) OR NVL(ROUND(p_gelen, 6) = ROUND(p_beklenen, 6), FALSE),
         sayi_yaz(p_gelen), sayi_yaz(p_beklenen));
  END;

  PROCEDURE esit(p_ad VARCHAR2, p_gelen VARCHAR2, p_beklenen VARCHAR2) IS
  BEGIN
    isle(p_ad, (p_gelen IS NULL AND p_beklenen IS NULL) OR NVL(p_gelen = p_beklenen, FALSE), p_gelen, p_beklenen);
  END;

  PROCEDURE esit(p_ad VARCHAR2, p_gelen DATE, p_beklenen DATE) IS
  BEGIN
    isle(p_ad, (p_gelen IS NULL AND p_beklenen IS NULL) OR NVL(p_gelen = p_beklenen, FALSE),
         tarih_yaz(p_gelen), tarih_yaz(p_beklenen));
  END;

  PROCEDURE dogru(p_ad VARCHAR2, p_kosul BOOLEAN) IS
  BEGIN
    IF NVL(p_kosul, FALSE) THEN
      g_tamam := g_tamam + 1;
    ELSE
      g_kalan(g_kalan.COUNT + 1) := SUBSTR(p_ad, 1, 900);
    END IF;
  END;

  PROCEDURE hata_bekle(p_ad VARCHAR2, p_blok VARCHAR2, p_kod NUMBER) IS
  BEGIN
    EXECUTE IMMEDIATE p_blok;
    g_kalan(g_kalan.COUNT + 1) := SUBSTR(p_ad || ' → ORA' || TO_CHAR(p_kod, 'FM00000') || ' hatası bekleniyordu, hiç hata çıkmadı', 1, 900);
  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE = p_kod THEN
        g_tamam := g_tamam + 1;
      ELSE
        g_kalan(g_kalan.COUNT + 1) := SUBSTR(p_ad || ' → ORA' || TO_CHAR(p_kod, 'FM00000') || ' bekleniyordu, gelen: ' || SQLERRM, 1, 900);
      END IF;
  END;

  FUNCTION say(p_sorgu VARCHAR2) RETURN NUMBER IS
    n NUMBER;
  BEGIN
    EXECUTE IMMEDIATE p_sorgu INTO n;
    RETURN n;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
  END;

  -- Sorgunun çalışma planını tek satırda verir: 'INDEX RANGE SCAN IX_ORNEK; ...'
  FUNCTION plan_metni(p_sorgu VARCHAR2) RETURN VARCHAR2 IS
    v VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'DELETE FROM plan_table WHERE statement_id = ''ATLAS''';
    EXECUTE IMMEDIATE 'EXPLAIN PLAN SET STATEMENT_ID = ''ATLAS'' FOR ' || p_sorgu;
    EXECUTE IMMEDIATE q'[SELECT LISTAGG(operation || NVL2(options, ' ' || options, '') || NVL2(object_name, ' ' || object_name, ''), '; ')
                                WITHIN GROUP (ORDER BY id)
                         FROM   plan_table WHERE statement_id = 'ATLAS']' INTO v;
    RETURN v;
  END;

  -------------------------------------------- bir sorgunun sonucunu metne çevir
  PROCEDURE oku(p_sql CLOB, p_sutun OUT metinler, p_satir OUT metinler) IS
    c       INTEGER := DBMS_SQL.OPEN_CURSOR;
    adet    INTEGER;
    tanim   DBMS_SQL.DESC_TAB3;
    n       NUMBER;
    d       DATE;
    b       BOOLEAN;
    l       CLOB;
    s       VARCHAR2(4000);
    satir   VARCHAR2(32767);
    ignore  INTEGER;
  BEGIN
    DBMS_SQL.PARSE(c, p_sql, DBMS_SQL.NATIVE);
    DBMS_SQL.DESCRIBE_COLUMNS3(c, adet, tanim);
    FOR i IN 1 .. adet LOOP
      p_sutun(i) := tanim(i).col_name;
      CASE tanim(i).col_type
        WHEN 2   THEN DBMS_SQL.DEFINE_COLUMN(c, i, n);
        WHEN 12  THEN DBMS_SQL.DEFINE_COLUMN(c, i, d);
        WHEN 252 THEN DBMS_SQL.DEFINE_COLUMN(c, i, b);
        WHEN 112 THEN DBMS_SQL.DEFINE_COLUMN(c, i, l);
        ELSE          DBMS_SQL.DEFINE_COLUMN(c, i, s, 4000);
      END CASE;
    END LOOP;
    ignore := DBMS_SQL.EXECUTE(c);
    WHILE DBMS_SQL.FETCH_ROWS(c) > 0 AND p_satir.COUNT < 5000 LOOP
      satir := NULL;
      FOR i IN 1 .. adet LOOP
        CASE tanim(i).col_type
          WHEN 2   THEN DBMS_SQL.COLUMN_VALUE(c, i, n); s := sayi_yaz(n);
          WHEN 12  THEN DBMS_SQL.COLUMN_VALUE(c, i, d); s := tarih_yaz(d);
          WHEN 252 THEN DBMS_SQL.COLUMN_VALUE(c, i, b);
                        s := CASE WHEN b THEN 'TRUE' WHEN NOT b THEN 'FALSE' END;
          WHEN 112 THEN DBMS_SQL.COLUMN_VALUE(c, i, l); s := DBMS_LOB.SUBSTR(l, 1000, 1);
          ELSE          DBMS_SQL.COLUMN_VALUE(c, i, s);
        END CASE;
        satir := SUBSTR(satir || CASE WHEN i > 1 THEN ' | ' END || NVL(s, '(boş)'), 1, 1300);
      END LOOP;
      p_satir(p_satir.COUNT + 1) := satir;
    END LOOP;
    DBMS_SQL.CLOSE_CURSOR(c);
  EXCEPTION
    WHEN OTHERS THEN
      IF DBMS_SQL.IS_OPEN(c) THEN DBMS_SQL.CLOSE_CURSOR(c); END IF;
      RAISE;
  END;

  FUNCTION ayni_sira(a metinler, b metinler) RETURN BOOLEAN IS
  BEGIN
    IF a.COUNT <> b.COUNT THEN RETURN FALSE; END IF;
    FOR i IN 1 .. a.COUNT LOOP
      IF a(i) <> b(i) THEN RETURN FALSE; END IF;
    END LOOP;
    RETURN TRUE;
  END;

  -- a'da olup b'de olmayan satırlar (tekrar sayısı da sayılır)
  FUNCTION fark(a metinler, b metinler) RETURN metinler IS
    s  sayac;
    f  metinler;
  BEGIN
    FOR i IN 1 .. b.COUNT LOOP
      s(b(i)) := CASE WHEN s.EXISTS(b(i)) THEN s(b(i)) ELSE 0 END + 1;
    END LOOP;
    FOR i IN 1 .. a.COUNT LOOP
      IF s.EXISTS(a(i)) AND s(a(i)) > 0 THEN
        s(a(i)) := s(a(i)) - 1;
      ELSE
        f(f.COUNT + 1) := a(i);
      END IF;
    END LOOP;
    RETURN f;
  END;

  FUNCTION ayni_kume(a metinler, b metinler) RETURN BOOLEAN IS
  BEGIN
    RETURN a.COUNT = b.COUNT AND fark(a, b).COUNT = 0;
  END;

  FUNCTION birlestir(a metinler) RETURN VARCHAR2 IS
    v VARCHAR2(4000);
  BEGIN
    FOR i IN 1 .. a.COUNT LOOP
      v := SUBSTR(v || CASE WHEN i > 1 THEN ', ' END || a(i), 1, 1500);
    END LOOP;
    RETURN v;
  END;

  PROCEDURE kaydet(p_soru VARCHAR2, p_gecti VARCHAR2, p_an DATE) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO kontrol_gunluk (soru, gecti, gorunum_ani) VALUES (p_soru, p_gecti, p_an);
    COMMIT;
  END;

  PROCEDURE ekle(s IN OUT NOCOPY kontrol_sonuc, p_durum VARCHAR2, p_metin VARCHAR2) IS
  BEGIN
    s.EXTEND;
    s(s.LAST) := kontrol_satir(p_durum, SUBSTR(p_metin, 1, 1300));
  END;

  -------------------------------------------------------------- SORGU
  PROCEDURE sorgu_denetle(q kontrol_soru%ROWTYPE, s IN OUT NOCOPY kontrol_sonuc, p_gecti OUT BOOLEAN) IS
    v_an      DATE;
    v_durum   VARCHAR2(10);
    v_metin   VARCHAR2(4000);
    v_onceki  VARCHAR2(10);
    s_sut metinler;  s_sat metinler;
    b_sut metinler;  b_sat metinler;
    y_sut metinler;  y_sat metinler;
    eksik metinler;  fazla metinler;
    v_buldu   BOOLEAN := FALSE;
  BEGIN
    p_gecti := FALSE;
    BEGIN
      SELECT last_ddl_time, status INTO v_an, v_durum
      FROM   user_objects WHERE object_name = 'CEVAP' AND object_type = 'VIEW';
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        ekle(s, 'CEVAP YOK', 'Önce sorgunu CREATE OR REPLACE VIEW cevap AS satırının altına yazıp çalıştır, sonra kontrol et.');
        RETURN;
    END;

    SELECT MAX(soru) KEEP (DENSE_RANK LAST ORDER BY zaman) INTO v_onceki
    FROM   kontrol_gunluk WHERE gorunum_ani = v_an AND gecti = 'E' AND soru <> q.soru;
    IF v_onceki IS NOT NULL THEN
      ekle(s, 'ESKİ CEVAP', 'cevap görünümünde hâlâ ' || v_onceki || ' sorusunun cevabı duruyor. '
              || q.soru || ' için yazdığın CREATE OR REPLACE VIEW komutunu da çalıştır.');
      RETURN;
    END IF;

    BEGIN
      oku('SELECT * FROM cevap', s_sut, s_sat);
    EXCEPTION
      WHEN OTHERS THEN
        ekle(s, 'ORACLE HATASI', SQLERRM);
        RETURN;
    END;
    oku(q.cozum, b_sut, b_sat);

    SELECT text_vc INTO v_metin FROM user_views WHERE view_name = 'CEVAP';

    IF s_sut.COUNT <> b_sut.COUNT THEN
      ekle(s, 'HENÜZ DEĞİL', 'Sütun sayısı farklı: sende ' || s_sut.COUNT || ', beklenen ' || b_sut.COUNT || '.');
      ekle(s, 'BEKLENEN SÜTUNLAR', birlestir(b_sut));
      kaydet(q.soru, 'H', v_an);
      RETURN;
    END IF;

    p_gecti := CASE WHEN q.sirali = 'E' THEN ayni_sira(s_sat, b_sat) ELSE ayni_kume(s_sat, b_sat) END;

    IF p_gecti AND q.sart IS NOT NULL AND NOT REGEXP_LIKE(v_metin, q.sart, 'in') THEN
      p_gecti := FALSE;
      ekle(s, 'SONUÇ DOĞRU, AMA', q.sart_msj);
      kaydet(q.soru, 'H', v_an);
      RETURN;
    END IF;

    IF p_gecti THEN
      ekle(s, 'DOĞRU', CASE WHEN s_sat.COUNT = 1 THEN 'Tek satırlık sonuç tutuyor.'
                            ELSE s_sat.COUNT || ' satırın hepsi tutuyor.' END);
      kaydet(q.soru, 'E', v_an);
      RETURN;
    END IF;

    kaydet(q.soru, 'H', v_an);

    IF q.sirali = 'E' AND ayni_kume(s_sat, b_sat) THEN
      ekle(s, 'AZ KALDI', 'Satırların hepsi doğru, sıralaması farklı. ORDER BY kısmına bak.');
      FOR y IN (SELECT sorgu, aciklama FROM kontrol_yanlis WHERE soru = q.soru ORDER BY sira) LOOP
        BEGIN
          y_sut.DELETE;  y_sat.DELETE;
          oku(y.sorgu, y_sut, y_sat);
          IF ayni_sira(s_sat, y_sat) THEN
            ekle(s, 'NEDEN', y.aciklama);
            EXIT;
          END IF;
        EXCEPTION
          WHEN OTHERS THEN NULL;
        END;
      END LOOP;
      RETURN;
    END IF;

    eksik := fark(b_sat, s_sat);
    fazla := fark(s_sat, b_sat);
    ekle(s, 'HENÜZ DEĞİL', CASE
           WHEN s_sat.COUNT <> b_sat.COUNT
             THEN 'Satır sayısı farklı: sende ' || s_sat.COUNT || ', beklenen ' || b_sat.COUNT || '.'
           ELSE 'Satır sayısı doğru (' || b_sat.COUNT || '), ama ' || eksik.COUNT || ' satırın içeriği farklı.' END);

    FOR y IN (SELECT sorgu, aciklama FROM kontrol_yanlis WHERE soru = q.soru ORDER BY sira) LOOP
      BEGIN
        y_sut.DELETE;  y_sat.DELETE;
        oku(y.sorgu, y_sut, y_sat);
        IF ayni_kume(s_sat, y_sat) THEN
          ekle(s, 'NEDEN', y.aciklama);
          v_buldu := TRUE;
          EXIT;
        END IF;
      EXCEPTION
        WHEN OTHERS THEN NULL;   -- örnek yanlış sorgu çalışmadıysa atla
      END;
    END LOOP;

    IF NOT v_buldu AND fark(b_sut, s_sut).COUNT = 0 AND NOT ayni_sira(b_sut, s_sut) THEN
      ekle(s, 'NEDEN', 'Sütunların sırası farklı. Beklenen sıra: ' || birlestir(b_sut));
      RETURN;
    END IF;
    IF eksik.COUNT > 0 THEN
      ekle(s, 'SENDE OLMAYAN SATIR', eksik(1));
    END IF;
    IF fazla.COUNT > 0 THEN
      ekle(s, 'SENDE FAZLA OLAN SATIR', fazla(1));
    END IF;
  END;

  ------------------------------------------------------ NESNE, VERI, CIKTI
  FUNCTION nesne_hazir(p_nesne VARCHAR2, s IN OUT NOCOPY kontrol_sonuc) RETURN BOOLEAN IS
    v_var    NUMBER;
    v_bozuk  NUMBER;
  BEGIN
    IF p_nesne IS NULL THEN RETURN TRUE; END IF;
    SELECT COUNT(*), COUNT(CASE WHEN status <> 'VALID' THEN 1 END) INTO v_var, v_bozuk
    FROM   user_objects WHERE object_name = UPPER(p_nesne);
    IF v_var = 0 THEN
      ekle(s, 'BULUNAMADI', UPPER(p_nesne) || ' adında bir nesne yok. Önce onu oluşturan komutu çalıştır, adını da kontrol et.');
      RETURN FALSE;
    END IF;
    IF v_bozuk > 0 THEN
      FOR h IN (SELECT line, text FROM user_errors
                WHERE  name = UPPER(p_nesne) AND attribute = 'ERROR'
                ORDER  BY sequence FETCH FIRST 3 ROWS ONLY) LOOP
        ekle(s, 'DERLEME HATASI', h.line || '. satır: ' || h.text);
      END LOOP;
      IF s.COUNT > 0 THEN RETURN FALSE; END IF;
    END IF;
    RETURN TRUE;
  END;

  PROCEDURE testleri_kos(p_testler CLOB) IS
    v_bas   PLS_INTEGER := 1;
    v_son   PLS_INTEGER;
    v_blok  VARCHAR2(32767);
    k_ayrac CONSTANT VARCHAR2(5) := CHR(10) || '---' || CHR(10);
  BEGIN
    LOOP
      v_son  := INSTR(p_testler, k_ayrac, v_bas);
      v_blok := CASE WHEN v_son = 0 THEN SUBSTR(p_testler, v_bas)
                     ELSE SUBSTR(p_testler, v_bas, v_son - v_bas) END;
      IF TRIM(REPLACE(v_blok, CHR(10))) IS NOT NULL THEN
        BEGIN
          EXECUTE IMMEDIATE CASE WHEN REGEXP_LIKE(v_blok, '^\s*DECLARE', 'i') THEN v_blok
                                 ELSE 'BEGIN' || CHR(10) || v_blok || CHR(10) || 'END;' END;
        EXCEPTION
          WHEN OTHERS THEN
            g_kalan(g_kalan.COUNT + 1) := SUBSTR('Test çalışırken hata çıktı: ' || SQLERRM, 1, 900);
        END;
      END IF;
      EXIT WHEN v_son = 0;
      v_bas := v_son + LENGTH(k_ayrac);
    END LOOP;
  END;

  PROCEDURE testleri_kos_ayri(p_testler CLOB) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    testleri_kos(p_testler);
    ROLLBACK;
  END;

  PROCEDURE test_denetle(q kontrol_soru%ROWTYPE, s IN OUT NOCOPY kontrol_sonuc, p_gecti OUT BOOLEAN) IS
  BEGIN
    p_gecti := FALSE;
    IF NOT nesne_hazir(q.nesne, s) THEN
      RETURN;
    END IF;
    g_kalan.DELETE;
    g_tamam := 0;
    IF q.tur = 'VERI' THEN
      testleri_kos(q.testler);        -- henüz COMMIT edilmemiş satırları da görür
    ELSE
      testleri_kos_ayri(q.testler);   -- testlerin değiştirdiği her şey geri alınır
    END IF;
    p_gecti := g_kalan.COUNT = 0 AND g_tamam > 0;
    IF p_gecti THEN
      ekle(s, 'DOĞRU', g_tamam || ' testin hepsi geçti.');
    ELSE
      ekle(s, 'HENÜZ DEĞİL', (g_kalan.COUNT + g_tamam) || ' testten ' || g_tamam || ' tanesi geçti.');
      FOR i IN 1 .. LEAST(g_kalan.COUNT, 5) LOOP
        ekle(s, 'TUTMAYAN TEST', g_kalan(i));
      END LOOP;
    END IF;
    kaydet(q.soru, CASE WHEN p_gecti THEN 'E' ELSE 'H' END, NULL);
  END;

  PROCEDURE ciktiyi_al(p_blok CLOB, p_satir OUT metinler) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    v_satir DBMS_OUTPUT.CHARARR;
    n       INTEGER := 5000;
  BEGIN
    DBMS_OUTPUT.DISABLE;
    DBMS_OUTPUT.ENABLE(1000000);
    EXECUTE IMMEDIATE p_blok;
    DBMS_OUTPUT.GET_LINES(v_satir, n);
    FOR i IN 1 .. n LOOP
      p_satir(i) := NVL(RTRIM(SUBSTR(v_satir(i), 1, 1300)), ' ');
    END LOOP;
    ROLLBACK;
  END;

  PROCEDURE cikti_denetle(q kontrol_soru%ROWTYPE, s IN OUT NOCOPY kontrol_sonuc, p_gecti OUT BOOLEAN) IS
    s_sat metinler;
    b_sat metinler;
  BEGIN
    p_gecti := FALSE;
    IF NOT nesne_hazir(q.nesne, s) THEN
      RETURN;
    END IF;
    ciktiyi_al(q.cozum, b_sat);
    BEGIN
      ciktiyi_al('BEGIN ' || q.nesne || '; END;', s_sat);
    EXCEPTION
      WHEN OTHERS THEN
        ekle(s, 'ORACLE HATASI', SQLERRM);
        kaydet(q.soru, 'H', NULL);
        RETURN;
    END;
    p_gecti := ayni_sira(s_sat, b_sat);
    IF p_gecti THEN
      ekle(s, 'DOĞRU', 'Çıktının ' || b_sat.COUNT || ' satırı da tutuyor.');
    ELSIF s_sat.COUNT = 0 THEN
      ekle(s, 'HENÜZ DEĞİL', 'Ekrana hiçbir şey yazılmadı. DBMS_OUTPUT.PUT_LINE kullandın mı?');
      ekle(s, 'BEKLENEN İLK SATIR', b_sat(1));
    ELSE
      FOR i IN 1 .. GREATEST(s_sat.COUNT, b_sat.COUNT) LOOP
        IF NOT s_sat.EXISTS(i) OR NOT b_sat.EXISTS(i) OR s_sat(i) <> b_sat(i) THEN
          ekle(s, 'HENÜZ DEĞİL', 'Çıktı ' || i || '. satırda ayrılıyor.');
          ekle(s, 'BEKLENEN', CASE WHEN b_sat.EXISTS(i) THEN b_sat(i) ELSE '(burada bitmeliydi)' END);
          ekle(s, 'SENDEKİ',  CASE WHEN s_sat.EXISTS(i) THEN s_sat(i) ELSE '(çıktın burada bitti)' END);
          EXIT;
        END IF;
      END LOOP;
    END IF;
    kaydet(q.soru, CASE WHEN p_gecti THEN 'E' ELSE 'H' END, NULL);
  END;

  -------------------------------------------------------------- giriş
  FUNCTION denetle(p_soru VARCHAR2) RETURN kontrol_sonuc IS
    q       kontrol_soru%ROWTYPE;
    s       kontrol_sonuc := kontrol_sonuc();
    v_gecti BOOLEAN;
  BEGIN
    BEGIN
      SELECT * INTO q FROM kontrol_soru WHERE soru = TRIM(p_soru);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        ekle(s, 'SORU YOK', '"' || p_soru || '" numaralı soru bulunamadı. Numarayı bölüm.soru biçiminde yaz, örneğin 11.2.');
        RETURN s;
    END;
    CASE q.tur
      WHEN 'SORGU' THEN sorgu_denetle(q, s, v_gecti);
      WHEN 'CIKTI' THEN cikti_denetle(q, s, v_gecti);
      ELSE              test_denetle(q, s, v_gecti);
    END CASE;
    RETURN s;
  END;
END kontrol_motor;
/

CREATE OR REPLACE FUNCTION kontrol(soru VARCHAR2) RETURN kontrol_sonuc PIPELINED IS
  s kontrol_sonuc := kontrol_motor.denetle(soru);
BEGIN
  FOR i IN 1 .. s.COUNT LOOP
    PIPE ROW (s(i));
  END LOOP;
  RETURN;
END;
/

CREATE OR REPLACE VIEW ilerleme AS
SELECT q.bolum,
       COUNT(*)                                       AS soru_sayisi,
       COUNT(g.soru)                                  AS cozulen,
       LISTAGG(CASE WHEN g.soru IS NULL THEN q.soru END, ', ')
         WITHIN GROUP (ORDER BY TO_NUMBER(SUBSTR(q.soru, INSTR(q.soru, '.') + 1))) AS kalan
FROM   kontrol_soru q
LEFT   JOIN (SELECT DISTINCT soru FROM kontrol_gunluk WHERE gecti = 'E') g ON g.soru = q.soru
GROUP  BY q.bolum
ORDER  BY q.bolum;
