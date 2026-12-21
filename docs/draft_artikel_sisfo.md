Research Article Open Access (CC–BY-SA)

# Multi-platform smart classroom attendance system using edge computer vision

Moh. Farhan a,1,*; [Second Author] a,2; [Third Author] b,3  
a Program Studi Teknik Informatika, Fakultas Teknik, Universitas Islam Madura, [Alamat Lengkap, Kota, Kode Pos], Indonesia  
b [Afiliasi Penulis Berikutnya (jika berbeda), Alamat Lengkap, Kota, Kode Pos, Indonesia]  
1 [email.korespondensi@domain.ac.id]; 2 [email.penulis2@domain.ac.id]; 3 [email.penulis3@domain.ac.id]  
\* Corresponding author

Article history: Received Month xx, 2026; Revised Month xx, 2026; Accepted Month xx, 2026; Available online Month xx, 2026

---

## Abstract

*Conventional attendance recording in boarding-based educational institutions faces high operational bottlenecks, manual recapitulation delays, and vulnerability to proxy attendance. Meanwhile, existing automated face-recognition attendance prototypes often depend on discrete graphics processing units, operate as isolated single-platform scripts, or experience video stream freezing when neural inference runs synchronously on low-power processors. This study presents the design and evaluation of a multi-platform smart classroom attendance system built around an edge computer vision pipeline for passive student attendance via a front-mounted classroom camera facing all seated students. The computer vision pipeline combines YOLOv8 Nano for face detection, Deep SORT with skip-frame processing for multi-object tracking, and ArcFace MobileFaceNet producing 512-dimensional normalized embeddings matched via cosine similarity on an Intel Core i3-N305 processor. To eliminate frame-queue lag and duplicate records during continuous classroom sessions, the system implements a non-blocking dual-daemon threading architecture using single-slot last-in-first-out queues, exponential moving average bounding-box smoothing, multi-hit confirmation, and dual-tier attendance cooldown, isolated within a dedicated local service synchronized to a FastAPI backend and PostgreSQL 18 database. Cross-platform integration spans a 19-table relational schema with four-role access control, a React TypeScript web dashboard for browser-based face enrollment and monitoring, and a Flutter mobile application as a supporting client for attendance information access. Experimental benchmarks on the WIDER FACE validation subset achieved a CPU precision of 0.9643, recall of 0.7599, and F1-score of 0.8500, while a 15-minute CPU soak test sustained 15.92 preview frames per second with 193.36 MB mean memory usage, 21.47 ms mean ArcFace embedding latency, and zero identity switches under 3-to-14-frame occlusion.*

**Keywords:** *smart classroom attendance; edge computer vision; YOLOv8; ArcFace; multi-object tracking.*

---

## Introduction

Pencatatan kehadiran merupakan instrumen administratif yang krusial untuk menjamin kedisiplinan, akuntabilitas proses belajar mengajar, serta keterlacakan aktivitas peserta didik dan tenaga pendidik di lingkungan institusi pendidikan [1], [2]. Meskipun berbagai institusi telah beralih ke sistem digital, praktik presensi konvensional berbasis daftar hadir kertas, pemanggilan nama di kelas, atau pemindaian kartu dan sidik jari fisik masih banyak digunakan [3], [6], [7]. Pendekatan manual tersebut menimbulkan beberapa permasalahan nyata, antara lain waktu rekapitulasi yang lambat menjelang akhir semester, risiko kerusakan atau kehilangan dokumen fisik, antrean panjang pada jam masuk, serta kerentanan terhadap manipulasi data seperti praktik titip absen [1], [5], [8], [9].

Permasalahan tersebut menjadi jauh lebih kompleks pada lingkungan pendidikan berasrama seperti pondok pesantren [7]. Pertama, peserta didik (santri) pada umumnya tidak diperkenankan membawa telepon pintar (*smartphone*) selama berada di lingkungan asrama maupun ruang belajar, sehingga metode presensi berbasis aplikasi seluler mandiri tidak dapat diterapkan bagi santri. Kedua, pada skenario penerapan kamera di dalam ruang kelas—yang dipasang di bagian depan kelas menghadap seluruh santri—sistem harus mampu mengenali banyak wajah sekaligus secara pasif di tengah tantangan visual khas ruang belajar, meliputi ukuran wajah yang relatif kecil pada baris bangku belakang (*small-scale faces*), oklusi sebagian oleh meja, bangku, maupun kepala santri di baris depan, pencahayaan silau atau kontras tinggi dari jendela samping (*side-lighting/backlight*), serta atribut busana khas seperti peci dan jilbab [10], [11], [13], [15], [27]. Ketiga, pengelola akademik dan wali santri memerlukan transparansi rekapitulasi kehadiran secara *real-time* melalui portal pemantauan terpadu tanpa bergantung pada rekapitulasi manual [7], [8].

Untuk menjawab kelemahan presensi konvensional, sejumlah penelitian terdahulu telah mengembangkan sistem presensi berbasis pengenalan wajah (*face recognition*) dengan memanfaatkan algoritma deteksi dan ekstraksi fitur modern [10–12]. Sulistyo, Farokhah, Bantug, dan Alegado [1] membangun sistem deteksi multi-wajah *real-time* menggunakan YOLOv8n untuk presensi otomatis, namun masih terbatasi pada skema *closed-set* 6 mahasiswa dengan *mAP@0,5* sebesar 0,566 dan kecepatan sekitar 8,2 FPS. Wafi, Setiawan, dan Suprianto [2] menerapkan YOLOv8 dan pustaka `face_recognition` berbasis antarmuka desktop PyQt5 dengan penyimpanan CSV/Excel, tetapi belum terhubung ke basis data relasional terpusat maupun aplikasi *mobile*. Satria, Hamdhana, dan Rosnita [3] menggabungkan YOLOv8, ArcFace, dan modul *anti-spoofing* pada skenario presensi mahasiswa, namun belum membahas optimasi inferensi pada perangkat *edge* CPU berdaya rendah.

