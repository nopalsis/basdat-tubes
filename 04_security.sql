USE edge_gateway_db;

-- ============================================================================
-- 1. BERSIHKAN AKUN LAMA (IDEMPOTENT / AMAN DIJALANKAN ULANG)
-- ============================================================================
DROP USER IF EXISTS 'sensor_ingest'@'localhost';
DROP USER IF EXISTS 'dashboard_viewer'@'localhost';
DROP USER IF EXISTS 'gateway_admin'@'localhost';

-- ============================================================================
-- 2. PEMBUATAN AKUN PENGGUNA SESUAI PERAN (LEAST PRIVILEGE)
-- ============================================================================

-- Peran A: Layanan Pengumpul Data Sensor (Hanya boleh INSERT bacaan baru & cek node_id)
CREATE USER 'sensor_ingest'@'localhost' IDENTIFIED BY 'Ingest#Edge2026!';
GRANT INSERT ON edge_gateway_db.sensor_readings TO 'sensor_ingest'@'localhost';
GRANT SELECT (node_id) ON edge_gateway_db.nodes TO 'sensor_ingest'@'localhost';

-- Peran B: Operator Dasbor Pemantauan (Hanya baca lewat View terbatas, tanpa koordinat fisik)
CREATE OR REPLACE VIEW v_monitoring_publik AS
SELECT 
    z.nama_zona,
    n.node_id,
    r.waktu_baca,
    r.suhu_c,
    r.kelembapan_pct,
    r.cahaya_lux,
    r.tegangan_v
FROM sensor_readings r FORCE INDEX (idx_waktu_suhu)
JOIN nodes n ON r.node_id = n.node_id
JOIN zones z ON n.zona_id = z.zona_id
WHERE r.waktu_baca >= '2026-01-01 23:50:00';

CREATE USER 'dashboard_viewer'@'localhost' IDENTIFIED BY 'Viewer#Edge2026!';
GRANT SELECT ON edge_gateway_db.v_monitoring_publik TO 'dashboard_viewer'@'localhost';
GRANT SELECT ON edge_gateway_db.zones TO 'dashboard_viewer'@'localhost';

-- Peran C: Administrator Pemeliharaan Gateway (Kelola indeks, retensi data, & struktur)
CREATE USER 'gateway_admin'@'localhost' IDENTIFIED BY 'Admin#Edge2026!';
GRANT ALL PRIVILEGES ON edge_gateway_db.* TO 'gateway_admin'@'localhost';

FLUSH PRIVILEGES;

-- ============================================================================
-- 3. VERIFIKASI MATRIKS HAK AKSES
-- ============================================================================
SHOW GRANTS FOR 'sensor_ingest'@'localhost';
SHOW GRANTS FOR 'dashboard_viewer'@'localhost';
SHOW GRANTS FOR 'gateway_admin'@'localhost';