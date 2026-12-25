-- Kontrol sistemi: cevabını gerçek veriyle sınar ve sonucu Türkçe anlatır.
CREATE TABLE IF NOT EXISTS kontrol_gunluk (
  soru     varchar(10)  NOT NULL,
  gecti    boolean      NOT NULL,
  zaman    timestamp    NOT NULL DEFAULT clock_timestamp(),
  gorunum  text
);

CREATE TABLE kontrol_soru (
  soru    varchar(10)  CONSTRAINT kontrol_soru_pk PRIMARY KEY,
  bolum   integer      NOT NULL,
  baslik  text         NOT NULL,
  tur     varchar(10)  NOT NULL,
  sirali  boolean      NOT NULL DEFAULT false,
  cozum   text,
  nesne   text,
  testler text,
  ek      boolean      NOT NULL DEFAULT true
);

-- Cevabın metninde bulunması ya da bulunmaması gereken yazılışlar (soru "EXISTS ile çöz" diyorsa).
CREATE TABLE kontrol_sart (
  soru     varchar(10)  NOT NULL,
  sira     integer      NOT NULL,
  gerekli  boolean      NOT NULL,
  desen    text         NOT NULL,
  mesaj    text         NOT NULL,
  CONSTRAINT kontrol_sart_pk PRIMARY KEY (soru, sira)
);

-- İkinci denemede tablolara geçici olarak eklenen satırlar. soru '*' ise her soruda eklenir.
CREATE TABLE kontrol_ek (
  soru   varchar(10)  NOT NULL,
  sira   integer      NOT NULL,
  komut  text         NOT NULL,
  CONSTRAINT kontrol_ek_pk PRIMARY KEY (soru, sira)
);

CREATE TABLE kontrol_yanlis (
  soru      varchar(10)  NOT NULL,
  sira      integer      NOT NULL,
  sorgu     text         NOT NULL,
  aciklama  text         NOT NULL,
  CONSTRAINT kontrol_yanlis_pk PRIMARY KEY (soru, sira)
);

-- Görünümlerin senin yazdığın hâli. PostgreSQL görünümün metnini saklamaz, kendi yazışıyla yeniden kurar.
CREATE TABLE kontrol_metin (
  ad     text  CONSTRAINT kontrol_metin_pk PRIMARY KEY,
  metin  text  NOT NULL
);

SET client_min_messages = warning;
DROP SCHEMA IF EXISTS kontrol_motor CASCADE;
CREATE SCHEMA kontrol_motor;

CREATE TYPE kontrol_motor.satir AS (durum text, aciklama text);

