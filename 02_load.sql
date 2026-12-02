USE edge_gateway_db;

-- A. Muat file mentah ke tabel staging (sesuaikan path folder dengan lokasi di laptopmu)
LOAD DATA LOCAL INFILE 'C:/Users/naufa/Documents/tugas matkul/basdat/TUBES/edge-gateway-sbd/mote_locs.txt'
INTO TABLE stg_mote_locs
FIELDS TERMINATED BY ' '
LINES TERMINATED BY '\n';

LOAD DATA LOCAL INFILE 'C:/Users/naufa/Documents/tugas matkul/basdat/TUBES/edge-gateway-sbd/data.txt'
INTO TABLE stg_raw_readings
FIELDS TERMINATED BY ' '
LINES TERMINATED BY '\n';

-- B. Isi Tabel Master Zona (4 zona untuk menampung perluasan 200 node)
START TRANSACTION;
INSERT INTO zones (zona_id, nama_zona, keterangan) VALUES
(1, 'Zona Utama (Asli)', 'Area sensor laboratorium Intel Berkeley asli (Node 1-54)'),
(2, 'Zona Ekspansi Utara', 'Area perluasan node replikasi tahap 1 (Node 55-108)'),
(3, 'Zona Ekspansi Timur', 'Area perluasan node replikasi tahap 2 (Node 109-162)'),
(4, 'Zona Ekspansi Selatan', 'Area perluasan node replikasi tahap 3 (Node 163-200)');
COMMIT;

-- C. Bangkitkan deret angka 1..200 dan 0..86399 menggunakan CTE Rekursif (MySQL 8 / MariaDB 10.2+)
SET SESSION cte_max_recursion_depth = 100000;

START TRANSACTION;
-- Isi 200 Node dengan memetakan ulang 54 koordinat asli dan menggeser koordinat per zona
INSERT INTO nodes (node_id, zona_id, coord_x, coord_y)
WITH RECURSIVE seq_nodes(n) AS (
    SELECT 1
    UNION ALL
    SELECT n + 1 FROM seq_nodes WHERE n < 200
)
SELECT 
    s.n AS node_id,
    FLOOR((s.n - 1) / 54) + 1 AS zona_id,
    ROUND(m.x_loc + (FLOOR((s.n - 1) / 54) * 10.00), 2) AS coord_x,
    ROUND(m.y_loc + (FLOOR((s.n - 1) / 54) * 5.00), 2) AS coord_y
FROM seq_nodes s
JOIN stg_mote_locs m ON m.mote_id = ((s.n - 1) % 54) + 1;
COMMIT;

-- D. Siapkan pool bacaan bersih (membuang NULL & outlier ekstrem) dengan nomor urut 0..N-1
CREATE TEMPORARY TABLE clean_pool (
    seq_id INT UNSIGNED PRIMARY KEY,
    suhu_c DECIMAL(4,2),
    kelembapan_pct DECIMAL(5,2),
    cahaya_lux DECIMAL(6,1),
    tegangan_v DECIMAL(4,3)
) ENGINE=InnoDB;

SET @row_num = -1;
INSERT INTO clean_pool (seq_id, suhu_c, kelembapan_pct, cahaya_lux, tegangan_v)
SELECT 
    (@row_num := @row_num + 1) AS seq_id,
    ROUND(temperature, 2),
    ROUND(humidity, 2),
    ROUND(light, 1),
    ROUND(voltage, 3)
FROM stg_raw_readings
WHERE moteid BETWEEN 1 AND 54
  AND temperature BETWEEN -10.0 AND 60.0
  AND humidity BETWEEN 0.0 AND 100.0
  AND light BETWEEN 0.0 AND 99999.9
  AND voltage BETWEEN 1.500 AND 3.500;

SELECT COUNT(*) INTO @pool_size FROM clean_pool;

-- E. Tabel bantu 86.400 detik (1 hari penuh dengan interval 1 detik)
CREATE TEMPORARY TABLE seq_seconds (
    sec_offset INT UNSIGNED PRIMARY KEY
) ENGINE=InnoDB;

INSERT INTO seq_seconds (sec_offset)
WITH RECURSIVE cte_sec(s) AS (
    SELECT 0
    UNION ALL
    SELECT s + 1 FROM cte_sec WHERE s < 86399
)
SELECT s FROM cte_sec;

-- F. Muat 17.280.000 baris ke sensor_readings dalam batch transaksi per 20 node (1,728 juta baris/transaksi)
DELIMITER //
CREATE PROCEDURE sp_load_profil_d()
BEGIN
    DECLARE v_node INT DEFAULT 1;
    WHILE v_node <= 200 DO
        START TRANSACTION;
        INSERT INTO sensor_readings (node_id, waktu_baca, suhu_c, kelembapan_pct, cahaya_lux, tegangan_v)
        SELECT 
            n.node_id,
            DATE_ADD('2026-01-01 00:00:00', INTERVAL s.sec_offset SECOND) AS waktu_baca,
            p.suhu_c,
            p.kelembapan_pct,
            p.cahaya_lux,
            p.tegangan_v
        FROM nodes n
        CROSS JOIN seq_seconds s
        JOIN clean_pool p ON p.seq_id = ((s.sec_offset + (n.node_id * 137)) % @pool_size)
        WHERE n.node_id BETWEEN v_node AND (v_node + 19);
        COMMIT;
        
        SET v_node = v_node + 20;
    END WHILE;
END //
DELIMITER ;

CALL sp_load_profil_d();
DROP PROCEDURE sp_load_profil_d;

SELECT COUNT(*) AS baris_mentah FROM stg_raw_readings;
SELECT @pool_size AS pool_bersih;

-- G. Bersihkan tabel staging agar tidak membebani kapasitas disk akhir
DROP TABLE IF EXISTS stg_raw_readings;
DROP TABLE IF EXISTS stg_mote_locs;

-- Verifikasi akhir
SELECT COUNT(*) AS total_node FROM nodes;
SELECT COUNT(*) AS total_readings_1_hari FROM sensor_readings;