Penelitian oleh Widyani, Suroso, dan Taqwa [4] menerapkan kerangka kerja *centroid-based* MTCNN dan ArcFace (ResNet-50) dengan akurasi 92,86%, *FAR* 4,76%, dan *FRR* 2,38%, tetapi waktu inferensinya masih mencapai 0,67 detik per citra sehingga kurang memadai untuk aliran video ruang kelas berkelanjutan. Lateef dan Kamil [5] memanfaatkan YOLOv7 untuk presensi kelas berbasis MySQL dan CSV pada 31 mahasiswa, sedangkan Handoyo, Santoso, dan Nathasya [6] menguji algoritma pembelajaran mesin klasik (SVM, KNN, Random Forest) pada data latih terbatas yang menghasilkan akurasi awal 0,45 hingga 0,61 setelah penghapusan anomali. Pada konteks khusus pondok pesantren, Nur, Pakaya, Ahaliki, Hadjaratie, dan Yusuf [7] merancang sistem presensi *face recognition* berbasis web yang digabungkan dengan administrasi SPP, tetapi masih bersifat prototipe web tunggal tanpa pelacakan multi-wajah pasif di ruang kelas maupun aplikasi seluler guru. Sementara itu, Akbar, Annas, Efriyanti, dan Supriadi [8] mengembangkan sistem presensi Android dengan Laravel–MySQL yang masih bergantung pada API awan (*Face++ API*) dan perangkat genggam yang dibawa guru, sedangkan Jayasekara et al. [9] menerapkan FaceNet512 untuk presensi kelas pintar berbasis *web dashboard* dengan akurasi pengenalan 94,59% namun belum mengintegrasikan mekanisme pelacakan *anti-duplikasi* lintas sesi. Perbandingan kritis terhadap kesembilan penelitian presensi inti tersebut dirangkum pada Table 1.

Table 1. Comparison of related works in face recognition attendance systems