------------------------------------------------------------ testlerin içinde kullanılan yardımcılar
CREATE FUNCTION kontrol_motor.isle(p_tuttu boolean, p_mesaj text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF coalesce(p_tuttu, false) THEN
    PERFORM set_config('kontrol.tamam', (coalesce(nullif(current_setting('kontrol.tamam', true), ''), '0')::int + 1)::text, false);
  ELSE
    PERFORM set_config('kontrol.kalan', (coalesce(nullif(current_setting('kontrol.kalan', true), ''), '[]')::jsonb
                                         || to_jsonb(left(p_mesaj, 900)))::text, false);
  END IF;
END $$;

CREATE FUNCTION kontrol_motor.fark_mesaji(p_ad text, p_gelen text, p_beklenen text) RETURNS text
LANGUAGE sql AS $$ SELECT p_ad || ' → beklenen: ' || coalesce(p_beklenen, '(boş)') || ', gelen: ' || coalesce(p_gelen, '(boş)') $$;

CREATE FUNCTION kontrol_motor.sayi_yaz(p numeric) RETURNS text
LANGUAGE sql AS $$ SELECT replace(trim_scale(round(p, 6))::text, '.', ',') $$;

CREATE FUNCTION kontrol_motor.tarih_yaz(p timestamp) RETURNS text
LANGUAGE sql AS $$ SELECT to_char(p, CASE WHEN p = date_trunc('day', p) THEN 'YYYY-MM-DD' ELSE 'YYYY-MM-DD HH24:MI:SS' END) $$;

CREATE FUNCTION kontrol_motor.esit(p_ad text, p_gelen numeric, p_beklenen numeric) RETURNS void
LANGUAGE sql AS $$ SELECT kontrol_motor.isle(round(p_gelen, 6) IS NOT DISTINCT FROM round(p_beklenen, 6),
  kontrol_motor.fark_mesaji(p_ad, kontrol_motor.sayi_yaz(p_gelen), kontrol_motor.sayi_yaz(p_beklenen))) $$;

CREATE FUNCTION kontrol_motor.esit(p_ad text, p_gelen text, p_beklenen text) RETURNS void
LANGUAGE sql AS $$ SELECT kontrol_motor.isle(p_gelen IS NOT DISTINCT FROM p_beklenen,
  kontrol_motor.fark_mesaji(p_ad, CASE WHEN p_gelen = '' THEN '''''' ELSE p_gelen END, p_beklenen)) $$;

CREATE FUNCTION kontrol_motor.esit(p_ad text, p_gelen timestamp, p_beklenen timestamp) RETURNS void
LANGUAGE sql AS $$ SELECT kontrol_motor.isle(p_gelen IS NOT DISTINCT FROM p_beklenen,
  kontrol_motor.fark_mesaji(p_ad, kontrol_motor.tarih_yaz(p_gelen), kontrol_motor.tarih_yaz(p_beklenen))) $$;

CREATE FUNCTION kontrol_motor.dogru(p_ad text, p_kosul boolean) RETURNS void
LANGUAGE sql AS $$ SELECT kontrol_motor.isle(p_kosul, p_ad) $$;

-- Komutun verilen SQLSTATE koduyla hata vermesini bekler. Komutun yaptığı her durumda geri alınır.
CREATE FUNCTION kontrol_motor.hata_bekle(p_ad text, p_komut text, p_kod text) RETURNS void
LANGUAGE plpgsql AS $$
DECLARE
  v_kod  text;
  v_msj  text;
BEGIN
  BEGIN
    EXECUTE p_komut;
    SET CONSTRAINTS ALL IMMEDIATE;
    RAISE SQLSTATE 'ATLAS';
  EXCEPTION WHEN OTHERS THEN
    v_kod := SQLSTATE;
    v_msj := SQLERRM;
  END;
  PERFORM kontrol_motor.isle(v_kod = p_kod, p_ad || ' → ' || p_kod || CASE WHEN v_kod = 'ATLAS'
    THEN ' hatası bekleniyordu, hiç hata çıkmadı' ELSE ' bekleniyordu, gelen: ' || v_kod || ' ' || v_msj END);
END $$;

CREATE FUNCTION kontrol_motor.say(p_sorgu text) RETURNS numeric
LANGUAGE plpgsql AS $$
DECLARE
  n  numeric;
BEGIN
  EXECUTE p_sorgu INTO n;
  RETURN n;
END $$;

------------------------------------------------------------ bir sorgunun sonucunu metne çevir
CREATE FUNCTION kontrol_motor.deger_yaz(p json) RETURNS text
LANGUAGE sql AS $$
  SELECT CASE json_typeof(p)
           WHEN 'null'   THEN '(boş)'
           WHEN 'number' THEN kontrol_motor.sayi_yaz((p #>> '{}')::numeric)
           WHEN 'string' THEN CASE
             WHEN p #>> '{}' = '' THEN ''''''
             WHEN p #>> '{}' IS JSON OBJECT THEN left((p #>> '{}')::jsonb::text, 1000)
             WHEN p #>> '{}' ~ '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d'
               THEN regexp_replace(regexp_replace(replace(p #>> '{}', 'T', ' '), '[+-]\d\d(:\d\d)?$', ''), ' 00:00:00$', '')
             ELSE left(p #>> '{}', 1000) END
           ELSE left(p::jsonb::text, 1000)          -- boşluk ve alan sırası fark etmesin
         END $$;

CREATE FUNCTION kontrol_motor.oku(p_sql text, OUT sutun text[], OUT satir text[])
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE format($f$
    SELECT coalesce(array_agg(left((SELECT string_agg(kontrol_motor.deger_yaz(h.value), ' | ' ORDER BY h.ordinality)
                                    FROM   json_each(j) WITH ORDINALITY h), 1300) ORDER BY n), '{}'),
           (SELECT array_agg(s.key ORDER BY s.ordinality)
            FROM   json_each((array_agg(j ORDER BY n))[1]) WITH ORDINALITY s)
    FROM  (SELECT row_to_json(t) AS j, row_number() OVER () AS n
           FROM  (%s
                 ) t
           LIMIT 5000) x $f$, p_sql) INTO satir, sutun;
END $$;

-- a'da olup b'de olmayan satırlar (tekrar sayısı da sayılır)
CREATE FUNCTION kontrol_motor.fark(a text[], b text[]) RETURNS text[]
LANGUAGE sql AS $$
  SELECT coalesce(array_agg(x.v ORDER BY x.n), '{}')
  FROM  (SELECT v, n, row_number() OVER (PARTITION BY v COLLATE "C" ORDER BY n) AS kacinci
         FROM   unnest(a) WITH ORDINALITY u (v, n)) x
  LEFT   JOIN (SELECT v, count(*) AS adet FROM unnest(b) v GROUP BY v) y ON y.v = x.v
  WHERE  x.kacinci > coalesce(y.adet, 0) $$;

CREATE FUNCTION kontrol_motor.tutuyor(p_sirali boolean, a text[], b text[]) RETURNS boolean
LANGUAGE sql AS $$
  SELECT CASE WHEN p_sirali THEN a = b ELSE cardinality(a) = cardinality(b) AND cardinality(kontrol_motor.fark(a, b)) = 0 END $$;

------------------------------------------------------------ yazılış koşulları
-- Cevabın metni: görünümse sorgusu, fonksiyonsa kaynak kodu. Yorumlar ve baştaki CREATE VIEW ... AS
-- atılır: "-- JOIN yok" yazan ceza yemesin, "WITH ile başlasın" diyen koşul da görünümün sorgusuna baksın.
CREATE FUNCTION kontrol_motor.cevap_metni(p_nesne text) RETURNS text
LANGUAGE sql AS $$
  SELECT regexp_replace(regexp_replace(regexp_replace(coalesce(
           (SELECT metin FROM kontrol_metin WHERE ad = lower(p_nesne)),
           (SELECT pg_get_viewdef(oid) FROM pg_class WHERE relname = lower(p_nesne) AND relkind IN ('v', 'm') AND relnamespace = 'public'::regnamespace),
           (SELECT string_agg(prosrc, ' ') FROM pg_proc WHERE proname = lower(p_nesne) AND pronamespace = 'public'::regnamespace)),
           '/\*.*?\*/', ' ', 'g'), '--[^\n]*', ' ', 'g'),
           '^\s*CREATE\s+(OR\s+REPLACE\s+)?((TEMP|TEMPORARY|MATERIALIZED|RECURSIVE)\s+)*VIEW\s+[^\s(]+\s*(\([^)]*\)\s*)?AS\s', '', 'i') $$;

-- Tutmayan ilk koşulun mesajı, hepsi tutuyorsa NULL
CREATE FUNCTION kontrol_motor.yazilis_uyarisi(p_soru text, p_nesne text) RETURNS text
LANGUAGE sql AS $$
  SELECT mesaj FROM kontrol_sart
  WHERE  soru = p_soru AND (kontrol_motor.cevap_metni(p_nesne) ~* desen) <> gerekli
  ORDER  BY sira LIMIT 1 $$;

------------------------------------------------------------ SORGU
-- Aynı sonucu veren bilinen bir yanlış varsa açıklaması
CREATE FUNCTION kontrol_motor.neden(p_soru text, p_sirali boolean, p_satir text[]) RETURNS text
LANGUAGE plpgsql AS $$
DECLARE
  y      kontrol_yanlis;
  y_sat  text[];
BEGIN
  FOR y IN SELECT * FROM kontrol_yanlis WHERE soru = p_soru ORDER BY sira LOOP
    BEGIN
      y_sat := (kontrol_motor.oku(y.sorgu)).satir;
      IF kontrol_motor.tutuyor(p_sirali, p_satir, y_sat) THEN
        RETURN y.aciklama;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN NULL;   -- örnek yanlış sorgu çalışmadıysa atla
    END;
  END LOOP;
  RETURN NULL;
END $$;

-- Tutmayan bir sonucu anlatır. p_ek: karşılaştırma eklenen deneme satırlarıyla yapıldı
CREATE FUNCTION kontrol_motor.farki_anlat(q kontrol_soru, p_ek boolean, s_sut text[], s_sat text[], b_sut text[], b_sat text[])
RETURNS SETOF kontrol_motor.satir
LANGUAGE plpgsql AS $$
DECLARE
  eksik     text[]  := kontrol_motor.fark(b_sat, s_sat);
  fazla     text[]  := kontrol_motor.fark(s_sat, b_sat);
  v_sirada  boolean := q.sirali AND cardinality(eksik) = 0 AND cardinality(fazla) = 0;
  v_neden   text;
BEGIN
  IF p_ek THEN
    RETURN NEXT ('BU VERİDE DOĞRU, AMA', 'Tablolardaki satırlarla sonuç tutuyor. Kontrol birkaç deneme satırı ekleyip sorgunu bir kere daha çalıştırdı, '
      || CASE WHEN v_sirada THEN 'bu sefer sıralama ayrıldı.' ELSE 'bu sefer sonuç ayrıldı.' END || ' Eklenen satırlar geri alındı.')::kontrol_motor.satir;
  ELSIF v_sirada THEN
    RETURN NEXT ('AZ KALDI', 'Satırların hepsi doğru, sıralaması farklı. ORDER BY kısmına bak.')::kontrol_motor.satir;
  ELSE
    RETURN NEXT ('HENÜZ DEĞİL', CASE
      WHEN cardinality(s_sat) <> cardinality(b_sat)
        THEN 'Satır sayısı farklı: sende ' || cardinality(s_sat) || ', beklenen ' || cardinality(b_sat) || '.'
      ELSE 'Satır sayısı doğru (' || cardinality(b_sat) || '), ama ' || cardinality(eksik) || ' satırın içeriği farklı.' END)::kontrol_motor.satir;
  END IF;

  v_neden := kontrol_motor.neden(q.soru, v_sirada, s_sat);
  IF v_neden IS NOT NULL THEN
    RETURN NEXT ('NEDEN', v_neden)::kontrol_motor.satir;
  ELSIF s_sut <> b_sut AND cardinality(kontrol_motor.fark(b_sut, s_sut)) = 0 THEN
    RETURN NEXT ('NEDEN', 'Sütunların sırası farklı. Beklenen sıra: ' || array_to_string(b_sut, ', '))::kontrol_motor.satir;
    RETURN;
  END IF;
  IF v_sirada THEN
    FOR i IN 1 .. cardinality(b_sat) LOOP
      IF p_ek AND s_sat[i] <> b_sat[i] THEN
        RETURN NEXT ('BEKLENEN ' || i || '. SATIR', b_sat[i])::kontrol_motor.satir;
        RETURN NEXT ('SENDEKİ ' || i || '. SATIR', s_sat[i])::kontrol_motor.satir;
        EXIT;
      END IF;
    END LOOP;
    RETURN;
  END IF;
  IF cardinality(eksik) > 0 THEN
    RETURN NEXT ('SENDE OLMAYAN SATIR', eksik[1])::kontrol_motor.satir;
  END IF;
  IF cardinality(fazla) > 0 THEN
    RETURN NEXT ('SENDE FAZLA OLAN SATIR', fazla[1])::kontrol_motor.satir;
  END IF;
END $$;

-- Eldeki veride rastlantıyla tutan cevabı yakalar: tablolara sınırda duran, boş ya da tekrar eden
-- satırlar ekler, iki sorguyu yeniden karşılaştırır, sonra eklediği her şeyi geri alır.
-- Geri alma şöyle: BEGIN ... EXCEPTION bloğu hatayla biterse içinde yapılan bütün değişiklikler geri alınır.
CREATE FUNCTION kontrol_motor.ek_satirlarda(q kontrol_soru) RETURNS SETOF kontrol_motor.satir
LANGUAGE plpgsql AS $$
DECLARE
  k        text;
  s_sut    text[];
  s_sat    text[];
  b_sut    text[];
  b_sat    text[];
  v_sonuc  kontrol_motor.satir[] := '{}';
BEGIN
  IF NOT q.ek THEN
    RETURN;
  END IF;
  BEGIN
    FOR k IN SELECT komut FROM kontrol_ek WHERE soru IN ('*', q.soru) ORDER BY soru = q.soru, sira LOOP
      EXECUTE k;
    END LOOP;
    SELECT * INTO b_sut, b_sat FROM kontrol_motor.oku(q.cozum);
    BEGIN
      SELECT * INTO s_sut, s_sat FROM kontrol_motor.oku('SELECT * FROM cevap');
      IF NOT kontrol_motor.tutuyor(q.sirali, s_sat, b_sat) THEN
        v_sonuc := ARRAY(SELECT f FROM kontrol_motor.farki_anlat(q, true, s_sut, s_sat, b_sut, b_sat) f);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        v_sonuc := ARRAY[('BU VERİDE DOĞRU, AMA', 'Tablolardaki satırlarla sonuç tutuyor. Kontrol birkaç deneme satırı ekleyince sorgun hata verdi. Eklenen satırlar geri alındı.'),
                         ('POSTGRESQL HATASI', SQLERRM)]::kontrol_motor.satir[];
    END;
    RAISE SQLSTATE 'ATLAS';
  EXCEPTION
    WHEN SQLSTATE 'ATLAS' THEN NULL;
    WHEN OTHERS THEN v_sonuc := '{}';      -- tablolar değiştirilmiş olabilir: ikinci deneme yapılmaz
  END;
  RETURN QUERY SELECT * FROM unnest(v_sonuc);
END $$;

CREATE FUNCTION kontrol_motor.sorgu_denetle(q kontrol_soru) RETURNS SETOF kontrol_motor.satir
LANGUAGE plpgsql AS $$
DECLARE
  v_an      text;
  v_onceki  text;
  v_neden   text;
  v_gecti   boolean := false;
  s_sut     text[];
  s_sat     text[];
  b_sut     text[];
  b_sat     text[];
BEGIN
  -- cevap görünümü en son ne zaman kuruldu? Her CREATE VIEW bu değeri değiştirir.
  SELECT r.oid || ':' || r.xmin INTO v_an
  FROM   pg_rewrite r JOIN pg_class c ON c.oid = r.ev_class
  WHERE  c.oid = to_regclass('cevap') AND c.relkind = 'v';
  IF v_an IS NULL THEN
    RETURN NEXT ('CEVAP YOK', 'Önce sorgunu CREATE OR REPLACE VIEW cevap AS satırının altına yazıp çalıştır, sonra kontrol et.')::kontrol_motor.satir;
    RETURN;
  END IF;
  SELECT g.soru INTO v_onceki FROM kontrol_gunluk g WHERE g.gorunum = v_an AND g.gecti AND g.soru <> q.soru ORDER BY g.zaman DESC LIMIT 1;

  SELECT array_agg(attname ORDER BY attnum) INTO s_sut FROM pg_attribute WHERE attrelid = to_regclass('cevap') AND attnum > 0;
  BEGIN
    s_sat := (kontrol_motor.oku('SELECT * FROM cevap')).satir;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NEXT ('POSTGRESQL HATASI', SQLERRM)::kontrol_motor.satir;
      RETURN;
  END;
  SELECT * INTO b_sut, b_sat FROM kontrol_motor.oku(q.cozum);

  IF v_onceki IS NOT NULL AND (cardinality(s_sut) <> cardinality(b_sut) OR NOT kontrol_motor.tutuyor(q.sirali, s_sat, b_sat)) THEN
    RETURN NEXT ('ESKİ CEVAP', 'cevap görünümünde hâlâ ' || v_onceki || ' sorusunun cevabı duruyor. '
      || q.soru || ' için yazdığın CREATE OR REPLACE VIEW komutunu çalıştır. Çalıştırdıysan ve hata verdiyse önce onu düzelt.')::kontrol_motor.satir;
    RETURN;
  END IF;

  IF cardinality(s_sut) <> cardinality(b_sut) THEN
    RETURN NEXT ('HENÜZ DEĞİL', 'Sütun sayısı farklı: sende ' || cardinality(s_sut) || ', beklenen ' || cardinality(b_sut) || '.')::kontrol_motor.satir;
    v_neden := kontrol_motor.neden(q.soru, false, s_sat);
    IF v_neden IS NOT NULL THEN
      RETURN NEXT ('NEDEN', v_neden)::kontrol_motor.satir;
    END IF;
    RETURN NEXT ('BEKLENEN SÜTUNLAR', array_to_string(b_sut, ', '))::kontrol_motor.satir;
  ELSIF NOT kontrol_motor.tutuyor(q.sirali, s_sat, b_sat) THEN
    RETURN QUERY SELECT * FROM kontrol_motor.farki_anlat(q, false, s_sut, s_sat, b_sut, b_sat);
  ELSE
    v_neden := kontrol_motor.yazilis_uyarisi(q.soru, 'cevap');
    IF v_neden IS NOT NULL THEN
      RETURN NEXT ('SONUÇ DOĞRU, AMA', v_neden)::kontrol_motor.satir;
    ELSE
      RETURN QUERY SELECT * FROM kontrol_motor.ek_satirlarda(q);
      IF NOT FOUND THEN
        v_gecti := true;
        RETURN NEXT ('DOĞRU', CASE WHEN cardinality(s_sat) = 1 THEN 'Tek satırlık sonuç tutuyor.'
                                   ELSE cardinality(s_sat) || ' satırın hepsi tutuyor.' END)::kontrol_motor.satir;
      END IF;
    END IF;
  END IF;
  INSERT INTO kontrol_gunluk (soru, gecti, gorunum) VALUES (q.soru, v_gecti, v_an);
END $$;

------------------------------------------------------------ NESNE, VERI
CREATE FUNCTION kontrol_motor.test_denetle(q kontrol_soru) RETURNS SETOF kontrol_motor.satir
LANGUAGE plpgsql AS $$
DECLARE
  v_blok   text;
  v_ad     text;
  v_uyari  text;
  v_tamam  integer := 0;
  v_kalan  text[]  := '{}';
  v_gecti  boolean := false;
BEGIN
  IF q.nesne IS NOT NULL THEN
    SELECT ad INTO v_ad
    FROM  (SELECT relname::text AS ad FROM pg_class WHERE relnamespace = 'public'::regnamespace
           UNION ALL
           SELECT proname FROM pg_proc WHERE pronamespace = 'public'::regnamespace
           UNION ALL
           SELECT typname FROM pg_type WHERE typnamespace = 'public'::regnamespace) x
    WHERE  lower(ad COLLATE "C") = lower(q.nesne COLLATE "C") ORDER BY ad = lower(q.nesne COLLATE "C") DESC LIMIT 1;
    IF v_ad IS NULL THEN
      RETURN NEXT ('BULUNAMADI', lower(q.nesne COLLATE "C") || ' adında bir nesne yok. Önce onu oluşturan komutu çalıştır, adını da kontrol et.')::kontrol_motor.satir;
      RETURN;
    ELSIF v_ad <> lower(q.nesne COLLATE "C") THEN
      RETURN NEXT ('BULUNAMADI', 'Adı "' || v_ad || '" diye çift tırnakla yazmışsın, bu yüzden büyük harfli duruyor. Tırnaksız yaz.')::kontrol_motor.satir;
      RETURN;
    END IF;
  END IF;
  BEGIN                                     -- testlerin değiştirdiği her şey geri alınır
    PERFORM set_config('kontrol.tamam', '0', false), set_config('kontrol.kalan', '[]', false);
    FOR v_blok IN SELECT b FROM regexp_split_to_table(q.testler, '\n---\n') b WHERE btrim(b, E' \n') <> '' LOOP
      BEGIN
        EXECUTE 'DO ' || quote_literal(CASE WHEN v_blok ~* '^\s*DECLARE' THEN v_blok ELSE E'BEGIN\n' || v_blok || E'\nEND' END);
      EXCEPTION
        WHEN OTHERS THEN
          PERFORM kontrol_motor.isle(false, 'Test çalışırken hata çıktı: ' || SQLERRM);
      END;
    END LOOP;
    v_tamam := current_setting('kontrol.tamam')::int;
    v_kalan := ARRAY(SELECT jsonb_array_elements_text(current_setting('kontrol.kalan')::jsonb));
    RAISE SQLSTATE 'ATLAS';
  EXCEPTION
    WHEN SQLSTATE 'ATLAS' THEN NULL;
  END;
  IF cardinality(v_kalan) = 0 AND v_tamam > 0 THEN
    v_uyari := kontrol_motor.yazilis_uyarisi(q.soru, q.nesne);
    v_gecti := v_uyari IS NULL;
    RETURN NEXT CASE WHEN v_gecti THEN ('DOĞRU', v_tamam || ' testin hepsi geçti.')::kontrol_motor.satir
                     ELSE ('SONUÇ DOĞRU, AMA', v_uyari)::kontrol_motor.satir END;
  ELSE
    RETURN NEXT ('HENÜZ DEĞİL', (cardinality(v_kalan) + v_tamam) || ' testten ' || v_tamam || ' tanesi geçti.')::kontrol_motor.satir;
    RETURN QUERY SELECT 'TUTMAYAN TEST', x FROM unnest(v_kalan[1:5]) x;
  END IF;
  INSERT INTO kontrol_gunluk (soru, gecti) VALUES (q.soru, v_gecti);
END $$;

------------------------------------------------------------ giriş
CREATE OR REPLACE FUNCTION kontrol(soru text) RETURNS TABLE (durum text, aciklama text)
LANGUAGE plpgsql AS $$
DECLARE
  q  kontrol_soru;
BEGIN
  SELECT * INTO q FROM kontrol_soru k WHERE k.soru = btrim(kontrol.soru);
  IF q.soru IS NULL THEN
    RETURN QUERY SELECT 'SORU YOK', '"' || btrim(kontrol.soru) || '" numaralı soru bulunamadı. Numarayı bölüm.soru biçiminde yaz, örneğin 11.2.';
  ELSIF q.tur = 'SORGU' THEN
    RETURN QUERY SELECT * FROM kontrol_motor.sorgu_denetle(q);
  ELSE
    RETURN QUERY SELECT * FROM kontrol_motor.test_denetle(q);
  END IF;
END $$;

CREATE OR REPLACE VIEW ilerleme AS
SELECT q.bolum,
       count(*)       AS soru_sayisi,
       count(g.soru)  AS cozulen,
       string_agg(CASE WHEN g.soru IS NULL THEN q.soru END, ', ' ORDER BY split_part(q.soru, '.', 2)::int) AS kalan
FROM   kontrol_soru q
LEFT   JOIN (SELECT DISTINCT soru FROM kontrol_gunluk WHERE gecti) g ON g.soru = q.soru
GROUP  BY q.bolum
ORDER  BY q.bolum;

RESET client_min_messages;
