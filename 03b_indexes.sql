USE edge_gateway_db;

-- 1. Indeks Komposit Waktu & Suhu (Covering Index untuk Kueri 1, 3, dan 4)
CREATE INDEX idx_waktu_suhu ON sensor_readings (waktu_baca, suhu_c);

-- 2. Indeks Komposit Tegangan & Node (Covering Index untuk Kueri 2 / alert baterai)
CREATE INDEX idx_tegangan_node ON sensor_readings (tegangan_v, node_id);

-- Perbarui statistik optimizer & cek tambahan ukuran indeks di SSD
ANALYZE TABLE sensor_readings;

SELECT 
    table_name,
    ROUND(data_length / (1024 * 1024), 2) AS data_mb,
    ROUND(index_length / (1024 * 1024), 2) AS index_mb_baru,
    ROUND((data_length + index_length) / (1024 * 1024), 2) AS total_mb_baru
FROM information_schema.TABLES
WHERE table_schema = 'edge_gateway_db' AND table_name = 'sensor_readings';

-- Uji Ulang Kueri 1 (Sekarang memakai Index Range Scan pada idx_waktu_suhu)
EXPLAIN ANALYZE
SELECT 
    COUNT(*) AS total_sampel,
    ROUND(AVG(suhu_c), 2) AS rata_suhu,
    ROUND(AVG(kelembapan_pct), 2) AS rata_kelembapan
FROM sensor_readings
WHERE waktu_baca BETWEEN '2026-01-01 12:00:00' AND '2026-01-01 12:10:00';

-- Uji Ulang Kueri 2 (Sekarang memakai Index Range Scan murni tanpa menyentuh tabel utama)
EXPLAIN ANALYZE
SELECT 
    n.zona_id,
    r.node_id,
    COUNT(*) AS jumlah_alert,
    MIN(r.tegangan_v) AS tegangan_terendah
FROM sensor_readings r
JOIN nodes n ON r.node_id = n.node_id
WHERE r.tegangan_v < 2.200
GROUP BY n.zona_id, r.node_id
ORDER BY tegangan_terendah ASC
LIMIT 15;

-- Uji Ulang Kueri 4 (Filtering waktu_baca + suhu_c langsung lewat indeks)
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