USE edge_gateway_db;

-- Kueri 1: Pemantauan global seluruh 200 node pada jendela waktu tertentu (10 menit)
-- Tanpa indeks pada waktu_baca, MySQL terpaksa memindai seluruh 17,28 juta baris (Full Table Scan)
EXPLAIN ANALYZE
SELECT 
    COUNT(*) AS total_sampel,
    ROUND(AVG(suhu_c), 2) AS rata_suhu,
    ROUND(AVG(kelembapan_pct), 2) AS rata_kelembapan
FROM sensor_readings
WHERE waktu_baca BETWEEN '2026-01-01 12:00:00' AND '2026-01-01 12:10:00';

-- Kueri 2: Deteksi peringatan dini baterai lemah (< 2.200 V) di seluruh jaringan
EXPLAIN ANALYZE
SELECT 
    n.zona_id,
    r.node_id,
    COUNT(*) AS jumlah_alert,
    MIN(r.tegangan_v) AS tegangan_terendah
FROM sensor_readings r
JOIN nodes n ON r.node_id = n.node_id
WHERE r.tegangan_v < 2.400
GROUP BY n.zona_id, r.node_id
ORDER BY tegangan_terendah ASC
LIMIT 15;

-- Kueri 3: Agregasi rata-rata suhu dan cahaya per zona pada jam sibuk (13:00 - 14:00)
EXPLAIN ANALYZE
SELECT 
    z.nama_zona,
    COUNT(*) AS jumlah_bacaan,
    ROUND(AVG(r.suhu_c), 2) AS rata_suhu,
    ROUND(MAX(r.cahaya_lux), 1) AS cahaya_maks
FROM sensor_readings r
JOIN nodes n ON r.node_id = n.node_id
JOIN zones z ON n.zona_id = z.zona_id
WHERE r.waktu_baca >= '2026-01-01 13:00:00' 
  AND r.waktu_baca < '2026-01-01 14:00:00'
GROUP BY z.zona_id, z.nama_zona;

-- Kueri 4: Pencarian anomali suhu ekstrem (> 38.00 C) pada rentang sore hari
EXPLAIN ANALYZE
SELECT 
    node_id,
    waktu_baca,
    suhu_c,
    tegangan_v
FROM sensor_readings
WHERE waktu_baca BETWEEN '2026-01-01 14:00:00' AND '2026-01-01 16:00:00'
  AND suhu_c > 38.00
ORDER BY suhu_c DESC
LIMIT 20;

-- Kueri 5: Mengambil 10 bacaan terakhir untuk satu node spesifik (Memanfaatkan Clustered PK)
EXPLAIN ANALYZE
SELECT 
    waktu_baca,
    suhu_c,
    kelembapan_pct,
    cahaya_lux,
    tegangan_v
FROM sensor_readings
WHERE node_id = 105
ORDER BY waktu_baca DESC
LIMIT 10;

-- Q6: Agregasi per Node per Jam (Memanfaatkan Clustered Primary Key)
EXPLAIN ANALYZE
SELECT
    node_id,
    DATE_FORMAT(waktu_baca, '%Y-%m-%d %H:00:00') AS jam,
    ROUND(AVG(suhu_c), 2) AS rerata_suhu,
    ROUND(MIN(suhu_c), 2) AS min_suhu,
    ROUND(MAX(suhu_c), 2) AS max_suhu,
    ROUND(AVG(kelembapan_pct), 2) AS rerata_kelembapan,
    COUNT(*) AS jumlah_sampel
FROM sensor_readings
WHERE node_id = 105
  AND waktu_baca >= '2026-01-01 12:00:00'
  AND waktu_baca <  '2026-01-01 13:00:00'
GROUP BY node_id, jam;