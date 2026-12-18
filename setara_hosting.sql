-- =====================================================
-- SETARA v2 - database lengkap untuk XAMPP (MariaDB/MySQL)
-- v2: keluhan pasien, banyak faskes/dokter (Badge Bintang), resep dokter->apoteker, sidik jari
-- Cara pakai: phpMyAdmin > Import, atau
--   C:\xampp\mysql\bin\mysql -u root < setara_database.sql
-- Semua akun demo memakai PIN 123456
-- =====================================================
SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS webauthn_credential, audit_log, otp_codes, langganan, pembayaran, stok_obat, jadwal_obat, resep_item, resep,
  riwayat_berobat, pesan_chat, konsultasi, antrean, booking, jadwal_praktik, staf_faskes, izin_akses,
  care_password, profil_kebutuhan, pasien, faskes, users;

CREATE TABLE users (
  id_user       INT AUTO_INCREMENT PRIMARY KEY,
  nama_lengkap  VARCHAR(100) NOT NULL,
  no_hp         VARCHAR(20)  NOT NULL UNIQUE,
  email         VARCHAR(100) NULL,
  pin_hash      VARCHAR(255) NOT NULL,
  role          ENUM('pasien','keluarga','faskes') NOT NULL,
  status_akun   ENUM('aktif','nonaktif') NOT NULL DEFAULT 'aktif',
  dibuat_pada   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE faskes (
  id_faskes          INT AUTO_INCREMENT PRIMARY KEY,
  nama_faskes        VARCHAR(100) NOT NULL,
  jenis_faskes       ENUM('klinik','rumah_sakit','puskesmas','apotek','praktik_mandiri') NOT NULL,
  kota               VARCHAR(50)  NOT NULL,
  alamat             VARCHAR(200) NOT NULL,
  akses_kursi_roda   TINYINT(1) NOT NULL DEFAULT 0,
  toilet_aksesibel   TINYINT(1) NOT NULL DEFAULT 0,
  parkir_aksesibel   TINYINT(1) NOT NULL DEFAULT 0,
  komunikasi_tertulis TINYINT(1) NOT NULL DEFAULT 0,
  status_verifikasi  ENUM('menunggu','terverifikasi','ditolak') NOT NULL DEFAULT 'menunggu'
) ENGINE=InnoDB;

CREATE TABLE pasien (
  id_pasien      INT AUTO_INCREMENT PRIMARY KEY,
  id_user        INT NOT NULL UNIQUE,
  nik            VARCHAR(16) NULL,
  no_bpjs        VARCHAR(20) NULL,
  tanggal_lahir  DATE NULL,
  kontak_darurat VARCHAR(20) NULL,
  FOREIGN KEY (id_user) REFERENCES users(id_user) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE profil_kebutuhan (
  id_profil       INT AUTO_INCREMENT PRIMARY KEY,
  id_pasien       INT NOT NULL UNIQUE,
  jenis_kebutuhan VARCHAR(120) NOT NULL DEFAULT '',   -- csv: tuli,netra,kursi_roda,wicara,autisme,lansia
  cara_komunikasi VARCHAR(150) NULL,
  ukuran_teks     ENUM('normal','besar','sangat-besar') NOT NULL DEFAULT 'normal',
  mode_kontras    TINYINT(1) NOT NULL DEFAULT 0,
  bantuan_suara   TINYINT(1) NOT NULL DEFAULT 0,
  izin_bagi_faskes TINYINT(1) NOT NULL DEFAULT 1,
  izin_ingatkan_keluarga TINYINT(1) NOT NULL DEFAULT 1,
  izin_lokasi     TINYINT(1) NOT NULL DEFAULT 0,
  catatan         TEXT NULL,
  FOREIGN KEY (id_pasien) REFERENCES pasien(id_pasien) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE care_password (
  id_care      INT AUTO_INCREMENT PRIMARY KEY,
  id_pasien    INT NOT NULL,
  kode_hash    VARCHAR(255) NOT NULL,
  kode_tampil  VARCHAR(12)  NOT NULL,        -- hanya untuk ditampilkan ke pasien (usulan: hapus setelah dipakai)
  lingkup      VARCHAR(100) NOT NULL DEFAULT 'jadwal,antrean',
  berlaku_sampai DATETIME NOT NULL,
  status       ENUM('aktif','dicabut','dipakai') NOT NULL DEFAULT 'aktif',
  dibuat_pada  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (id_pasien) REFERENCES pasien(id_pasien) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE izin_akses (
  id_izin    INT AUTO_INCREMENT PRIMARY KEY,
  id_pasien  INT NOT NULL,
  id_user    INT NULL,                       -- keluarga
  id_faskes  INT NULL,                       -- faskes
  hubungan   VARCHAR(50) NULL,
  lingkup    VARCHAR(100) NOT NULL DEFAULT 'jadwal,antrean',
  status     ENUM('menunggu','disetujui','ditolak','dicabut') NOT NULL DEFAULT 'menunggu',
  disetujui_pada DATETIME NULL,
  FOREIGN KEY (id_pasien) REFERENCES pasien(id_pasien) ON DELETE CASCADE,
  FOREIGN KEY (id_user)   REFERENCES users(id_user) ON DELETE CASCADE,
  FOREIGN KEY (id_faskes) REFERENCES faskes(id_faskes) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE staf_faskes (
  id_staf   INT AUTO_INCREMENT PRIMARY KEY,
  id_user   INT NOT NULL UNIQUE,
  id_faskes INT NOT NULL,
  fungsi    ENUM('dokter','apoteker','admin') NOT NULL,
  spesialisasi VARCHAR(60) NULL,
  kode_dokter CHAR(5) NULL,
  no_str_sip VARCHAR(50) NULL,
  status_verifikasi ENUM('menunggu','terverifikasi','ditolak') NOT NULL DEFAULT 'menunggu',
  FOREIGN KEY (id_user)   REFERENCES users(id_user) ON DELETE CASCADE,
  FOREIGN KEY (id_faskes) REFERENCES faskes(id_faskes) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE jadwal_praktik (
  id_jadwal   INT AUTO_INCREMENT PRIMARY KEY,
  id_staf     INT NOT NULL,
  hari        TINYINT NOT NULL,              -- 1=Senin ... 7=Minggu
  jam_mulai   TIME NOT NULL,
  jam_selesai TIME NOT NULL,
  jenis_layanan ENUM('kunjungan','chat') NOT NULL,
  durasi_slot INT NOT NULL DEFAULT 20,
  tarif       INT NOT NULL DEFAULT 0,
  FOREIGN KEY (id_staf) REFERENCES staf_faskes(id_staf) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE booking (
  id_booking   INT AUTO_INCREMENT PRIMARY KEY,
  kode_booking VARCHAR(20) NOT NULL UNIQUE,
  id_pasien    INT NOT NULL,
  id_staf      INT NOT NULL,
  id_faskes    INT NOT NULL,
  tanggal      DATE NOT NULL,
  jam_mulai    TIME NOT NULL,
  jenis_layanan ENUM('kunjungan','chat') NOT NULL,
  keluhan      VARCHAR(500) NULL,
  status       ENUM('menunggu_bayar','dikonfirmasi','selesai','batal') NOT NULL DEFAULT 'dikonfirmasi',
  dibuat_pada  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_slot (id_staf, tanggal, jam_mulai, jenis_layanan),   -- cegah booking ganda
  FOREIGN KEY (id_pasien) REFERENCES pasien(id_pasien),
  FOREIGN KEY (id_staf)   REFERENCES staf_faskes(id_staf),
  FOREIGN KEY (id_faskes) REFERENCES faskes(id_faskes)
) ENGINE=InnoDB;

CREATE TABLE antrean (
  id_antrean    INT AUTO_INCREMENT PRIMARY KEY,
  id_booking    INT NOT NULL UNIQUE,
  id_faskes     INT NOT NULL,
  tanggal       DATE NOT NULL,
  nomor_antrean VARCHAR(10) NOT NULL,
  status        ENUM('menunggu','dipanggil','selesai','tidak_hadir') NOT NULL DEFAULT 'menunggu',
  waktu_panggil DATETIME NULL,
  mode_notifikasi VARCHAR(30) NOT NULL DEFAULT 'getar,kedip,teks',
  FOREIGN KEY (id_booking) REFERENCES booking(id_booking) ON DELETE CASCADE,
  FOREIGN KEY (id_faskes)  REFERENCES faskes(id_faskes)
) ENGINE=InnoDB;

CREATE TABLE konsultasi (
  id_konsultasi INT AUTO_INCREMENT PRIMARY KEY,
  id_booking    INT NOT NULL UNIQUE,
  kode_konsultasi VARCHAR(20) NOT NULL UNIQUE,
  status        ENUM('terjadwal','menunggu','berlangsung','selesai') NOT NULL DEFAULT 'terjadwal',
  dimulai_pada  DATETIME NULL,
  selesai_pada  DATETIME NULL,
  FOREIGN KEY (id_booking) REFERENCES booking(id_booking) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE pesan_chat (
  id_pesan      INT AUTO_INCREMENT PRIMARY KEY,
  id_konsultasi INT NOT NULL,
  id_user       INT NOT NULL,
  isi_pesan     VARCHAR(2000) NOT NULL,
  waktu_kirim   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (id_konsultasi) REFERENCES konsultasi(id_konsultasi) ON DELETE CASCADE,
  FOREIGN KEY (id_user) REFERENCES users(id_user)
) ENGINE=InnoDB;

CREATE TABLE riwayat_berobat (
  id_riwayat INT AUTO_INCREMENT PRIMARY KEY,
  id_pasien  INT NOT NULL,
  id_staf    INT NOT NULL,                  -- dokter
  id_faskes  INT NOT NULL,
  tanggal    DATE NOT NULL,
  keluhan    VARCHAR(255) NULL,
  diagnosis_ringkas VARCHAR(255) NULL,
  ringkasan  TEXT NULL,
  jenis      ENUM('online','offline') NOT NULL DEFAULT 'offline',
  FOREIGN KEY (id_pasien) REFERENCES pasien(id_pasien) ON DELETE CASCADE,
  FOREIGN KEY (id_staf)   REFERENCES staf_faskes(id_staf),
  FOREIGN KEY (id_faskes) REFERENCES faskes(id_faskes)
) ENGINE=InnoDB;

CREATE TABLE resep (
  id_resep    INT AUTO_INCREMENT PRIMARY KEY,
  id_riwayat  INT NOT NULL,
  id_pasien   INT NOT NULL,
  id_staf     INT NOT NULL,                 -- apoteker/dokter penerbit
  status      ENUM('baru','disiapkan','siap_diambil','diambil') NOT NULL DEFAULT 'baru',
  dibuat_pada DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (id_riwayat) REFERENCES riwayat_berobat(id_riwayat) ON DELETE CASCADE,
  FOREIGN KEY (id_pasien)  REFERENCES pasien(id_pasien) ON DELETE CASCADE,
  FOREIGN KEY (id_staf)    REFERENCES staf_faskes(id_staf)
) ENGINE=InnoDB;

CREATE TABLE resep_item (
  id_item   INT AUTO_INCREMENT PRIMARY KEY,
  id_resep  INT NOT NULL,
  nama_obat VARCHAR(100) NOT NULL,
  dosis     VARCHAR(60)  NOT NULL,
  aturan    VARCHAR(100) NULL,              -- mis. 3x sehari sesudah makan
  jumlah    INT NOT NULL DEFAULT 1,
  FOREIGN KEY (id_resep) REFERENCES resep(id_resep) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE jadwal_obat (
  id_jadwal_obat INT AUTO_INCREMENT PRIMARY KEY,
  id_pasien   INT NOT NULL,
  id_item     INT NULL,
  nama_obat   VARCHAR(100) NOT NULL,
  waktu       DATETIME NOT NULL,
  status      ENUM('belum','sudah','terlewat') NOT NULL DEFAULT 'belum',
  diingatkan_keluarga TINYINT(1) NOT NULL DEFAULT 0,   -- diaktifkan keluarga (SETARA Plus)
  FOREIGN KEY (id_pasien) REFERENCES pasien(id_pasien) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE stok_obat (
  id_stok   INT AUTO_INCREMENT PRIMARY KEY,
  id_faskes INT NOT NULL,
  nama_obat VARCHAR(100) NOT NULL,
  jumlah    INT NOT NULL DEFAULT 0,
  batas_minimum INT NOT NULL DEFAULT 10,
  satuan    VARCHAR(20) NOT NULL DEFAULT 'tablet',
  FOREIGN KEY (id_faskes) REFERENCES faskes(id_faskes) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE pembayaran (
  id_pembayaran INT AUTO_INCREMENT PRIMARY KEY,
  id_user       INT NOT NULL,
  jenis         ENUM('konsultasi','plus_bulanan','faskes_tahunan') NOT NULL,
  id_booking    INT NULL,
  id_langganan  INT NULL,
  jumlah        INT NOT NULL,
  metode        VARCHAR(30) NOT NULL DEFAULT 'simulasi',   -- simulasi/qris/transfer
  status        ENUM('menunggu','berhasil','gagal') NOT NULL DEFAULT 'menunggu',
  waktu_bayar   DATETIME NULL,
  FOREIGN KEY (id_user) REFERENCES users(id_user)
) ENGINE=InnoDB;

CREATE TABLE langganan (
  id_langganan INT AUTO_INCREMENT PRIMARY KEY,
  id_user      INT NULL,                    -- keluarga
  id_faskes    INT NULL,                    -- faskes
  paket        ENUM('plus_bulanan','faskes_tahunan') NOT NULL,
  harga        INT NOT NULL,
  tanggal_mulai DATE NOT NULL,
  tanggal_berakhir DATE NOT NULL,
  status       ENUM('aktif','berakhir','batal') NOT NULL DEFAULT 'aktif',
  FOREIGN KEY (id_user)   REFERENCES users(id_user),
  FOREIGN KEY (id_faskes) REFERENCES faskes(id_faskes)
) ENGINE=InnoDB;

CREATE TABLE otp_codes (
  id_otp    INT AUTO_INCREMENT PRIMARY KEY,
  no_hp     VARCHAR(20) NOT NULL,
  kode      CHAR(6) NOT NULL,
  tujuan    ENUM('daftar','lupa_pin') NOT NULL,
  berlaku_sampai DATETIME NOT NULL,
  dipakai   TINYINT(1) NOT NULL DEFAULT 0
) ENGINE=InnoDB;

CREATE TABLE audit_log (
  id_log    INT AUTO_INCREMENT PRIMARY KEY,
  id_user   INT NULL,
  aksi      VARCHAR(100) NOT NULL,
  objek     VARCHAR(100) NULL,
  waktu     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  alamat_ip VARCHAR(45) NULL
) ENGINE=InnoDB;

SET FOREIGN_KEY_CHECKS = 1;

-- ================= DATA CONTOH (PIN semua akun: 123456) =================
SET @pin = '$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm';

INSERT INTO faskes (nama_faskes, jenis_faskes, kota, alamat, akses_kursi_roda, toilet_aksesibel, parkir_aksesibel, komunikasi_tertulis, status_verifikasi) VALUES
('Klinik Sehat Sentosa','klinik','Tangerang Selatan','Jl. Pahlawan No. 10, Pamulang',1,1,1,1,'terverifikasi'),
('Puskesmas Pamulang','puskesmas','Tangerang Selatan','Jl. Siliwangi No. 25, Pamulang',1,0,1,0,'terverifikasi'),
('RSUD Ciputat Sehat','rumah_sakit','Tangerang Selatan','Jl. Dewi Sartika No. 1, Ciputat',1,1,1,1,'terverifikasi'),
('Klinik Harapan Inklusif','klinik','Jakarta Selatan','Jl. Fatmawati No. 42, Cilandak',1,1,0,1,'terverifikasi'),
('Klinik Pratama Bina Lansia','klinik','Depok','Jl. Margonda Raya No. 88, Beji',0,1,1,1,'terverifikasi'),
('Klinik Umum Mandiri','klinik','Bekasi','Jl. Ahmad Yani No. 5, Bekasi',1,0,0,0,'terverifikasi');

INSERT INTO users (nama_lengkap,no_hp,pin_hash,role) VALUES
('Siti Rahma','081200000001',@pin,'pasien'),
('Pak Hasan','081200000002',@pin,'pasien'),
('Dewi Lestari','081200000003',@pin,'keluarga'),
('dr. Andi Pratama, Sp.PD','081200000004',@pin,'faskes'),
('Maya Sari, S.Farm','081200000005',@pin,'faskes'),
('Admin Klinik Sehat','081200000006',@pin,'faskes'),
('dr. Rina Wijaya, Sp.THT-KL','081200000010',@pin,'faskes'),
('dr. Bagus Santoso','081200000011',@pin,'faskes'),
('dr. Larasati Putri','081200000012',@pin,'faskes'),
('dr. Hendra Kusuma, Sp.S','081200000013',@pin,'faskes'),
('dr. Nadia Permata, Sp.KFR','081200000014',@pin,'faskes'),
('dr. Yusuf Maulana','081200000015',@pin,'faskes'),
('dr. Ratna Sari, Sp.PD-KGer','081200000016',@pin,'faskes');

INSERT INTO pasien (id_user,nik,no_bpjs,tanggal_lahir,kontak_darurat) VALUES
(1,'3674010101900001','0001234567890','1990-01-01','081200000003'),
(2,'3674010101530002','0001234567891','1953-05-12','081200000003');

INSERT INTO profil_kebutuhan (id_pasien,jenis_kebutuhan,cara_komunikasi,ukuran_teks,mode_kontras,bantuan_suara) VALUES
(1,'kursi_roda,wicara','Tulis di chat, bicara pelan','besar',0,0),
(2,'netra,lansia','Bicara jelas, bantuan suara','sangat-besar',1,1);

INSERT INTO staf_faskes (id_user,id_faskes,fungsi,spesialisasi,kode_dokter,no_str_sip,status_verifikasi) VALUES
(4,1,'dokter','Penyakit Dalam','D0001','STR-1234567','terverifikasi'),
(5,1,'apoteker',NULL,NULL,'SIPA-7654321','terverifikasi'),
(6,1,'admin',NULL,NULL,NULL,'terverifikasi'),
(7,1,'dokter','THT & Gangguan Dengar','D0002','STR-2201945','terverifikasi'),
(8,1,'dokter','Dokter Umum','D0003','STR-2208814','terverifikasi'),
(9,2,'dokter','Dokter Umum','D0004','STR-3304112','terverifikasi'),
(10,3,'dokter','Saraf','D0005','STR-4407621','terverifikasi'),
(11,3,'dokter','Rehabilitasi Medik','D0006','STR-4409930','terverifikasi'),
(12,4,'dokter','Dokter Umum','D0007','STR-5501288','terverifikasi'),
(13,5,'dokter','Geriatri / Lansia','D0008','STR-6603491','terverifikasi');

INSERT INTO jadwal_praktik (id_staf,hari,jam_mulai,jam_selesai,jenis_layanan,durasi_slot,tarif) VALUES
(1,1,'09:00','12:00','kunjungan',20,0),(1,2,'09:00','12:00','kunjungan',20,0),(1,3,'09:00','12:00','kunjungan',20,0),
(1,4,'09:00','12:00','kunjungan',20,0),(1,5,'09:00','12:00','kunjungan',20,0),(1,6,'09:00','12:00','kunjungan',20,0),
(1,1,'19:00','21:00','chat',20,25000),(1,2,'19:00','21:00','chat',20,25000),(1,3,'19:00','21:00','chat',20,25000),
(1,4,'19:00','21:00','chat',20,25000),(1,5,'19:00','21:00','chat',20,25000),(1,6,'19:00','21:00','chat',20,25000),(1,7,'19:00','21:00','chat',20,25000),
(4,1,'08:00','12:00','kunjungan',20,0),(4,2,'08:00','12:00','kunjungan',20,0),(4,3,'08:00','12:00','kunjungan',20,0),(4,4,'08:00','12:00','kunjungan',20,0),(4,5,'08:00','12:00','kunjungan',20,0),
(4,1,'16:00','20:00','chat',20,30000),(4,3,'16:00','20:00','chat',20,30000),(4,5,'16:00','20:00','chat',20,30000),(4,6,'16:00','20:00','chat',20,30000),
(5,1,'08:00','14:00','kunjungan',20,0),(5,2,'08:00','14:00','kunjungan',20,0),(5,3,'08:00','14:00','kunjungan',20,0),(5,4,'08:00','14:00','kunjungan',20,0),(5,5,'08:00','14:00','kunjungan',20,0),
(5,1,'15:00','21:00','chat',20,20000),(5,2,'15:00','21:00','chat',20,20000),(5,4,'15:00','21:00','chat',20,20000),(5,6,'15:00','21:00','chat',20,20000),(5,7,'15:00','21:00','chat',20,20000),
(6,1,'08:00','13:00','kunjungan',20,0),(6,3,'08:00','13:00','kunjungan',20,0),(6,5,'08:00','13:00','kunjungan',20,0),
(6,2,'18:00','21:00','chat',20,15000),(6,4,'18:00','21:00','chat',20,15000),(6,6,'18:00','21:00','chat',20,15000),
(7,1,'09:00','14:00','kunjungan',20,0),(7,2,'09:00','14:00','kunjungan',20,0),(7,4,'09:00','14:00','kunjungan',20,0),
(7,1,'17:00','21:00','chat',20,35000),(7,3,'17:00','21:00','chat',20,35000),(7,5,'17:00','21:00','chat',20,35000),
(8,2,'09:00','13:00','kunjungan',20,0),(8,4,'09:00','13:00','kunjungan',20,0),(8,6,'09:00','13:00','kunjungan',20,0),
(8,2,'18:00','21:00','chat',20,35000),(8,5,'18:00','21:00','chat',20,35000),(8,7,'18:00','21:00','chat',20,35000),
(9,1,'08:00','15:00','kunjungan',20,0),(9,3,'08:00','15:00','kunjungan',20,0),(9,5,'08:00','15:00','kunjungan',20,0),
(9,1,'17:00','21:00','chat',20,25000),(9,3,'17:00','21:00','chat',20,25000),(9,5,'17:00','21:00','chat',20,25000),
(10,2,'09:00','14:00','kunjungan',20,0),(10,4,'09:00','14:00','kunjungan',20,0),(10,6,'09:00','14:00','kunjungan',20,0),
(10,1,'16:00','20:00','chat',20,30000),(10,4,'16:00','20:00','chat',20,30000),(10,6,'16:00','20:00','chat',20,30000);

INSERT INTO langganan (id_user,id_faskes,paket,harga,tanggal_mulai,tanggal_berakhir,status) VALUES
(3,NULL,'plus_bulanan',29000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 MONTH),'aktif'),
(NULL,1,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif'),
(NULL,2,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif'),
(NULL,3,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif'),
(NULL,4,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif'),
(NULL,5,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif');

INSERT INTO izin_akses (id_pasien,id_user,hubungan,lingkup,status,disetujui_pada) VALUES
(2,3,'Anak','jadwal,antrean,obat,riwayat,laporan','disetujui',NOW());

INSERT INTO riwayat_berobat (id_pasien,id_staf,id_faskes,tanggal,keluhan,diagnosis_ringkas,ringkasan,jenis) VALUES
(2,1,1,DATE_SUB(CURDATE(), INTERVAL 7 DAY),'Tekanan darah tinggi','Hipertensi ringan','Kontrol rutin, tekanan 140/90, lanjutkan obat.','offline');
INSERT INTO resep (id_riwayat,id_pasien,id_staf,status) VALUES (1,2,2,'diambil');
INSERT INTO resep_item (id_resep,nama_obat,dosis,aturan,jumlah) VALUES
(1,'Amlodipine','5 mg','1x sehari pagi',30),(1,'Vitamin B Kompleks','1 tablet','1x sehari sesudah makan',30);
INSERT INTO jadwal_obat (id_pasien,id_item,nama_obat,waktu,status,diingatkan_keluarga) VALUES
(2,1,'Amlodipine 5 mg',CONCAT(CURDATE(),' 07:00:00'),'sudah',1),
(2,2,'Vitamin B Kompleks',CONCAT(CURDATE(),' 12:00:00'),'belum',1),
(2,1,'Amlodipine 5 mg',CONCAT(CURDATE(),' 19:00:00'),'belum',1);

INSERT INTO stok_obat (id_faskes,nama_obat,jumlah,batas_minimum,satuan) VALUES
(1,'Amlodipine 5 mg',120,30,'tablet'),(1,'Paracetamol 500 mg',18,30,'tablet'),
(1,'Vitamin B Kompleks',200,50,'tablet'),(1,'Amoxicillin 500 mg',60,20,'kapsul');

-- ===== PERUBAHAN SKEMA v2 =====
-- 1) Keluhan pasien diisi saat booking (dibaca dokter)
ALTER TABLE `booking` ADD COLUMN IF NOT EXISTS `keluhan` VARCHAR(500) NULL AFTER `jenis_layanan`;

-- 2) Riwayat berobat ditautkan ke booking (agar tahu kunjungan mana yang sudah diisi riwayatnya)
ALTER TABLE `riwayat_berobat` ADD COLUMN IF NOT EXISTS `id_booking` INT NULL AFTER `id_faskes`;
ALTER TABLE `riwayat_berobat` ADD INDEX IF NOT EXISTS `idx_riwayat_booking` (`id_booking`);

-- 3) Kredensial sidik jari (WebAuthn / Passkey)
CREATE TABLE IF NOT EXISTS `webauthn_credential` (
  `id_cred` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `id_user` INT NOT NULL,
  `credential_id` VARCHAR(400) NOT NULL,
  `public_key` TEXT NOT NULL,
  `algoritma` INT NOT NULL DEFAULT -7,
  `sign_count` INT NOT NULL DEFAULT 0,
  `nama_perangkat` VARCHAR(80) NOT NULL DEFAULT 'Perangkat ini',
  `dibuat_pada` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `terakhir_dipakai` DATETIME NULL,
  UNIQUE KEY `uq_credential` (`credential_id`(191)),
  KEY `id_user` (`id_user`),
  CONSTRAINT `webauthn_credential_ibfk_1` FOREIGN KEY (`id_user`) REFERENCES `users` (`id_user`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ===== DATA CONTOH v2: klinik tambahan, dokter, apoteker, admin =====
-- Semua akun staf memakai PIN 123456. Aman dijalankan berulang (INSERT IGNORE / cek nama).

INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Sehat Sentosa','klinik','Tangerang Selatan','Jl. Pahlawan No. 10, Pamulang',1,1,1,1,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Sehat Sentosa');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Puskesmas Pamulang','puskesmas','Tangerang Selatan','Jl. Siliwangi No. 25, Pamulang',1,0,1,0,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Puskesmas Pamulang');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'RSUD Ciputat Sehat','rumah_sakit','Tangerang Selatan','Jl. Dewi Sartika No. 1, Ciputat',1,1,1,1,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='RSUD Ciputat Sehat');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Pratama Harapan Bunda','klinik','Tangerang Selatan','Jl. Raya Serpong No. 42, Serpong',1,0,0,1,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Pratama Harapan Bunda');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Cahaya Medika','klinik','Tangerang Selatan','Jl. Bintaro Utama Sektor 3 No. 8, Bintaro',1,1,0,0,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Cahaya Medika');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Inklusi Sejahtera BSD','klinik','Tangerang Selatan','Jl. Pahlawan Seribu Blok C2 No. 5, BSD',1,1,1,1,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Inklusi Sejahtera BSD');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Praktik Mandiri dr. Rina Kusuma','praktik_mandiri','Tangerang Selatan','Jl. Ki Hajar Dewantara No. 17, Ciputat',0,0,1,1,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Praktik Mandiri dr. Rina Kusuma');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Harapan Inklusif','klinik','Jakarta Selatan','Jl. Fatmawati No. 42, Cilandak',1,1,0,1,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Harapan Inklusif');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Pratama Bina Lansia','klinik','Depok','Jl. Margonda Raya No. 88, Beji',0,1,1,1,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Pratama Bina Lansia');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Umum Mandiri','klinik','Bekasi','Jl. Ahmad Yani No. 5, Bekasi',1,0,0,0,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Umum Mandiri');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Mitra Keluarga Pondok Aren','klinik','Tangerang Selatan','Jl. Cendrawasih No. 3, Pondok Aren',1,0,1,0,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Mitra Keluarga Pondok Aren');
INSERT INTO `faskes` (`nama_faskes`,`jenis_faskes`,`kota`,`alamat`,`akses_kursi_roda`,`toilet_aksesibel`,`parkir_aksesibel`,`komunikasi_tertulis`,`status_verifikasi`)
SELECT 'Klinik Bina Sehat Cirendeu','klinik','Tangerang Selatan','Jl. Cirendeu Raya No. 21, Cirendeu',0,0,0,0,'terverifikasi' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `faskes` WHERE `nama_faskes`='Klinik Bina Sehat Cirendeu');

-- Fasilitas klinik bawaan dipastikan terverifikasi
UPDATE `faskes` SET `status_verifikasi`='terverifikasi' WHERE `nama_faskes` IN ('Klinik Sehat Sentosa','Puskesmas Pamulang','RSUD Ciputat Sehat');

-- Langganan tahunan (klinik yang bergabung SETARA => Badge Bintang)
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='Klinik Sehat Sentosa'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='Puskesmas Pamulang'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='RSUD Ciputat Sehat'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Harapan Bunda'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='Klinik Cahaya Medika'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='Klinik Inklusi Sejahtera BSD'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='Praktik Mandiri dr. Rina Kusuma'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='Klinik Harapan Inklusif'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');
INSERT INTO `langganan` (`id_user`,`id_faskes`,`paket`,`harga`,`tanggal_mulai`,`tanggal_berakhir`,`status`)
SELECT NULL, f.id_faskes,'faskes_tahunan',299000,CURDATE(),DATE_ADD(CURDATE(), INTERVAL 1 YEAR),'aktif' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Bina Lansia'
AND NOT EXISTS (SELECT 1 FROM `langganan` l WHERE l.id_faskes=f.id_faskes AND l.paket='faskes_tahunan' AND l.status='aktif');

-- Akun staf (PIN 123456)
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Rina Wijaya, Sp.THT-KL','081200000010','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Bagus Santoso','081200000011','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Larasati Putri','081200000012','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Hendra Kusuma, Sp.S','081200000013','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Nadia Permata, Sp.KFR','081200000014','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Yusuf Maulana','081200000015','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Ratna Sari, Sp.PD-KGer','081200000016','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Sari Wulandari','081200000101','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('drg. Bima Prakoso','081200000102','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Dedi Gunawan','081200000111','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Fitri Anggraini','081200000112','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Apt. Rudi Hartono, S.Farm','081200000113','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Admin Puskesmas Pamulang','081200000114','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Agus Salim, Sp.JP','081200000121','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Maya Puspita, Sp.M','081200000122','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Apt. Winda Pratiwi, S.Farm','081200000125','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Admin RSUD Ciputat','081200000126','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Ratna Dewanti, Sp.OG','081200000131','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Reza Firmansyah','081200000132','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Apt. Citra Larasati, S.Farm','081200000133','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Admin Harapan Bunda','081200000134','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Bayu Nugraha, Sp.OT','081200000141','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Intan Permata','081200000142','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Kevin Santoso, Sp.KK','081200000143','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Apt. Dian Marlina, S.Farm','081200000144','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Admin Cahaya Medika','081200000145','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Anisa Rahmawati, Sp.KFR','081200000151','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Galih Pramudito, Sp.S','081200000152','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Tiara Maharani','081200000153','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Apt. Fajar Setiawan, S.Farm','081200000154','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Admin Inklusi Sejahtera','081200000155','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Rina Kusuma','081200000161','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Apt. Eko Prasetyo, S.Farm','081200000162','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Admin Praktik dr. Rina','081200000163','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Gita Safitri','081200000171','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Apt. Hanif Ramadhan, S.Farm','081200000172','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Admin Harapan Inklusif','081200000173','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('dr. Wahyu Hidayat','081200000181','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Apt. Sinta Dewi, S.Farm','081200000182','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');
INSERT IGNORE INTO `users` (`nama_lengkap`,`no_hp`,`pin_hash`,`role`,`status_akun`) VALUES ('Admin Bina Lansia','081200000183','$2y$10$R2Ow7oAlay1jC1yO4.OF3u/TWBq.yFE272MxIomSUOmqn3mp2LCnm','faskes','aktif');

INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','THT & Gangguan Dengar','D0002','STR-2201945','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Sehat Sentosa' WHERE u.no_hp='081200000010'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0003','STR-2208814','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Sehat Sentosa' WHERE u.no_hp='081200000011'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0004','STR-3304112','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Puskesmas Pamulang' WHERE u.no_hp='081200000012'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Saraf','D0005','STR-4407621','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='RSUD Ciputat Sehat' WHERE u.no_hp='081200000013'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Rehabilitasi Medik','D0006','STR-4409930','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='RSUD Ciputat Sehat' WHERE u.no_hp='081200000014'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0007','STR-5501288','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Harapan Inklusif' WHERE u.no_hp='081200000015'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Geriatri / Lansia','D0008','STR-6603491','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Pratama Bina Lansia' WHERE u.no_hp='081200000016'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0101','STR-3674-2020-0045821','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Sehat Sentosa' WHERE u.no_hp='081200000101'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Gigi','D0102','STR-3674-2019-0033417','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Sehat Sentosa' WHERE u.no_hp='081200000102'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0111','STR-3674-2017-0019350','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Puskesmas Pamulang' WHERE u.no_hp='081200000111'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0112','STR-3674-2021-0058102','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Puskesmas Pamulang' WHERE u.no_hp='081200000112'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'apoteker',NULL,NULL,'SIPA-3674-2020-0011','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Puskesmas Pamulang' WHERE u.no_hp='081200000113'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'admin',NULL,NULL,NULL,'terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Puskesmas Pamulang' WHERE u.no_hp='081200000114'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Spesialis Jantung','D0121','STR-3674-2015-0008841','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='RSUD Ciputat Sehat' WHERE u.no_hp='081200000121'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Spesialis Mata','D0122','STR-3674-2016-0012975','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='RSUD Ciputat Sehat' WHERE u.no_hp='081200000122'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'apoteker',NULL,NULL,'SIPA-3674-2019-0007','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='RSUD Ciputat Sehat' WHERE u.no_hp='081200000125'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'admin',NULL,NULL,NULL,'terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='RSUD Ciputat Sehat' WHERE u.no_hp='081200000126'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Spesialis Kandungan','D0131','STR-3674-2017-0021583','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Pratama Harapan Bunda' WHERE u.no_hp='081200000131'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0132','STR-3674-2022-0063310','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Pratama Harapan Bunda' WHERE u.no_hp='081200000132'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'apoteker',NULL,NULL,'SIPA-3674-2021-0024','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Pratama Harapan Bunda' WHERE u.no_hp='081200000133'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'admin',NULL,NULL,NULL,'terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Pratama Harapan Bunda' WHERE u.no_hp='081200000134'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Spesialis Ortopedi','D0141','STR-3674-2016-0015927','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Cahaya Medika' WHERE u.no_hp='081200000141'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0142','STR-3674-2021-0055014','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Cahaya Medika' WHERE u.no_hp='081200000142'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Spesialis Kulit','D0143','STR-3674-2018-0029436','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Cahaya Medika' WHERE u.no_hp='081200000143'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'apoteker',NULL,NULL,'SIPA-3674-2018-0016','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Cahaya Medika' WHERE u.no_hp='081200000144'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'admin',NULL,NULL,NULL,'terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Cahaya Medika' WHERE u.no_hp='081200000145'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Rehabilitasi Medik','D0151','STR-3674-2017-0020116','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Inklusi Sejahtera BSD' WHERE u.no_hp='081200000151'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Spesialis Saraf','D0152','STR-3674-2016-0013802','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Inklusi Sejahtera BSD' WHERE u.no_hp='081200000152'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0153','STR-3674-2022-0066471','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Inklusi Sejahtera BSD' WHERE u.no_hp='081200000153'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'apoteker',NULL,NULL,'SIPA-3674-2022-0031','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Inklusi Sejahtera BSD' WHERE u.no_hp='081200000154'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'admin',NULL,NULL,NULL,'terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Inklusi Sejahtera BSD' WHERE u.no_hp='081200000155'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0161','STR-3674-2014-0006218','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' WHERE u.no_hp='081200000161'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'apoteker',NULL,NULL,'SIPA-3674-2015-0009','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' WHERE u.no_hp='081200000162'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'admin',NULL,NULL,NULL,'terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' WHERE u.no_hp='081200000163'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0171','STR-3174-2020-0040872','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Harapan Inklusif' WHERE u.no_hp='081200000171'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'apoteker',NULL,NULL,'SIPA-3174-2020-0014','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Harapan Inklusif' WHERE u.no_hp='081200000172'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'admin',NULL,NULL,NULL,'terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Harapan Inklusif' WHERE u.no_hp='081200000173'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'dokter','Dokter Umum','D0181','STR-3276-2019-0031905','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Pratama Bina Lansia' WHERE u.no_hp='081200000181'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'apoteker',NULL,NULL,'SIPA-3276-2019-0008','terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Pratama Bina Lansia' WHERE u.no_hp='081200000182'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);
INSERT INTO `staf_faskes` (`id_user`,`id_faskes`,`fungsi`,`spesialisasi`,`kode_dokter`,`no_str_sip`,`status_verifikasi`)
SELECT u.id_user, f.id_faskes,'admin',NULL,NULL,NULL,'terverifikasi' FROM `users` u JOIN `faskes` f ON f.nama_faskes='Klinik Pratama Bina Lansia' WHERE u.no_hp='081200000183'
AND NOT EXISTS (SELECT 1 FROM `staf_faskes` s WHERE s.id_user=u.id_user);

-- Jadwal praktik: kunjungan (gratis) & chat (berbayar) untuk dokter yang belum punya jadwal
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 4 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 6 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000010' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 2 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 3 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 5 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000011' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 2 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 3 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 4 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 5 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 6 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 7 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000012' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 6 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 5 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000013' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 4 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 6 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000014' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 2 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 3 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 5 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000015' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 2 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 3 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 4 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 5 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 6 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 7 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000016' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 6 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 5 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000101' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 4 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 6 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000102' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 2 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 3 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 5 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000111' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 2 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 3 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 4 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 5 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 6 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 7 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000112' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 6 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 5 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000121' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 4 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 6 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000122' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 2 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 3 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 5 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000131' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 2 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 3 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 4 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 5 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 6 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 7 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000132' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 6 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 5 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000141' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 4 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 6 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000142' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 2 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 3 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 5 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000143' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 2 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 3 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 4 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 5 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 6 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 7 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000151' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 6 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif
 UNION ALL SELECT 5 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 75000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000152' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '11:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 4 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif
 UNION ALL SELECT 6 AS hari, '19:00' AS jm, '21:00' AS js, 'chat' AS jl, 20 AS dur, 25000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000153' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 2 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '09:00' AS jm, '12:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 3 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif
 UNION ALL SELECT 5 AS hari, '18:00' AS jm, '20:00' AS js, 'chat' AS jl, 20 AS dur, 30000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000161' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '13:00' AS jm, '16:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 1 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 2 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 3 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 4 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 5 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 6 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif
 UNION ALL SELECT 7 AS hari, '20:00' AS jm, '22:00' AS js, 'chat' AS jl, 20 AS dur, 35000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000171' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);
INSERT INTO `jadwal_praktik` (`id_staf`,`hari`,`jam_mulai`,`jam_selesai`,`jenis_layanan`,`durasi_slot`,`tarif`)
SELECT s.id_staf, v.hari, v.jm, v.js, v.jl, v.dur, v.tarif FROM `staf_faskes` s JOIN `users` u ON u.id_user=s.id_user
JOIN (SELECT 1 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 3 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 4 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 5 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 6 AS hari, '08:00' AS jm, '10:00' AS js, 'kunjungan' AS jl, 20 AS dur, 0 AS tarif
 UNION ALL SELECT 2 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif
 UNION ALL SELECT 5 AS hari, '19:30' AS jm, '21:30' AS js, 'chat' AS jl, 20 AS dur, 50000 AS tarif) v ON 1=1 WHERE u.no_hp='081200000181' AND NOT EXISTS (SELECT 1 FROM `jadwal_praktik` j WHERE j.id_staf=s.id_staf);

-- Stok obat dasar untuk apotek klinik baru
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Paracetamol 500 mg',100,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Puskesmas Pamulang' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Paracetamol 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amoxicillin 500 mg',80,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Puskesmas Pamulang' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amoxicillin 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amlodipine 5 mg',60,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Puskesmas Pamulang' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amlodipine 5 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Vitamin B Kompleks',120,50,'tablet' FROM `faskes` f WHERE f.nama_faskes='Puskesmas Pamulang' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Vitamin B Kompleks');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Cetirizine 10 mg',50,20,'tablet' FROM `faskes` f WHERE f.nama_faskes='Puskesmas Pamulang' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Cetirizine 10 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Omeprazole 20 mg',50,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Puskesmas Pamulang' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Omeprazole 20 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Paracetamol 500 mg',100,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='RSUD Ciputat Sehat' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Paracetamol 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amoxicillin 500 mg',80,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='RSUD Ciputat Sehat' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amoxicillin 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amlodipine 5 mg',60,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='RSUD Ciputat Sehat' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amlodipine 5 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Vitamin B Kompleks',120,50,'tablet' FROM `faskes` f WHERE f.nama_faskes='RSUD Ciputat Sehat' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Vitamin B Kompleks');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Cetirizine 10 mg',50,20,'tablet' FROM `faskes` f WHERE f.nama_faskes='RSUD Ciputat Sehat' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Cetirizine 10 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Omeprazole 20 mg',50,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='RSUD Ciputat Sehat' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Omeprazole 20 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Paracetamol 500 mg',100,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Harapan Bunda' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Paracetamol 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amoxicillin 500 mg',80,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Harapan Bunda' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amoxicillin 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amlodipine 5 mg',60,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Harapan Bunda' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amlodipine 5 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Vitamin B Kompleks',120,50,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Harapan Bunda' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Vitamin B Kompleks');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Cetirizine 10 mg',50,20,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Harapan Bunda' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Cetirizine 10 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Omeprazole 20 mg',50,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Harapan Bunda' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Omeprazole 20 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Paracetamol 500 mg',100,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Cahaya Medika' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Paracetamol 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amoxicillin 500 mg',80,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Cahaya Medika' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amoxicillin 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amlodipine 5 mg',60,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Cahaya Medika' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amlodipine 5 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Vitamin B Kompleks',120,50,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Cahaya Medika' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Vitamin B Kompleks');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Cetirizine 10 mg',50,20,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Cahaya Medika' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Cetirizine 10 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Omeprazole 20 mg',50,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Cahaya Medika' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Omeprazole 20 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Paracetamol 500 mg',100,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Inklusi Sejahtera BSD' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Paracetamol 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amoxicillin 500 mg',80,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Inklusi Sejahtera BSD' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amoxicillin 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amlodipine 5 mg',60,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Inklusi Sejahtera BSD' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amlodipine 5 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Vitamin B Kompleks',120,50,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Inklusi Sejahtera BSD' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Vitamin B Kompleks');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Cetirizine 10 mg',50,20,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Inklusi Sejahtera BSD' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Cetirizine 10 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Omeprazole 20 mg',50,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Inklusi Sejahtera BSD' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Omeprazole 20 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Paracetamol 500 mg',100,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Paracetamol 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amoxicillin 500 mg',80,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amoxicillin 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amlodipine 5 mg',60,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amlodipine 5 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Vitamin B Kompleks',120,50,'tablet' FROM `faskes` f WHERE f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Vitamin B Kompleks');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Cetirizine 10 mg',50,20,'tablet' FROM `faskes` f WHERE f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Cetirizine 10 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Omeprazole 20 mg',50,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Praktik Mandiri dr. Rina Kusuma' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Omeprazole 20 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Paracetamol 500 mg',100,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Harapan Inklusif' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Paracetamol 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amoxicillin 500 mg',80,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Harapan Inklusif' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amoxicillin 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amlodipine 5 mg',60,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Harapan Inklusif' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amlodipine 5 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Vitamin B Kompleks',120,50,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Harapan Inklusif' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Vitamin B Kompleks');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Cetirizine 10 mg',50,20,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Harapan Inklusif' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Cetirizine 10 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Omeprazole 20 mg',50,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Harapan Inklusif' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Omeprazole 20 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Paracetamol 500 mg',100,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Bina Lansia' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Paracetamol 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amoxicillin 500 mg',80,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Bina Lansia' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amoxicillin 500 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Amlodipine 5 mg',60,30,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Bina Lansia' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Amlodipine 5 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Vitamin B Kompleks',120,50,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Bina Lansia' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Vitamin B Kompleks');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Cetirizine 10 mg',50,20,'tablet' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Bina Lansia' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Cetirizine 10 mg');
INSERT INTO `stok_obat` (`id_faskes`,`nama_obat`,`jumlah`,`batas_minimum`,`satuan`) SELECT f.id_faskes,'Omeprazole 20 mg',50,20,'kapsul' FROM `faskes` f WHERE f.nama_faskes='Klinik Pratama Bina Lansia' AND NOT EXISTS (SELECT 1 FROM `stok_obat` s WHERE s.id_faskes=f.id_faskes AND s.nama_obat='Omeprazole 20 mg');

-- Harga sama rata per konsultasi chat: Rp 25.000 untuk semua dokter (kunjungan tetap gratis)
UPDATE `jadwal_praktik` SET `tarif` = 25000 WHERE `jenis_layanan` = 'chat';
UPDATE `jadwal_praktik` SET `tarif` = 0 WHERE `jenis_layanan` = 'kunjungan';
