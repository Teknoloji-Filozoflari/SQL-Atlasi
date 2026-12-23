import oracledb

kutuya_yazilan = "x' OR '1' = '1"

with oracledb.connect(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1") as baglanti:
    with baglanti.cursor() as komut:
        # Yanlış: kullanıcının yazdığı, SQL'in parçası oluyor
        komut.execute("SELECT COUNT(*) FROM musteri WHERE ad = '" + kutuya_yazilan + "'")
        print("Birleştirerek:", komut.fetchone()[0], "müşteri")

        # Doğru: kullanıcının yazdığı yalnızca bir değer
        komut.execute("SELECT COUNT(*) FROM musteri WHERE ad = :ad", ad=kutuya_yazilan)
        print("Parametreyle:", komut.fetchone()[0], "müşteri")
