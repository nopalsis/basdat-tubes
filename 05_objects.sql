USE edge_gateway_db;

-- ============================================================================
-- 1. VIEW: RINGKASAN TELEMETRI PER ZONA (JAM PEMANTAUAN TERAKHIR)
-- ============================================================================
CREATE OR REPLACE VIEW v_ringkasan_zona AS
SELECT 
    z.zona_id,
    z.nama_zona,
    COUNT(DISTINCT n.node_id) AS jumlah_node_aktif,
    COUNT(r.waktu_baca) AS total_bacaan,
    ROUND(AVG(r.suhu_c), 2) AS rata_suhu_c,
    ROUND(AVG(r.kelembapan_pct), 2) AS rata_kelembapan_pct,
    ROUND(MAX(r.cahaya_lux), 1) AS cahaya_maks_lux,
    ROUND(MIN(r.tegangan_v), 3) AS tegangan_min_v
FROM sensor_readings r FORCE INDEX (idx_waktu_suhu)
JOIN nodes n ON r.node_id = n.node_id
JOIN zones z ON n.zona_id = z.zona_id
WHERE r.waktu_baca >= '2026-01-01 23:00:00'
GROUP BY z.zona_id, z.nama_zona;

-- Berikan hak baca View ini kepada operator dasbor
GRANT SELECT ON edge_gateway_db.v_ringkasan_zona TO 'dashboard_viewer'@'localhost';
FLUSH PRIVILEGES;


-- ============================================================================
-- 2. TRIGGER: VALIDASI ANOMALI SENSOR SEBELUM PENYIMPANAN KE SSD
-- ============================================================================
DROP TRIGGER IF EXISTS trg_validasi_sensor_before_insert;

DELIMITER //
CREATE TRIGGER trg_validasi_sensor_before_insert
BEFORE INSERT ON sensor_readings
FOR EACH ROW
BEGIN
    IF NEW.suhu_c < -10.00 OR NEW.suhu_c > 85.00 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'DITOLAK: Nilai suhu sensor di luar rentang operasional (-10 C s.d. 85 C).';
    END IF;

    IF NEW.kelembapan_pct < 0.00 OR NEW.kelembapan_pct > 100.00 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'DITOLAK: Nilai kelembapan harus berada di antara 0% hingga 100%.';
    END IF;

    IF NEW.tegangan_v < 1.500 OR NEW.tegangan_v > 5.500 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'DITOLAK: Tegangan baterai node tidak valid atau rusak (< 1.500 V).';
    END IF;
END //
DELIMITER ;


-- ============================================================================
-- 3. STORED PROCEDURE: RETENSI DATA ROLLING WINDOW (MITIGASI SSD 64 GB)
-- ============================================================================
DROP PROCEDURE IF EXISTS sp_bersihkan_data_lama;

DELIMITER //
CREATE PROCEDURE sp_bersihkan_data_lama(
    IN p_batas_waktu DATETIME,
    IN p_ukuran_batch INT
)
BEGIN
    DECLARE v_terhapus INT DEFAULT 1;
    DECLARE v_total_terhapus INT DEFAULT 0;

    -- Hapus secara bertahap per batch agar tidak mengunci tabel & tidak memenuhi redo log
    WHILE v_terhapus > 0 DO
        DELETE FROM sensor_readings
        WHERE waktu_baca < p_batas_waktu
        LIMIT p_ukuran_batch;

        SET v_terhapus = ROW_COUNT();
        SET v_total_terhapus = v_total_terhapus + v_terhapus;
    END WHILE;

    SELECT 
        p_batas_waktu AS batas_retensi,
        v_total_terhapus AS total_baris_dibersihkan,
        'Pembersihan rolling window selesai' AS status_operasi;
END //
DELIMITER ;


-- ============================================================================
-- 4. PENGUJIAN FUNGSIONAL OBJEK BASIS DATA
-- ============================================================================

-- Uji A: Menampilkan hasil agregasi dari View v_ringkasan_zona
SELECT * FROM v_ringkasan_zona;

-- Uji B: Uji positif Trigger dengan data telemetri normal (harus berhasil)
INSERT INTO sensor_readings (node_id, waktu_baca, suhu_c, kelembapan_pct, cahaya_lux, tegangan_v)
VALUES (1, '2026-01-02 00:00:01', 26.50, 62.40, 320.5, 3.120);

-- Hapus kembali baris uji coba agar dataset 17.280.000 baris tetap presisi
DELETE FROM sensor_readings WHERE node_id = 1 AND waktu_baca = '2026-01-02 00:00:01';

-- Uji C: Simulasi Stored Procedure dengan batas waktu sebelum dataset (0 baris terhapus,
-- menjaga dataset 17,28 juta baris tetap utuh sekaligus membuktikan prosedur berjalan)
CALL sp_bersihkan_data_lama('2026-01-01 00:00:00', 10000);