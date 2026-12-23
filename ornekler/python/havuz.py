import oracledb

kimlik = dict(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1")
havuz = oracledb.create_pool(**kimlik, min=1, max=5)


# 20 istek art arda gelsin, her biri bağlantı açıp kapatsın
def oturum_say(ac):
    oturumlar = set()
    for istek in range(20):
        with ac() as baglanti, baglanti.cursor() as komut:
            komut.execute("SELECT DBMS_SESSION.UNIQUE_SESSION_ID FROM dual")
            oturumlar.add(komut.fetchone()[0])
    return len(oturumlar)


print("Havuzla: ", oturum_say(havuz.acquire), "oturum")
print("Havuzsuz:", oturum_say(lambda: oracledb.connect(**kimlik)), "oturum")
