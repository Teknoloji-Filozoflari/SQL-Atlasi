-- 3. adım. Bunu tek başına çalıştırman gerekmez: Docker'da kendiliğinden, Docker'sız kurulumda yukle.sql ile çalışır.
-- CONVERT_TZ('Europe/Istanbul' gibi) bölge adlarını ancak sunucunun saat dilimi tabloları doluysa bilir. Windows'ta boş gelirler.
-- Boşlarsa derslerin kullandığı dört bölgeyi ekler, doluysa hiçbir şeyi değiştirmez.
USE atlas;
DROP PROCEDURE IF EXISTS saat_dilimi_ekle;
DELIMITER $$
CREATE PROCEDURE saat_dilimi_ekle()
BEGIN
  IF NOT EXISTS (SELECT 1 FROM mysql.time_zone_name WHERE Name = 'UTC') THEN
    INSERT INTO mysql.time_zone (Use_leap_seconds) VALUES ('N');
    SET @tz = LAST_INSERT_ID();
    INSERT INTO mysql.time_zone_name (Name, Time_zone_id) VALUES ('UTC', @tz);
    INSERT INTO mysql.time_zone_transition_type (Time_zone_id, Transition_type_id, `Offset`, Is_DST, Abbreviation) VALUES
      (@tz, 0, 0, 0, 'UTC');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM mysql.time_zone_name WHERE Name = 'Europe/Istanbul') THEN
    INSERT INTO mysql.time_zone (Use_leap_seconds) VALUES ('N');
    SET @tz = LAST_INSERT_ID();
    INSERT INTO mysql.time_zone_name (Name, Time_zone_id) VALUES ('Europe/Istanbul', @tz);
    INSERT INTO mysql.time_zone_transition_type (Time_zone_id, Transition_type_id, `Offset`, Is_DST, Abbreviation) VALUES
      (@tz, 0, 6952, 0, 'LMT'), (@tz, 1, 7016, 0, 'IMT'), (@tz, 2, 10800, 1, 'EEST'), (@tz, 3, 7200, 0, 'EET'), (@tz, 4, 10800, 0, '+03'), (@tz, 5, 14400, 1, '+04'), (@tz, 6, 10800, 1, 'EEST'), (@tz, 7, 7200, 0, 'EET'), (@tz, 8, 10800, 1, 'EEST'), (@tz, 9, 7200, 0, 'EET'), (@tz, 10, 10800, 0, '+03');
    INSERT INTO mysql.time_zone_transition (Time_zone_id, Transition_time, Transition_type_id) VALUES
      (@tz, -2147483648, 7), (@tz, 954025200, 6), (@tz, 972774000, 7), (@tz, 985474800, 6),
      (@tz, 1004223600, 7), (@tz, 1017529200, 6), (@tz, 1035673200, 7), (@tz, 1048978800, 6),
      (@tz, 1067122800, 7), (@tz, 1080428400, 6), (@tz, 1099177200, 7), (@tz, 1111878000, 6),
      (@tz, 1130626800, 7), (@tz, 1143327600, 6), (@tz, 1162076400, 7), (@tz, 1174784400, 8),
      (@tz, 1193533200, 9), (@tz, 1206838800, 8), (@tz, 1224982800, 9), (@tz, 1238288400, 8),
      (@tz, 1256432400, 9), (@tz, 1269738000, 8), (@tz, 1288486800, 9), (@tz, 1301274000, 8),
      (@tz, 1319936400, 9), (@tz, 1332637200, 8), (@tz, 1351386000, 9), (@tz, 1364691600, 8),
      (@tz, 1382835600, 9), (@tz, 1396227600, 8), (@tz, 1414285200, 9), (@tz, 1427590800, 8),
      (@tz, 1446944400, 9), (@tz, 1459040400, 8), (@tz, 1473195600, 4), (@tz, 2147483647, 4);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM mysql.time_zone_name WHERE Name = 'Europe/Berlin') THEN
    INSERT INTO mysql.time_zone (Use_leap_seconds) VALUES ('N');
    SET @tz = LAST_INSERT_ID();
    INSERT INTO mysql.time_zone_name (Name, Time_zone_id) VALUES ('Europe/Berlin', @tz);
    INSERT INTO mysql.time_zone_transition_type (Time_zone_id, Transition_type_id, `Offset`, Is_DST, Abbreviation) VALUES
      (@tz, 0, 3208, 0, 'LMT'), (@tz, 1, 7200, 1, 'CEST'), (@tz, 2, 3600, 0, 'CET'), (@tz, 3, 7200, 1, 'CEST'), (@tz, 4, 3600, 0, 'CET'), (@tz, 5, 10800, 1, 'CEMT'), (@tz, 6, 10800, 1, 'CEMT'), (@tz, 7, 7200, 1, 'CEST'), (@tz, 8, 3600, 0, 'CET');
    INSERT INTO mysql.time_zone_transition (Time_zone_id, Transition_time, Transition_type_id) VALUES
      (@tz, -2147483648, 8), (@tz, 954032400, 7), (@tz, 972781200, 8), (@tz, 985482000, 7),
      (@tz, 1004230800, 8), (@tz, 1017536400, 7), (@tz, 1035680400, 8), (@tz, 1048986000, 7),
      (@tz, 1067130000, 8), (@tz, 1080435600, 7), (@tz, 1099184400, 8), (@tz, 1111885200, 7),
      (@tz, 1130634000, 8), (@tz, 1143334800, 7), (@tz, 1162083600, 8), (@tz, 1174784400, 7),
      (@tz, 1193533200, 8), (@tz, 1206838800, 7), (@tz, 1224982800, 8), (@tz, 1238288400, 7),
      (@tz, 1256432400, 8), (@tz, 1269738000, 7), (@tz, 1288486800, 8), (@tz, 1301187600, 7),
      (@tz, 1319936400, 8), (@tz, 1332637200, 7), (@tz, 1351386000, 8), (@tz, 1364691600, 7),
      (@tz, 1382835600, 8), (@tz, 1396141200, 7), (@tz, 1414285200, 8), (@tz, 1427590800, 7),
      (@tz, 1445734800, 8), (@tz, 1459040400, 7), (@tz, 1477789200, 8), (@tz, 1490490000, 7),
      (@tz, 1509238800, 8), (@tz, 1521939600, 7), (@tz, 1540688400, 8), (@tz, 1553994000, 7),
      (@tz, 1572138000, 8), (@tz, 1585443600, 7), (@tz, 1603587600, 8), (@tz, 1616893200, 7),
      (@tz, 1635642000, 8), (@tz, 1648342800, 7), (@tz, 1667091600, 8), (@tz, 1679792400, 7),
      (@tz, 1698541200, 8), (@tz, 1711846800, 7), (@tz, 1729990800, 8), (@tz, 1743296400, 7),
      (@tz, 1761440400, 8), (@tz, 1774746000, 7), (@tz, 1792890000, 8), (@tz, 1806195600, 7),
      (@tz, 1824944400, 8), (@tz, 1837645200, 7), (@tz, 1856394000, 8), (@tz, 1869094800, 7),
      (@tz, 1887843600, 8), (@tz, 1901149200, 7), (@tz, 1919293200, 8), (@tz, 1932598800, 7),
      (@tz, 1950742800, 8), (@tz, 1964048400, 7), (@tz, 1982797200, 8), (@tz, 1995498000, 7),
      (@tz, 2014246800, 8), (@tz, 2026947600, 7), (@tz, 2045696400, 8), (@tz, 2058397200, 7),
      (@tz, 2077146000, 8), (@tz, 2090451600, 7), (@tz, 2108595600, 8), (@tz, 2121901200, 7),
      (@tz, 2140045200, 8);
  END IF;
  IF NOT EXISTS (SELECT 1 FROM mysql.time_zone_name WHERE Name = 'Asia/Tokyo') THEN
    INSERT INTO mysql.time_zone (Use_leap_seconds) VALUES ('N');
    SET @tz = LAST_INSERT_ID();
    INSERT INTO mysql.time_zone_name (Name, Time_zone_id) VALUES ('Asia/Tokyo', @tz);
    INSERT INTO mysql.time_zone_transition_type (Time_zone_id, Transition_type_id, `Offset`, Is_DST, Abbreviation) VALUES
      (@tz, 0, 33539, 0, 'LMT'), (@tz, 1, 36000, 1, 'JDT'), (@tz, 2, 32400, 0, 'JST'), (@tz, 3, 32400, 0, 'JST');
    INSERT INTO mysql.time_zone_transition (Time_zone_id, Transition_time, Transition_type_id) VALUES
      (@tz, -2147483648, 2);
  END IF;
END$$
DELIMITER ;
CALL saat_dilimi_ekle();
DROP PROCEDURE saat_dilimi_ekle;