| Ref. | Detection & Recognition Method | Platform & Database | Key Findings | Identified Gap |
|---|---|---|---|---|
| [1] | YOLOv8n multi-face detection | Prototipe lokal | *Precision* 0,620; *Recall* 0,692; mAP@0,5 0,566; ~8,2 FPS | Terbatas pada 6 subjek (*closed-set*), tanpa pelacakan & tanpa integrasi web/*mobile* |
| [2] | YOLOv8 + `face_recognition` | Desktop PyQt5, CSV/Excel | Pengenalan $>95\%$ dalam $<15$ menit | Belum terintegrasi DB relasional, *web dashboard*, & *mobile app* |
| [3] | YOLOv8 + ArcFace + Anti-Spoofing | Prototipe lokal | Pengenalan 100%, anti-spoofing mAP@0,5 0,995 | Belum membahas *CPU-only edge optimization* & arsitektur *non-blocking* |
| [4] | MTCNN + ArcFace (ResNet-50 centroid) | Prototipe real-time | Akurasi 92,86%; *Prec* 97,22%; FAR 4,76%; FRR 2,38% | Latensi inferensi 0,67 detik/citra, belum dioptimasi untuk CPU *edge* |
| [5] | YOLOv7 face recognition | Lokal, MySQL & CSV | Akurasi hingga 100% pada 31 mahasiswa (2.170 citra) | Tanpa pelacakan multi-objek (*MOT*) & tanpa pemisahan layanan *edge* |
| [6] | SVM, KNN, Random Forest | Eksperimen lokal | Akurasi awal 0,45 meningkat menjadi 0,61 pasca-pembersihan data | Performa rendah pada data terbatas dibandingkan *deep embedding* modern |
| [7] | *Face recognition* berbasis web | Web + modul SPP (Pesantren) | Teruji pada studi kasus Pondok Pesantren Wahdah Islamiyah | Belum ada kamera kelas pasif dengan *MOT*, *cooldown*, & layanan *edge* terisolasi |
| [8] | *Face++ API* + Laravel | Android Flutter, MySQL, WhatsApp | Validitas V=0,97; reliabilitas $\kappa=0,91$; efektivitas $g=0,92$ | Bergantung pada API awan berbayar & presensi siswa melalui HP guru |
| [9] | FaceNet512 + deteksi wajah | *Web dashboard* kelas pintar | Akurasi 94,59% (322 citra latih dari 14 kelas) | Belum dilengkapi pelacakan oklusi kelas & arsitektur *non-blocking* |

Di luar studi implementasi presensi [1–9], kajian literatur internasional terkini menegaskan urgensi arsitektur *Tracking-by-Detection* (TBD) yang ringan dan pengawasan manusia (*human-in-the-loop*). Ali dan Zhang [11] serta Hua et al. [12] menunjukkan bahwa varian YOLO berskala kecil (*nano/small*) memberikan keseimbangan terbaik antara akurasi dan kecepatan pada perangkat *edge* [17]. Dalam domain pelacakan multi-objek (*Multi-Object Tracking*, MOT), Guan et al. [13] menyoroti tantangan fragmentasi lintasan dan pertukaran identitas (*ID switch*) akibat oklusi serta variasi cahaya, sementara studi empiris Ma, Hu, Cheng, Fatima, dan Jeon [14] membuktikan bahwa kualitas detektor berkontribusi lebih dominan ($>10\%$ peningkatan) dibandingkan penyempurnaan asosiasi saja ($<5\%$), serta bahwa detektor modern yang dipadukan dengan model *re-identification* terpisah mengungguli pendekatan *joint detection-and-embedding*. Selanjutnya, Abiodun, Abiodun, Alawida, Shawar, dan Mehmood [15] memperkenalkan model ringan berbasis *edge* (*LaED*) untuk presensi ruang kelas dengan latensi $<150\text{ ms}$, Aydoğan, Sapundzhi, Çiftçi, Boğazkesenli, dan Georgiev [29] mengevaluasi infrastruktur identifikasi wajah ruang kelas adaptif dengan memisahkan prototipe *edge* dan tolok ukur *open-set*, Gkrispanis, Gkalelis, dan Mezaris [28] mengoptimalkan detektor wajah ringan pada tolok ukur WIDER FACE [26], sementara Ren, Liu, Xu, Zhang, dan Fang [27] menangani deteksi wajah berukuran kecil di ruang kelas dengan memadukan detektor dan pelacakan multi-objek. Di sisi rekayasa sistem, Contoli et al. [16] menganalisis kompromi latensi *edge-to-cloud*, sedangkan Jung dan Kim [18] memadukan kontrol adaptif *edge* dengan penyimpanan hibrida vektor–PostgreSQL untuk menjaga *frame drop* di bawah 0,3%. Di sisi lain, penelitian oleh Sele dan Chugunova [19], Agudo, Liberal, Arrese, dan Matute [20], Vaccaro, Almaatouq, dan Malone [21], serta Langer, Baum, dan Schlicker [22] menekankan bahwa sistem berbasis kecerdasan buatan pada pengambilan keputusan administratif tetap memerlukan mekanisme pengawasan manusia (*human oversight*) seperti log audit, alur perizinan, dan verifikasi manual agar kesalahan algoritmik dapat dimitigasi.

Berdasarkan sintesis Table 1 dan kajian literatur [10–22], [26–29] menggunakan tipologi *research gap* Miles, teridentifikasi tiga celah penelitian utama. Pertama, **celah empiris dan performa (*empirical/performance gap*)**: mayoritas penelitian presensi sebelumnya masih mencatat latensi tinggi pada CPU [4], kecepatan *frame* rendah [1], atau bergantung pada API awan [8], sehingga belum teruji ketahanannya dalam menjaga kelancaran aliran video *real-time* bebas antrean menumpuk (*frame-queueing lag*) pada perangkat *edge* CPU berdaya rendah. Kedua, **celah pengetahuan praktis dan integrasi (*practical-knowledge/integration gap*)**: belum banyak sistem yang menggabungkan layanan visi komputer terisolasi dengan basis data relasional terpusat (*Single Source of Truth*), mekanisme *anti-duplikasi* presensi ruang kelas, serta fitur pengawasan manusia melalui web dan aplikasi klien pendukung. Ketiga, **celah populasi dan konteks aplikasi (*population/application gap*)**: ekosistem presensi di institusi pendidikan berasrama [7] menuntut presensi pasif santri tanpa perangkat genggam di dalam ruang kelas dengan dukungan pemantauan oleh pengelola akademik dan wali santri.

Untuk menutup celah tersebut, penelitian ini merancang dan mengevaluasi sistem presensi cerdas ruang kelas bernama **PPSALSAMA** (*Pesantren AI System*). Kebaruan utama yang ditawarkan meliputi: (1) *pipeline* *computer vision* berbasis **CPU-only edge** (Intel Core i3-N305, RAM 8 GB, TDP 15W) yang memadukan **YOLOv8 Nano**, **Deep SORT** [25] dengan mekanisme *skip-frame*, dan **ArcFace** [23] berbasis **MobileFaceNet** [24] (`buffalo_s`) 512-dimensi ternormalisasi $L_2$ ($\tau = 0,55$); (2) arsitektur *streaming* **non-blocking** berbasis *Dual-Daemon Thread* (`CameraFrameGrabber` dan `_ai_inference_worker`) dengan antrean `LifoQueue(maxsize=1)`, penghalusan koordinat *Exponential Moving Average* (EMA), *Multi-Hit Confirmation*, serta *Dual-Tier Cooldown* yang diisolasi pada layanan CV Lab (port 8765, token lokal `X-Lab-Token`) dan tersinkronisasi otomatis ke backend FastAPI + PostgreSQL 18; serta (3) ekosistem terintegrasi yang mencakup backend dengan kontrol akses 4 peran (19 entitas tabel tanpa modul asrama/SPP, *multi-credential login*, serta *audit log* dan perizinan sebagai lapisan *human oversight*), *web dashboard* React 19 + TypeScript untuk pendaftaran wajah di browser dan pemantauan kelas, serta aplikasi seluler Flutter sebagai klien pendukung akses informasi kehadiran.

Tujuan penelitian ini adalah: (1) merancang arsitektur sistem presensi cerdas multi-platform yang mengintegrasikan layanan *edge computer vision* terisolasi dengan backend FastAPI, web React, dan aplikasi seluler Flutter; (2) mengoptimalkan kinerja inferensi pengenalan wajah *real-time* pada perangkat CPU hemat daya agar bebas *frame lag*, tahan terhadap oklusi singkat, dan bebas duplikasi pencatatan; serta (3) mengevaluasi performa deteksi, stabilitas *streaming*, kecepatan ekstraksi *embedding*, ketahanan pelacakan, dan fungsionalitas sistem secara menyeluruh.

---

## Method

Penelitian ini menggunakan pendekatan rekayasa perangkat lunak (*system engineering*) yang dipadukan dengan evaluasi eksperimental kuantitatif (*experimental benchmarking*) dan pengujian fungsional *black-box*. Tahapan penelitian disusun secara sistematis mulai dari identifikasi kebutuhan lapangan, perancangan arsitektur basis data dan layanan terisolasi, implementasi lintas platform, hingga pengujian performa *edge AI* dan validasi fungsional, sebagaimana diilustrasikan pada Fig. 1.

```mermaid
flowchart TD
    A["1. Identifikasi Masalah & Kebutuhan<br/>(Input: Alur Presensi Pesantren & Keterbatasan Hardware CPU)"] --> B["2. Perancangan Arsitektur & Skema DB<br/>(Proses: Desain 19 Tabel PostgreSQL 18, RBAC 4 Peran, & Isolasi CV Lab)"]
    B --> C["3. Implementasi Pipeline CV Edge<br/>(Alat: YOLOv8n + Deep SORT + ArcFace MobileFaceNet, LifoQueue)"]
    C --> D["4. Pengembangan Lintas Platform<br/>(Alat: FastAPI 0.115, React 19 + TypeScript, Flutter 3.44)"]
    D --> E["5. Pengujian Eksperimental & Black-Box<br/>(Output: Metrik WIDER FACE, Soak Test 15 Menit, Stage 5B/5D/5E, & Uji API)"]
    E --> F["6. Analisis Komparatif & Evaluasi<br/>(Output: Validasi Celah Riset & Rekomendasi Pengembangan)"]
```
Figure 1. Research stages flowchart from requirement analysis to experimental evaluation.

Setiap tahapan pada Fig. 1 memiliki pasangan input, proses, alat, dan keluaran yang terukur:
1. **Identifikasi Masalah dan Kebutuhan**: Masukan berupa observasi alur presensi santri (tanpa *smartphone*) dan dewan guru serta spesifikasi perangkat target berdaya rendah; keluarannya adalah spesifikasi kebutuhan fungsional dan non-fungsional.
2. **Perancangan Arsitektur dan Basis Data**: Masukan berupa spesifikasi kebutuhan; diproses menjadi skema relasional PostgreSQL 18 yang terdiri atas 19 tabel inti (`roles`, `users`, `jenjang_pendidikan`, `guru`, `santri`, `wali`, `kelas`, `mata_pelajaran`, `jadwal`, `kamera_cctv`, `face_embedding`, `absensi_santri`, `absensi_guru`, `notifikasi`, `audit_log`, `perizinan`, `recognition_events`, `prestasi_poin`, dan `nilai_santri`). Modul asrama/kamar dan keuangan SPP dieliminasi sepenuhnya agar sistem berfokus pada tata kelola akademik dan presensi berbasis rombongan belajar.
3. **Implementasi Pipeline CV Edge**: Menggunakan Python 3.11, OpenCV, ONNX Runtime CPU Provider, YOLOv8 Nano (`yolov8n-face`), Deep SORT (`deep-sort-realtime 1.3.2`) [25], dan ArcFace [23] MobileFaceNet [24] (`w600k_mbf.onnx` / `buffalo_s`). Layanan CV Lab dijalankan secara terisolasi pada `127.0.0.1:8765` dengan pengamanan *middleware* lokal dan token sesi `X-Lab-Token`, serta jembatan sinkronisasi (`MainAppAttendanceBridge`) ke backend utama.
4. **Pengembangan Lintas Platform**: Backend dibangun dengan FastAPI, SQLAlchemy 2.0 *async* (`asyncpg`), dan JWT (`HS256`) + Bcrypt yang mendukung *multi-credential login* (`username`, `email`, `NIS`, `NIP`, atau `no_telepon` wali). *Web Dashboard* dibangun dengan React 19, TypeScript, Vite, dan `@vladmandic/face-api` untuk pendaftaran wajah berbasis browser. Aplikasi seluler dibangun dengan Flutter 3.44, Dart 3.12, `provider`, dan `dio` sebagai antarmuka pendukung pemantauan serta akses informasi kehadiran.
5. **Pengujian Eksperimental dan Black-Box**: Masukan berupa skenario uji terstruktur pada subset WIDER FACE [26], *soak test* CPU 15 menit, uji latensi ArcFace, uji pelacakan oklusi, simulasi skala piksel, serta uji *endpoint* REST API; keluarannya adalah metrik performa kuantitatif dan status integrasi lintas layanan.
6. **Analisis Komparatif dan Evaluasi**: Masukan berupa seluruh hasil pengujian empiris dan perbandingan terhadap studi terdahulu; keluarannya adalah validasi penutupan *research gap* serta rumusan keterbatasan dan pengembangan lanjutan.

Arsitektur integrasi sistem secara menyeluruh ditunjukkan pada Fig. 2, sedangkan alur pemrosesan *non-blocking* di dalam *pipeline* visi komputer mengandalkan dua *daemon thread* yang terhubung melalui antrean `LifoQueue(maxsize=1)`. *Thread* pertama (`CameraFrameGrabber`) menarik *frame* dari kamera secepat mungkin dan membuang *frame* lama agar antrean selalu berisi *frame* mutakhir (*zero-frame queue lag*). *Thread* kedua (`_ai_inference_worker`) memproses inferensi berdasarkan rasio *skip-frame* (`1:4`), mengirimkan hasil koordinat terhalus (*EMA smoothing*) ke *shared state*, dan meneruskan kejadian pengenalan yang lolos *Multi-Hit Confirmation* serta *Dual-Tier Cooldown* ke `POST /api/v1/presensi-santri/`.

```mermaid
flowchart LR
    subgraph Edge["Layanan CV Lab Terisolasi (127.0.0.1:8765)"]
        CAM["Kamera Depan Kelas<br/>(RTSP / Webcam)"] --> T1["Daemon Thread 1:<br/>CameraFrameGrabber"]
        T1 -->|"Overwrite Old Frame"| Q1[("LifoQueue(maxsize=1)")]
        Q1 -->|"Skip-Frame 1:4"| T2["Daemon Thread 2:<br/>_ai_inference_worker<br/>(YOLOv8n + Deep SORT + ArcFace)"]
        T2 -->|"EMA Smoothing + Cooldown"| BR["MainAppAttendanceBridge<br/>(X-Lab-Token)"]
    end

    subgraph Core["Backend Core (0.0.0.0:8000)"]
        API["FastAPI REST API<br/>(RBAC 4 Peran + Multi-Login JWT)"]
        DB[("PostgreSQL 18<br/>19 Tabel Relasional")]
        API <--> DB
    end

    subgraph Clients["Aplikasi Klien"]
        WEB["Web Dashboard<br/>React 19 + TypeScript (:5173)<br/>Face Enrollment Browser"]
        MOB["Mobile App<br/>Flutter 3.44 + Dart<br/>Monitoring & Informasi Presensi"]
    end

    BR -->|"POST /api/v1/presensi-santri/"| API
    API -->|"GET /face-enrollment/gallery-sync"| BR
    WEB <-->|"REST API + MJPEG"| API
    MOB <-->|"REST API / ADB Reverse"| API
```
Figure 2. End-to-end system architecture integrating isolated CV Lab, FastAPI core, PostgreSQL 18, web dashboard, and mobile application.

Secara matematis, vektor fitur wajah berdimensi $D = 512$ hasil ekstraksi ArcFace [23], [24] dinormalisasi terlebih dahulu pada ruang $L_2$ menggunakan (1), kemudian dicocokkan dengan vektor galeri terdaftar menggunakan *Cosine Similarity* pada (2).

$$\hat{v} = \frac{v}{\|v\|_2} = \frac{v}{\sqrt{\sum_{i=1}^{512} v_i^2}} \qquad (1)$$

$$\text{Sim}(\hat{v}_1, \hat{v}_2) = \sum_{i=1}^{512} \hat{v}_{1,i} \cdot \hat{v}_{2,i} \qquad (2)$$

Suatu deteksi dinyatakan cocok apabila $\text{Sim}(\hat{v}_1, \hat{v}_2) \ge \tau$, dengan nilai ambang batas baku $\tau = 0,55$.

Evaluasi performa model deteksi dan rekognisi diukur menggunakan metrik *Precision*, *Recall*, *F1-Score*, serta *False Acceptance Rate* (FAR) yang dirumuskan pada (3)–(6):

$$\text{Precision} = \frac{TP}{TP + FP} \qquad (3)$$

$$\text{Recall} = \frac{TP}{TP + FN} \qquad (4)$$

$$F_1 = 2 \times \frac{\text{Precision} \times \text{Recall}}{\text{Precision} + \text{Recall}} \qquad (5)$$

$$\text{FAR} = \frac{FP}{FP + TN} \qquad (6)$$

Pengujian dilakukan pada perangkat keras *edge* **Intel Core i3-N305** (8 *cores*, 8 *threads*, TDP 15W) dengan RAM 8 GB pada sistem operasi Windows 11. Skenario pengujian mencakup: (1) uji negatif sintetis (`DET-001 Layer 1`, 30 citra tanpa wajah); (2) uji deteksi positif pada subset validasi **WIDER FACE** [26] (`DET-001 Layer 2A`, 150 citra terstratifikasi dengan 604 wajah valid); (3) uji ketahanan *streaming* CPU selama 15 menit (`Stage 4A`, resolusi 1920×1080); (4) uji latensi inferensi terisolasi ArcFace `w600k_mbf.onnx` (`Stage 5B`, 150 sampel); (5) uji pelacakan `deep-sort-realtime` terhadap oklusi singkat, *re-entry*, dan lintasan silang (`Stage 5D`); (6) uji degradasi skala piksel wajah simulasi jarak ruang kelas resolusi 1080p (`Stage 5E` *Part A offline evaluation*); serta (7) verifikasi fungsional *black-box* terhadap *endpoint* REST API dan skrip orkestrasi lintas layanan.

---

## Results and Discussion

### Implementasi Ekosistem Lintas Platform

Seluruh komponen sistem PPSALSAMA berhasil diimplementasikan dan diorkestrasi dalam satu lingkungan lokal yang terhubung melalui skrip `START_SEMUA.bat` dan `start-pesantren-ai.ps1`. Backend FastAPI (`0.0.0.0:8000`) terhubung secara asinkron ke PostgreSQL 18 (`port 5432`) dengan 19 tabel relasional yang bersih dari modul asrama maupun SPP. Sistem autentikasi mendukung resolusi identitas polimorfik pada satu kolom masukan (`username`, `email`, `NIS`, `NIP`, atau `no_telepon` wali) dengan pembatasan akses tingkat baris (*Row-Level Security*) untuk empat peran (Admin, Dewan Guru, Santri, dan Wali Santri). Layanan CV Lab (`127.0.0.1:8765`) berjalan terisolasi menggunakan pembatasan *host* lokal dan validasi *header* `X-Lab-Token`, serta secara otomatis menyinkronkan galeri *embedding* 512-dimensi melalui `GET /api/v1/face-enrollment/gallery-sync`.

Di sisi klien, *Web Dashboard* berbasis React 19 + TypeScript (`localhost:5173`) memfasilitasi pengelolaan data induk, pemantauan *live stream* MJPEG, verifikasi manual/audit log (*human-in-the-loop*), serta pendaftaran wajah berbasis browser melalui `@vladmandic/face-api`. Sementara itu, aplikasi seluler Flutter 3.44 berperan sebagai antarmuka pendukung bagi Dewan Guru, Santri, dan Wali Santri untuk mengakses informasi kehadiran dan notifikasi secara *real-time*.

### Hasil Benchmark Edge Computer Vision (Log Pengujian Aktual)

Seluruh evaluasi performa CV Edge pada bagian ini bersumber langsung dari log pengujian aktual pada repositori (`PROJECT_BRAIN/benchmarks/`). Pada pengujian negatif sintetis `DET-001 Layer 1` (30 citra resolusi 1920×1080 pada 6 kategori pencahayaan dan tekstur tanpa wajah), detektor `yolov8n-face` pada `CPUExecutionProvider` maupun `OpenVINO_GPU_FP32` menghasilkan **0 *false positive*** (`0.0%` citra dengan FP) dan kecocokan jumlah deteksi sebesar **100%**. Selanjutnya, pengujian deteksi positif terstratifikasi pada 150 citra validasi **WIDER FACE** [26] (604 wajah valid, IoU $\ge 0,50$) ditunjukkan pada Table 2.

Table 2. Actual benchmark results of YOLOv8n face detection on WIDER FACE validation subset (CPU Execution Provider, IoU ≥ 0.50)

| Evaluation Scenario | TP | FP | FN | Precision | Recall | F1-Score | Mean IoU |
|---|---:|---:|---:|---:|---:|---:|---:|
| S2 Single Frontal Clean | 30 | 0 | 0 | 1.0000 | 1.0000 | 1.0000 | 0.8635 |
| S3 Illumination Extreme | 79 | 5 | 19 | 0.9405 | 0.8061 | 0.8681 | 0.8317 |
| S4 Small Faces | 69 | 2 | 16 | 0.9718 | 0.8118 | 0.8846 | 0.8240 |
| S5 Occlusion and Pose | 81 | 3 | 32 | 0.9643 | 0.7168 | 0.8223 | 0.7950 |
| S6 Multi-Face | 200 | 7 | 78 | 0.9662 | 0.7194 | 0.8247 | 0.8084 |
| **Aggregate (150 Images, 604 Faces)** | **459** | **17** | **145** | **0.9643** | **0.7599** | **0.8500** | **0.8160** |

Berdasarkan Table 2, model `yolov8n-face` pada CPU mencapai *Precision* agregat sebesar **0,9643** dan sempurna (**1,0000**) pada kondisi frontal bersih (`S2`). Jika dipetakan pada skenario penempatan kamera di bagian depan ruang kelas menghadap seluruh santri, hasil per skenario pada Table 2 memberikan indikasi teknis yang relevan: skenario `S4 Small Faces` (*Precision* **0,9718**, *Recall* **0,8118**) merepresentasikan keterbacaan wajah santri pada baris bangku belakang dengan skala piksel kecil, sementara penurunan *Recall* pada `S5 Occlusion and Pose` (**0,7168**) dan `S6 Multi-Face` (**0,7194**) mencerminkan tantangan nyata berupa oklusi oleh bangku atau kepala santri di baris depan, variasi sudut pandang (*pose*) saat mencatat atau menoleh, serta kepadatan banyak wajah dalam satu *frame* kelas, sedangkan `S3 Illumination Extreme` (*Recall* **0,8061**) menggambarkan dampak pencahayaan kontras dari jendela ruang kelas.

Pengujian ketahanan jangka panjang (*15-minute CPU soak test*, `Stage 4A`), pengujian latensi terisolasi ArcFace `w600k_mbf.onnx` (`Stage 5B`), evaluasi pelacakan `deep-sort-realtime` (`Stage 5D`), serta simulasi skala piksel jarak ruang kelas (`Stage 5E` *Part A*) dirangkum pada Table 3.

Table 3. Actual CPU soak test (Stage 4A), ArcFace latency (Stage 5B), tracking (Stage 5D), and offline pixel-scale evaluation (Stage 5E)

| Benchmark Stage | Test Scope | Key Measured Metrics | Status |
|---|---|---|---|
| Stage 4A (`soak_cpu_15m`) | 14.726 *frame* (1920×1080, 924,88 detik, `onnxruntime_cpu`) | Preview **15,92 FPS**; AI **3,45 FPS**; Deteksi 288,50 ms; Mean RAM **193,36 MB** (p95: 225,23 MB; *slope*: -1,39 MB/menit) | Stabil (0 *non-finite*) |
| Stage 5B (`w600k_mbf.onnx`) | 150 sampel sintetis `buffalo_sc` (ORT CPU 2-thread FP32) | Mean **21,47 ms**; Median **18,57 ms**; p95 **31,91 ms** (est. **46,58 FPS**); RSS *peak* **80,97 MB** | PASS (CPU Mode) |
| Stage 5D (`deep-sort-realtime`) | Oklusi singkat 3–14 *frame*, *re-entry* jeda 5 *frame* (hingga $\Delta x = 120$ px), lintas 2–3 objek | ID terjaga (`id_preserved_same: true`, 0 *duplicate frames*) pada oklusi 3–14 *frame*; p95 **1,09–1,76 ms** ($<10$ ms) | PASS (6/6 *gates* `K5D-1`..`K5D-6`) |
| Stage 5E (`eval_stage5e_quality_offline`, *Part A*) | Simulasi skala piksel wajah 1080p (30 sampel/level) | `sim_2m_mid_140px`: **100,0%** (30/30); `sim_3m_far_90px`: **93,33%** (28/30); `sim_gt3m_60px`: **76,67%** (23/30); `sim_sub48_36px`: **6,67%** (2/30) | PASS *Part A* (*Part B* fisik 1–3 m ditunda) |

Hasil Table 3 membuktikan tiga hal utama. Pertama (`Stage 4A` & `Stage 5B`), pemisahan *thread* penarik *frame* dan pekerja inferensi melalui `LifoQueue(maxsize=1)` mampu mempertahankan kelancaran tampilan *preview* di angka **15,92 FPS** tanpa kebocoran memori (tren RAM `-1,39 MB/menit`), dengan latensi ekstraksi *embedding* ArcFace rata-rata **21,47 ms** pada CPU. Kedua (`Stage 5D`), pelacak `deep-sort-realtime 1.3.2` (`max_age=15, n_init=3, nn_budget=30`) mempertahankan kontinuitas ID tanpa duplikasi saat terjadi oklusi singkat 3 hingga 14 *frame* maupun pergeseran posisi *re-entry* hingga 120 piksel, dengan beban komputasi pelacakan p95 di bawah **1,76 ms**. Ketiga (`Stage 5E`), simulasi *offline* skala piksel menunjukkan bahwa detektor tetap sangat andal pada wajah berukuran $\ge 90\text{ px}$ (simulasi jarak hingga ~3 meter, **93,33%–100%**), mulai menurun pada ukuran ~60 px (**76,67%**), dan turun tajam di bawah 48 px (**6,67%**), yang menjadi batas empiris penempatan kamera depan kelas terhadap baris bangku paling belakang. Selain itu, mekanisme *Dual-Tier Cooldown* berperan mencegah pencatatan berulang selama santri duduk menghadap kamera pada jam pelajaran yang sama.

### Uji Fungsional Black-Box dan Pembahasan Komparatif

Pengujian *black-box* terhadap integrasi layanan pasca-perbaikan *startup* port `8000` mengonfirmasi bahwa seluruh komponen dapat dijalankan serentak: `GET http://127.0.0.1:8000/health` mengembalikan status `200 OK` (`{"status":"healthy"}`), `POST /api/v1/auth/login` aktif merespons permintaan autentikasi (`401` untuk *payload* kosong), *Web Dashboard* React (`localhost:5173`) merespons `200 OK`, layanan CV Lab (`127.0.0.1:8765`) aktif pada mode `lab_active` dengan kamera terinisialisasi, serta *port forwarding* `adb reverse tcp:8000 tcp:8000` terhubung ke perangkat uji Android.

Dibandingkan dengan penelitian sebelumnya, arsitektur PPSALSAMA memberikan peningkatan struktural yang jelas. Berbeda dari Sulistyo et al. [1] (8,2 FPS, 6 subjek tertutup) dan Widyani et al. [4] (0,67 detik/citra), PPSALSAMA mempertahankan *preview* **15,92 FPS** dengan latensi *embedding* **21,47 ms** pada CPU *edge* berkat kombinasi *Tracking-by-Detection* terpisah [14] dan arsitektur *non-blocking* [18]. Berbeda dari prototipe lokal [2], [5], [6] maupun sistem pesantren berbasis web tunggal [7] dan sistem Android yang bergantung pada API awan [8], PPSALSAMA menyatukan *edge inference* lokal terisolasi (sejalan dengan prinsip efisiensi *edge* pada [15], [16], [28], [29]) dengan basis data PostgreSQL 18 terpusat, antarmuka pemantauan web dan seluler pendukung, serta lapisan pengawasan manusia (*human-in-the-loop*) berupa *audit log* dan validasi manual yang direkomendasikan oleh [19–22].

---

## Conclusion

Penelitian ini telah berhasil merancang, mengimplementasikan, dan mengevaluasi sistem presensi cerdas ruang kelas **PPSALSAMA** berbasis *edge computer vision* pada perangkat CPU hemat daya untuk presensi pasif peserta didik. Arsitektur *Dual-Daemon Thread* dengan `LifoQueue(maxsize=1)` dan layanan CV Lab terisolasi (`127.0.0.1:8765`) terbukti menjaga kestabilan aliran video pada 15,92 FPS dengan konsumsi memori rata-rata 193,36 MB selama uji ketahanan 15 menit pada prosesor Intel Core i3-N305. Detektor YOLOv8n mencapai *Precision* 0,9643, *Recall* 0,7599, dan F1-Score 0,8500 pada subset WIDER FACE, ekstraksi fitur ArcFace mencapai rata-rata latensi 21,47 ms, pelacakan Deep SORT mempertahankan ID pada oklusi 3–14 *frame* (p95 1,09–1,76 ms), dan evaluasi skala piksel menunjukkan tingkat deteksi 93,33%–100% hingga simulasi jarak ~3 meter ($\ge 90$ px).

Keterbatasan penelitian ini adalah bahwa evaluasi jarak fisik 1–3 meter di ruang kelas nyata (`Stage 5E Part B`), pengukuran *TAR/FAR* pengenalan identitas santri secara langsung pada kondisi kelas aktual, serta pengujian *anti-spoofing* aktif belum dilakukan dan masih berstatus tertunda. Penelitian selanjutnya disarankan untuk melakukan perekaman video uji langsung di dalam ruang kelas (dengan kamera terpasang di bagian depan kelas menghadap seluruh santri) guna mengukur performa deteksi wajah baris belakang, oklusi bangku/kepala, dan pencahayaan jendela ruang kelas secara empiris dengan pencatatan log otomatis, menambahkan modul *anti-spoofing* aktif pada CV Lab, serta mengembangkan fitur presensi lokasi guru berbasis *GPS geofencing* Haversine [30] pada aplikasi seluler sebagai perluasan ekosistem.

---

## Acknowledgement

Penulis mengucapkan terima kasih kepada pengelola dan tim teknis Pondok Pesantren Salafiyah Safi'iyah Miftahul Jannah Al-Hasaniyah serta Program Studi Teknik Informatika, Fakultas Teknik, Universitas Islam Madura atas dukungan fasilitas pengujian perangkat keras dan masukan selama pengembangan sistem ini.

---

## References

[1] D. A. Sulistyo, L. Farokhah, E. T. Bantug, and R. T. Alegado, "Real-Time Multi-Face Detection for Automated Attendance Management Using YOLOv8," *Jurnal RESTI (Rekayasa Sistem dan Teknologi Informasi)*, vol. 10, no. 5, pp. 1381–1392, Oct. 2026, doi: 10.29207/resti.v10i5.7544.  
[2] A. H. Wafi, H. Setiawan, and Suprianto, "Implementasi Sistem Absensi Siswa Real-Time di Kelas Menggunakan YOLOv8 dan Pengenalan Wajah," *JATI (Jurnal Mahasiswa Teknik Informatika)*, vol. 9, no. 5, pp. 8430–8436, Oct. 2025.  
[3] F. Satria, D. Hamdhana, and L. Rosnita, "Sistem Presensi Mahasiswa Berbasis Pengenalan Wajah Real-Time dengan Deteksi Anti-Spoofing Menggunakan YOLOv8 dan ArcFace," *JURIKOM (Jurnal Riset Komputer)*, vol. 13, no. 1, pp. 441–450, Feb. 2026, doi: 10.30865/jurikom.v13i1.9502.  
[4] S. P. Widyani, Suroso, and A. Taqwa, "Real-Time Student Attendance Recognition Using a Centroid Based MTCNN–ArcFace Framework," *Edumatic: Jurnal Pendidikan Informatika*, vol. 10, no. 2, pp. 360–369, Aug. 2026, doi: 10.29408/edumatic.v10i2.35448.  
[5] A. S. Lateef and M. Y. Kamil, "Effortless Student Attendance: A Smart Human-Computer Interactive System Using Real Time Facial Recognition," *An-Najah University Journal for Research - A (Natural Sciences)*, vol. 39, no. 2, pp. 213–224, Aug. 2025, doi: 10.35552/anujr.a.39.2.2377.  
[6] E. D. Handoyo, S. Santoso, and R. A. Nathasya, "Performance of Face Recognition Machine Learning Algorithms in Attendance Recording System with Limited Training Data," *Journal of Innovative Image Processing*, vol. 7, no. 3, pp. 707–724, Sep. 2025, doi: 10.36548/jiip.2025.3.008.  
[7] A. Nur, N. Pakaya, B. Ahaliki, L. Hadjaratie, and R. Yusuf, "Sistem Informasi Presensi Menggunakan Face Recognition dan Administrasi SPP Berbasis Web (Studi Kasus: Pondok Pesantren Wahdah Islamiyah Bone Bolango)," *DIFFUSION: Journal of System and Information Technology*, vol. 4, no. 2, pp. 143–150, Jul. 2024.  
[8] M. F. Akbar, F. Annas, L. Efriyanti, and Supriadi, "Implementing an Android-based facial biometric attendance system in a resource-constrained school: Validity, practicality and effectiveness evidence," *Jurnal Pendidikan Teknologi Kejuruan*, vol. 9, no. 1, pp. 21–46, Feb. 2026, doi: 10.24036/jptk.v9i1.48623.  
[9] K. P. N. Jayasekara, B. N. K. Wickramaarachchi, R. V. B. Rajasinghe, S. N. Edirisinghe, S. H. K. I. Senarathna, and K. P. D. M. Gunasekara, "Smart Classroom Attendance Automation via Deep Learning Facial Recognition," *Journal of Research Technology and Engineering*, vol. 7, no. 1, pp. 62–75, Jan. 2026.  
[10] H. L. Gururaj, B. C. Soundarya, S. Priya, J. Shreyas, and F. Flammini, "A Comprehensive Review of Face Recognition Techniques, Trends, and Challenges," *IEEE Access*, vol. 12, pp. 107903–107926, Jul. 2024, doi: 10.1109/ACCESS.2024.3424933.  
[11] M. L. Ali and Z. Zhang, "The YOLO Framework: A Comprehensive Review of Evolution, Applications, and Benchmarks in Object Detection," *Computers*, vol. 13, no. 12, p. 336, Dec. 2024, doi: 10.3390/computers13120336.  
[12] Z. Hua, K. Aranganadin, C.-C. Yeh, X. Hai, C.-Y. Huang, T.-C. Leung, H.-Y. Hsu, Y.-C. Lan, and M.-C. Lin, "A Benchmark Review of YOLO Algorithm Developments for Object Detection," *IEEE Access*, vol. 13, pp. 123515–123545, Jul. 2025, doi: 10.1109/ACCESS.2025.3586673.  
[13] Z. Guan, Z. Wang, G. Zhang, L. Li, M. Zhang, Z. Shi, and N. Jiang, "Multi-object tracking review: retrospective and emerging trend," *Artificial Intelligence Review*, vol. 58, p. 235, May 2025, doi: 10.1007/s10462-025-11212-y.  
[14] L. V. Ma, J. Hu, W. Cheng, U. Fatima, and M. Jeon, "Beyond the survey: a systematic empirical study of detection and association in visual MOT," *Artificial Intelligence Review*, Oct. 2026, doi: 10.1007/s10462-026-11713-4.  
[15] E. O. Abiodun, O. I. Abiodun, M. Alawida, B. A. Shawar, and A. Mehmood, "LaED: a novel lightweight, edge-aware and explainable deep learning model for privacy-preserving facial attendance tracking in resource-constrained educational environments," *Scientific Reports*, vol. 16, p. 15215, 2026, doi: 10.1038/s41598-026-42051-8.  
[16] C. Contoli, M. Di Felice, A. Aloisi, L. Donatiello, G. Marfia, and M. Roccetti, "The Edge-to-Cloud Continuum: Latency, Energy, and Accuracy Trade-Offs in Computer Vision Applications," *IEEE Access*, vol. 12, 2024.  
[17] F. Lubwama, J. Mubiru, and R. Ssemwogerere, "Lightweight Deep Learning Object Detection for Resource-Constrained Edge Vision Systems," *Sensors*, vol. 25, 2025.  
[18] H. Jung and B. Kim, "Resilient Edge-IVA: Perception-Aware Adaptive Control for Stable Real-Time Analytics on Resource-Constrained Devices," *Applied Sciences*, vol. 16, p. 5984, Jun. 2026, doi: 10.3390/app16125984.  
[19] D. Sele and M. Chugunova, "Putting a human in the loop: Increasing uptake, but decreasing accuracy of automated decision-making," *PLOS ONE*, vol. 19, no. 2, p. e0298037, Feb. 2024, doi: 10.1371/journal.pone.0298037.  
[20] U. Agudo, K. G. Liberal, M. Arrese, and H. Matute, "The impact of AI errors in a human-in-the-loop process," *Cognitive Research: Principles and Implications*, vol. 9, p. 1, 2024, doi: 10.1186/s41235-023-00529-3.  
[21] M. Vaccaro, A. Almaatouq, and T. Malone, "When combinations of humans and AI are useful: A systematic review and meta-analysis," *Nature Human Behaviour*, vol. 8, pp. 2293–2303, Dec. 2024, doi: 10.1038/s41562-024-02024-1.  
[22] M. Langer, K. Baum, and N. Schlicker, "Effective Human Oversight of AI-Based Systems: A Signal Detection Perspective on the Detection of Inaccurate and Unfair Outputs," *Minds and Machines*, vol. 35, p. 1, 2025, doi: 10.1007/s11023-024-09701-0.  
[23] J. Deng, J. Guo, N. Xue, and S. Zafeiriou, "ArcFace: Additive Angular Margin Loss for Deep Face Recognition," in *Proceedings of the IEEE/CVF Conference on Computer Vision and Pattern Recognition (CVPR)*, Jun. 2019, pp. 4690–4699.  
[24] S. Chen, Y. Liu, X. Gao, and Z. Han, "MobileFaceNets: Efficient CNNs for Accurate Real-Time Face Verification on Mobile Devices," *arXiv preprint arXiv:1804.07573*, 2018.  
[25] N. Wojke, A. Bewley, and D. Paulus, "Simple Online and Realtime Tracking with a Deep Association Metric," *arXiv preprint arXiv:1703.07402*, Mar. 2017.  
[26] S. Yang, P. Luo, C. C. Loy, and X. Tang, "WIDER FACE: A Face Detection Benchmark," in *Proceedings of the IEEE Conference on Computer Vision and Pattern Recognition (CVPR)*, Jun. 2016, pp. 5525–5533.  
[27] Z. Ren, X. Liu, J. Xu, Y. Zhang, and M. Fang, "LittleFaceNet: A Small-Sized Face Recognition Method Based on RetinaFace and AdaFace," *Journal of Imaging*, vol. 11, no. 1, p. 24, Jan. 2025, doi: 10.3390/jimaging11010024.  
[28] K. Gkrispanis, N. Gkalelis, and V. Mezaris, "Filter-Pruning of Lightweight Face Detectors Using a Geometric Median Criterion," in *Proceedings of the IEEE/CVF Winter Conference on Applications of Computer Vision Workshops (WACVW)*, Jan. 2024, pp. 280–289.  
[29] R. E. Aydoğan, F. Sapundzhi, B. Çiftçi, Ö. Boğazkesenli, and S. Georgiev, "Facial Identification and Attendance Infrastructure for Adaptive Smart Classrooms: An Edge Prototype and Open-Set Benchmark," *Engineering Proceedings*, vol. 167, no. 1, p. 10, Nov. 2026, doi: 10.3390/engproc2026167010.  
[30] J. H. Putra and Dani, "Design and Development of a Camera and GPS-Based Attendance System Using Geofencing Haversine Method," *Bit-Tech (Binary Digital - Technology)*, vol. 9, no. 2, pp. 1968–1978, Dec. 2026, doi: 10.32877/bt.v8i3.4215.
