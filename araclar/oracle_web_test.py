"""Oracle kurulumu gerektirmeyen okuyucu, HTTP ve tarayıcı testleri."""
from contextlib import contextmanager
from decimal import Decimal
from http.client import HTTPConnection
import json
import re
import sys
from threading import Thread
from types import SimpleNamespace
import unittest

from oracle_web import AZAMI_SATIR, KOK, OTURUM, hucre, select_dogrula, sorgula, sunucu_kur


class OrnekOracleHatasi(Exception):
    pass


def taklit(sql):
    if "olmayan_sutun" in sql.lower():
        raise OrnekOracleHatasi('ORA-00904: "OLMAYAN_SUTUN": invalid identifier')
    return {"sutunlar": ["GONDERI_SAYISI", "NOT"], "satirlar": [["60", None]], "sinirlandi": False}


def test_sunucusu(port=0):
    return sunucu_kur(port, (KOK / "index.html").read_text(encoding="utf-8"), taklit, OrnekOracleHatasi)


class OracleWebTest(unittest.TestCase):
    def test_salt_okuma(self):
        for sql in [
            "SELECT 1 FROM dual;",
            "/* örnek */ WITH t AS (SELECT 1 a FROM dual) SELECT a FROM t; -- son",
            "SELECT q'[x'; DELETE FROM ...@...;]' FROM dual;",
            "SELECT 'it''s fine' FROM dual",
        ]:
            self.assertTrue(select_dogrula(sql))
        for sql in [
            "DELETE FROM gonderi", "SELECT * FROM gonderi; SELECT 1 FROM dual",
            "SELECT * FROM gonderi FOR UPDATE", "SELECT n FROM t@uzak",
            "WITH FUNCTION f RETURN NUMBER IS BEGIN RETURN 1; END; SELECT f FROM dual",
            "SELECT 'kapanmayan", "SELECT /* kapanmayan", "",
        ]:
            with self.subTest(sql=sql), self.assertRaises(ValueError):
                select_dogrula(sql)

    def test_sutun_satir_siniri(self):
        komutlar = []

        class Imlec:
            description = [SimpleNamespace(name="SAYI"), SimpleNamespace(name="NOT")]

            def __enter__(self):
                return self

            def __exit__(self, *args):
                pass

            def execute(self, sql, **kwargs):
                komutlar.append((sql, kwargs))

            def fetchmany(self, adet):
                return [(Decimal("12345678901234567890"), None)] * adet

        @contextmanager
        def baglan():
            yield SimpleNamespace(cursor=Imlec)

        veri = sorgula(SimpleNamespace(LOB=bytes), baglan, "SELECT * FROM ornek")
        self.assertEqual(komutlar, [
            *[(ayar, {}) for ayar in OTURUM],
            ("SET TRANSACTION READ ONLY", {}),
            ("SELECT * FROM ornek", {"fetch_decimals": True}),
        ])
        self.assertEqual(len(veri["satirlar"]), AZAMI_SATIR)
        self.assertEqual(veri["satirlar"][0], ["12345678901234567890", None])
        self.assertTrue(veri["sinirlandi"])

    def test_sayi_bicimi(self):
        self.assertEqual([hucre(d, bytes) for d in (Decimal("1234.5"), 2.5, Decimal("60"), "1.5", None)],
                         ["1234,5", "2,5", "60", "1.5", None])

    def test_http_ayni_kaynak(self):
        with test_sunucusu() as sunucu:
            isci = Thread(target=sunucu.serve_forever)
            isci.start()
            port = sunucu.server_port
            istemci = HTTPConnection("127.0.0.1", port, timeout=5)
            try:
                istemci.request("GET", "/")
                yanit = istemci.getresponse()
                self.assertEqual(yanit.status, 200)
                anahtar = re.search(r'<meta name="atlas-oracle" content="([^"]+)">', yanit.read().decode())[1]
                basliklar = {"Content-Type": "application/json", "Origin": f"http://127.0.0.1:{port}",
                             "X-Atlas-Oracle": anahtar}

                def sorgu(sql, **ek):
                    istemci.request("POST", "/api/oracle/sorgu", json.dumps({"sql": sql}), basliklar | ek)
                    yanit = istemci.getresponse()
                    return yanit.status, json.loads(yanit.read())

                self.assertEqual(sorgu("SELECT id FROM gonderi")[1]["satirlar"], [["60", None]])
                self.assertEqual(sorgu("SELECT * FROM gonderi", Origin="http://localhost")[0], 403)
                self.assertEqual(sorgu("SELECT 1 FROM dual", **{"X-Atlas-Oracle": "yanlis"})[0], 403)
                self.assertEqual(sorgu("DELETE FROM gonderi")[0], 400)
                self.assertEqual(sorgu("SELECT olmayan_sutun FROM gonderi")[0], 422)
                istemci.request("GET", "/oracle_web.py")
                yanit = istemci.getresponse()
                self.assertEqual(yanit.status, 404)
                yanit.read()
            finally:
                istemci.close()
                sunucu.shutdown()
                isci.join()


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--tarayici":
        with test_sunucusu(int(sys.argv[2])) as sunucu:
            sunucu.serve_forever()
    else:
        unittest.main()
