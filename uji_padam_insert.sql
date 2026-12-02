USE edge_gateway_db;

-- 1. Pastikan parameter durability penuh aktif (WAL & Doublewrite Buffer)
SHOW VARIABLES WHERE Variable_name IN ('innodb_flush_log_at_trx_commit', 'innodb_doublewrite');

-- 2. Catat jumlah baris awal sebelum simulasi mati listrik
SELECT COUNT(*) AS jumlah_awal FROM sensor_readings;

-- 3. Transaksi A: Sudah COMMIT (Wajib tetap utuh 100% setelah recovery)
START TRANSACTION;
INSERT INTO sensor_readings (node_id, waktu_baca, suhu_c, kelembapan_pct, cahaya_lux, tegangan_v)
VALUES (1, '2026-01-02 00:00:01', 26.50, 55.00, 320.0, 3.120);
COMMIT;

-- 4. Transaksi B: Menggantung / Uncommitted (Wajib otomatis di-rollback saat recovery)
START TRANSACTION;
INSERT INTO sensor_readings (node_id, waktu_baca, suhu_c, kelembapan_pct, cahaya_lux, tegangan_v)
VALUES (1, '2026-01-02 00:00:02', 29.90, 60.00, 350.0, 3.100);
INSERT INTO sensor_readings (node_id, waktu_baca, suhu_c, kelembapan_pct, cahaya_lux, tegangan_v)
VALUES (1, '2026-01-02 00:00:03', 30.10, 61.00, 360.0, 3.090);

-- 5. Tahan koneksi selama 60 detik agar proses mysqld.exe terputus tepat di tengah transaksi
SELECT SLEEP(60);