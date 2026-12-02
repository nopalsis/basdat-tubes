USE edge_gateway_db;

-- 1. Verifikasi integritas tabel setelah InnoDB Crash Recovery
CHECK TABLE sensor_readings;

-- 2. Cek total baris (Harus bertambah 1 saja dari Transaksi A, bukan 3)
SELECT COUNT(*) AS jumlah_setelah_recovery FROM sensor_readings;

-- 3. Tampilkan data uji tanggal 2026-01-02 (Hanya 00:00:01 yang boleh bertahan; 00:00:02 & 00:00:03 wajib ter-rollback)
SELECT node_id, waktu_baca, suhu_c, kelembapan_pct, cahaya_lux, tegangan_v
FROM sensor_readings
WHERE waktu_baca >= '2026-01-02 00:00:00';

-- 4. Bersihkan 1 baris data uji agar dataset utama kembali tepat 17.280.000 baris
DELETE FROM sensor_readings WHERE waktu_baca >= '2026-01-02 00:00:00';

-- 5. Pastikan jumlah baris akhir kembali presisi 17.280.000
SELECT COUNT(*) AS jumlah_akhir_bersih FROM sensor_readings;