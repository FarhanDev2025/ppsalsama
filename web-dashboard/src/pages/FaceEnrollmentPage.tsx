// web-dashboard/src/pages/FaceEnrollmentPage.tsx
// REGISTRASI WAJAH AI BIOMETRIK PRESISI TINGGI (face-api.js)
// 4 ATURAN KETAT SINKRON WEB & MOBILE:
// 1. Sudut Kepala Lurus (Euler Angles): rotX, rotY, dan rotZ wajib dalam rentang -5° s/d +5°.
// 2. Mata Terbuka: Probabilitas mata kiri dan kanan terbuka wajib > 0.85 (85%).
// 3. Jarak Wajah ke Kamera (Proximity): Bounding box wajah wajib menutupi minimal 60% area oval/frame.
// 4. Hold Timer 3.0 Detik: Pengguna wajib mempertahankan kondisi sempurna selama 3.0 detik penuh (3000ms) tanpa bergerak.

import React, { useState, useEffect, useRef, useCallback } from 'react';
import {
  ScanFace,
  CheckCircle2,
  XCircle,
  AlertTriangle,
  RefreshCw,
  ShieldCheck,
  Trash2,
  ArrowLeft,
  Camera,
  Search,
  UserCheck,
  Sparkles,
} from 'lucide-react';
import { api, getApiBaseUrl, handleUnauthorized } from '../services/api';
import type { Santri } from '../types';

// ── Konstanta 4 Aturan Biometrik Ketat ──
const MAX_EULER_ANGLE_DEG = 5.0;        // Aturan 1: Toleransi rotX, rotY, rotZ maksimal -5° s/d +5°
const MIN_EYE_OPEN_PROB = 0.85;         // Aturan 2: Probabilitas mata kiri & kanan terbuka > 0.85
const MIN_PROXIMITY_COVERAGE = 0.60;    // Aturan 3: Bounding box wajah minimal 60% dari area oval/frame
const HOLD_DURATION_MS = 3000;          // Aturan 4: Hold timer 3.0 detik (3000 ms) penuh

// ── Lazy-load face-api.js agar tidak memblokir bundle utama ──
// @ts-ignore
let faceapi: any = null;
let faceApiLoaded = false;
let faceApiLoading = false;
const faceApiListeners: Array<() => void> = [];

async function loadFaceApi(): Promise<any> {
  if (faceApiLoaded && faceapi) return faceapi;
  if (faceApiLoading) {
    return new Promise((resolve) => {
      faceApiListeners.push(() => resolve(faceapi));
    });
  }
  faceApiLoading = true;
  try {
    const mod = await import('@vladmandic/face-api');
    faceapi = mod.default || mod;
    const MODEL_URL = '/models';
    await Promise.all([
      faceapi.nets.tinyFaceDetector.loadFromUri(MODEL_URL),
      faceapi.nets.faceLandmark68TinyNet.loadFromUri(MODEL_URL),
      faceapi.nets.faceExpressionNet.loadFromUri(MODEL_URL),
    ]);
    faceApiLoaded = true;
    faceApiListeners.forEach((cb) => cb());
    faceApiListeners.length = 0;
    return faceapi;
  } catch (err) {
    faceApiLoading = false;
    console.error('Gagal load face-api:', err);
    throw err;
  }
}

// ── Konfigurasi Tahap Akuisisi Presisi Tinggi ──
interface StageConfig {
  id: number;
  title: string;
  shortTitle: string;
  instruction: string;
  holdText: string;
}

const STAGES: StageConfig[] = [
  {
    id: 0,
    title: 'Tampak Depan Tegak Lurus (Presisi Biometrik)',
    shortTitle: 'Frontal Presisi',
    instruction:
      'Dekatkan wajah (>= 60% oval), buka kedua mata (> 85%), dan tegakkan kepala lurus sempurna (rotX, rotY, rotZ ±5°) selama 3.0 detik.',
    holdText: 'Pertahankan posisi sempurna (3.0 detik)...',
  },
];

// ── Fungsi Jarak Euclidean 2 Titik ──
function dist2D(a: { x: number; y: number }, b: { x: number; y: number }): number {
  const dx = a.x - b.x;
  const dy = a.y - b.y;
  return Math.sqrt(dx * dx + dy * dy);
}

// ── ATURAN 1: Hitung Sudut Euler (rotX / Pitch, rotY / Yaw, rotZ / Roll) dari 68 Landmarks ──
function estimateEulerAnglesFromLandmarks(landmarks: any): {
  rotX: number;
  rotY: number;
  rotZ: number;
} {
  if (!landmarks || !landmarks.positions || landmarks.positions.length < 68) {
    return { rotX: 99, rotY: 99, rotZ: 99 };
  }
  const pts = landmarks.positions;

  // 1. rotY (Yaw - Menoleh Kiri/Kanan): perbandingan jarak ujung hidung (30) ke tepi wajah kiri (0) & kanan (16)
  const earLeft = pts[0];
  const earRight = pts[16];
  const noseTip = pts[30];
  const leftDist = Math.abs(noseTip.x - earLeft.x);
  const rightDist = Math.abs(noseTip.x - earRight.x);
  const rotY =
    leftDist + rightDist > 0
      ? ((leftDist - rightDist) / (leftDist + rightDist)) * 45.0
      : 0.0;

  // 2. rotX (Pitch - Mendongak/Menunduk): posisi vertikal hidung (30) relatif terhadap garis alis (19,24) dan dagu (8)
  const chin = pts[8];
  const browMid = {
    x: (pts[19].x + pts[24].x) / 2.0,
    y: (pts[19].y + pts[24].y) / 2.0,
  };
  const faceVerticalH = chin.y - browMid.y;
  const noseRelY = faceVerticalH !== 0 ? (noseTip.y - browMid.y) / faceVerticalH : 0.5;
  const rotX = (noseRelY - 0.50) * 60.0;

  // 3. rotZ (Roll - Kemiringan Kepala): sudut garis penghubung pusat mata kiri (36..41) & mata kanan (42..47)
  const leftEyeCenter = {
    x: (pts[36].x + pts[39].x) / 2.0,
    y: (pts[36].y + pts[39].y) / 2.0,
  };
  const rightEyeCenter = {
    x: (pts[42].x + pts[45].x) / 2.0,
    y: (pts[42].y + pts[45].y) / 2.0,
  };
  // Pada koordinat landmark yang sudah di-mirror, pastikan dx positif dari mata kiri ke kanan layar
  const eyeDx = Math.abs(rightEyeCenter.x - leftEyeCenter.x);
  const eyeDy =
    rightEyeCenter.x >= leftEyeCenter.x
      ? rightEyeCenter.y - leftEyeCenter.y
      : leftEyeCenter.y - rightEyeCenter.y;
  const rotZ = eyeDx > 1e-4 ? Math.atan2(eyeDy, eyeDx) * (180.0 / Math.PI) : 0.0;

  return { rotX, rotY, rotZ };
}

// ── ATURAN 2: Hitung Probabilitas Mata Kiri & Kanan Terbuka (> 0.85) dari 68 Landmarks ──
function estimateEyeOpenProbabilities(landmarks: any): {
  leftEyeOpen: number;
  rightEyeOpen: number;
} {
  if (!landmarks || !landmarks.positions || landmarks.positions.length < 68) {
    return { leftEyeOpen: 0.0, rightEyeOpen: 0.0 };
  }
  const pts = landmarks.positions;

  // Eye Aspect Ratio (EAR) Mata 1 (indeks 36..41)
  const lVert1 = dist2D(pts[37], pts[41]);
  const lVert2 = dist2D(pts[38], pts[40]);
  const lHoriz = Math.max(1.0, dist2D(pts[36], pts[39]));
  const earLeft = (lVert1 + lVert2) / (2.0 * lHoriz);

  // Eye Aspect Ratio (EAR) Mata 2 (indeks 42..47)
  const rVert1 = dist2D(pts[43], pts[47]);
  const rVert2 = dist2D(pts[44], pts[46]);
  const rHoriz = Math.max(1.0, dist2D(pts[42], pts[45]));
  const earRight = (rVert1 + rVert2) / (2.0 * rHoriz);

  // Konversi EAR ke probabilitas bukaan mata [0.00 .. 0.99]
  // EAR <= 0.14 -> tertutup (0.0), EAR >= 0.24 -> terbuka jelas (> 0.85)
  const mapEarToProb = (ear: number): number => {
    const normalized = (ear - 0.13) / (0.245 - 0.13);
    return Math.max(0.0, Math.min(0.99, normalized));
  };

  return {
    leftEyeOpen: mapEarToProb(earLeft),
    rightEyeOpen: mapEarToProb(earRight),
  };
}

// ── ATURAN 3: Validasi Posisi & Proximity Wajah (Minimal 60% dari Area Oval/Frame) ──
function evaluateFaceOvalAndProximity(
  boxX: number,
  boxY: number,
  boxW: number,
  boxH: number,
  videoW: number,
  videoH: number
): { ok: boolean; proximityRatio: number; reason: string } {
  const ovalCX = videoW * 0.5;
  const ovalCY = videoH * 0.46;
  const ovalRX = videoW * 0.24; // Lebar oval = 48% lebar video
  const ovalRY = videoH * 0.36; // Tinggi oval = 72% tinggi video

  const ovalW = ovalRX * 2.0;
  const ovalH = ovalRY * 2.0;
  const ovalArea = Math.max(1.0, Math.PI * ovalRX * ovalRY);
  const faceArea = boxW * boxH;

  // Hitung rasio cakupan bounding box wajah terhadap area oval/frame
  const widthCoverage = boxW / ovalW;
  const heightCoverage = boxH / ovalH;
  const areaCoverage = faceArea / ovalArea;
  const proximityRatio = Math.max(areaCoverage, Math.min(widthCoverage, heightCoverage * 1.1));

  const faceCX = boxX + boxW / 2.0;
  const faceCY = boxY + boxH / 2.0;

  // 1. Cek apakah pusat wajah berada di tengah oval
  const dx = (faceCX - ovalCX) / ovalRX;
  const dy = (faceCY - ovalCY) / ovalRY;
  const distSq = dx * dx + dy * dy;
  if (distSq > 0.45) {
    return {
      ok: false,
      proximityRatio,
      reason: 'Posisikan wajah tepat di tengah oval panduan',
    };
  }

  // 2. ATURAN 3: Bounding box wajah wajib menutupi minimal 60% dari area oval/frame
  if (proximityRatio < MIN_PROXIMITY_COVERAGE) {
    return {
      ok: false,
      proximityRatio,
      reason: `Wajah terlalu jauh (${(proximityRatio * 100).toFixed(0)}%). Dekatkan wajah minimal 60% area oval!`,
    };
  }

  // 3. Cek jika terlalu dekat hingga keluar bingkai
  if (boxW > videoW * 0.78 || boxH > videoH * 0.92) {
    return {
      ok: false,
      proximityRatio,
      reason: 'Wajah terlalu dekat dengan lensa, mundurkan sedikit',
    };
  }

  return { ok: true, proximityRatio, reason: '' };
}

// ══════════════════════════════════════════════════════════════════
// KOMPONEN UTAMA
// ══════════════════════════════════════════════════════════════════

export const FaceEnrollmentPage: React.FC = () => {
  const [currentScreen, setCurrentScreen] = useState<'hub' | 'camera'>('hub');

  // ── State Data Santri & Tab ──
  const [santriList, setSantriList] = useState<Santri[]>([]);
  const [loadingList, setLoadingList] = useState(true);
  const [searchTerm, setSearchTerm] = useState('');
  const [activeTab, setActiveTab] = useState<'unregistered' | 'registered'>('unregistered');

  // ── Santri yang Sedang Diproses ──
  const [selectedSantri, setSelectedSantri] = useState<Santri | null>(null);
  const selectedSantriRef = useRef<Santri | null>(null);
  useEffect(() => {
    selectedSantriRef.current = selectedSantri;
  }, [selectedSantri]);

  const [isReenrolling, setIsReenrolling] = useState(false);

  // ── Kamera Fisik ──
  const videoRef = useRef<HTMLVideoElement>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const [cameraActive, setCameraActive] = useState(false);
  const [cameraReady, setCameraReady] = useState(false);
  const [cameraError, setCameraError] = useState<string | null>(null);

  // ── State Liveness & Auto-Capture ──
  const [currentStage, setCurrentStage] = useState<number>(0);
  const [capturedPhotos, setCapturedPhotos] = useState<Blob[]>([]);
  const [holdProgress, setHoldProgress] = useState<number>(0);
  const [stageSuccess, setStageSuccess] = useState<boolean>(false);
  const [flashActive, setFlashActive] = useState<boolean>(false);
  const [isCapturing, setIsCapturing] = useState<boolean>(false);

  // ── State Validasi 4 Aturan Ketat Real-time ──
  const [faceDetected, setFaceDetected] = useState(false);
  const [liveFeedback, setLiveFeedback] = useState<string>('Posisikan wajah di dalam oval');
  const [feedbackColor, setFeedbackColor] = useState<'green' | 'red' | 'yellow'>('yellow');
  const [faceApiReady, setFaceApiReady] = useState(false);
  const [faceApiError, setFaceApiError] = useState<string | null>(null);
  const [debugInfo, setDebugInfo] = useState<string>('');
  const [ruleStatus, setRuleStatus] = useState<{
    eulerOk: boolean;
    eyesOk: boolean;
    proximityOk: boolean;
    holdOk: boolean;
  }>({
    eulerOk: false,
    eyesOk: false,
    proximityOk: false,
    holdOk: false,
  });

  // Ref untuk detection loop & hold timer 3.0 detik & upload
  const detectionLoopRef = useRef<number | null>(null);
  const holdStartTimeRef = useRef<number | null>(null);
  const currentStageRef = useRef(0);
  const capturedPhotosRef = useRef<Blob[]>([]);
  const isCapturingRef = useRef(false);
  const stageSuccessRef = useRef(false);
  const isUploadingRef = useRef(false);
  const uploadAllSamplesRef = useRef<(photos: Blob[]) => Promise<void>>(async () => {});

  useEffect(() => {
    currentStageRef.current = currentStage;
  }, [currentStage]);
  useEffect(() => {
    capturedPhotosRef.current = capturedPhotos;
  }, [capturedPhotos]);
  useEffect(() => {
    isCapturingRef.current = isCapturing;
  }, [isCapturing]);
  useEffect(() => {
    stageSuccessRef.current = stageSuccess;
  }, [stageSuccess]);

  // ── Upload State ──
  const [isUploading, setIsUploading] = useState(false);
  const [uploadProgressText, setUploadProgressText] = useState('');
  const [uploadError, setUploadError] = useState<string | null>(null);

  // ── Toast Feedback ──
  const [feedback, setFeedback] = useState<{ type: 'success' | 'error'; message: string } | null>(
    null
  );

  const showToast = (type: 'success' | 'error', message: string) => {
    setFeedback({ type, message });
    setTimeout(() => setFeedback(null), 5000);
  };

  // ── Suara Shutter ──
  const playShutterSound = useCallback(() => {
    try {
      const AudioCtx = window.AudioContext || (window as any).webkitAudioContext;
      if (AudioCtx) {
        const ctx = new AudioCtx();
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.connect(gain);
        gain.connect(ctx.destination);
        osc.type = 'sine';
        osc.frequency.setValueAtTime(880, ctx.currentTime);
        gain.gain.setValueAtTime(0.15, ctx.currentTime);
        gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + 0.12);
        osc.start();
        osc.stop(ctx.currentTime + 0.12);
      }
    } catch (_) {}
  }, []);

  // ══════════════════════════════════════════════════════════════════
  // FETCH DAFTAR SANTRI
  // ══════════════════════════════════════════════════════════════════

  const fetchSantriList = useCallback(async () => {
    setLoadingList(true);
    try {
      const res = await api.get<any>('/santri/?per_page=100');
      let data: Santri[] = [];
      if (res && Array.isArray(res.data)) {
        data = res.data;
      } else if (res && res.data && Array.isArray(res.data.data)) {
        data = res.data.data;
      } else if (Array.isArray(res)) {
        data = res;
      }
      setSantriList(data);
    } catch (err) {
      console.error('Gagal fetch santri via api client:', err);
      try {
        const token = localStorage.getItem('access_token');
        const baseUrl = getApiBaseUrl();
        const directRes = await fetch(`${baseUrl}/santri/?per_page=100`, {
          headers: token ? { Authorization: `Bearer ${token}` } : {},
        });
        if (directRes.status === 401) {
          handleUnauthorized();
          return;
        }
        if (directRes.ok) {
          const json = await directRes.json();
          const items = Array.isArray(json.data) ? json.data : Array.isArray(json) ? json : [];
          setSantriList(items);
        }
      } catch (fallbackErr) {
        console.error('Fallback fetch juga gagal:', fallbackErr);
      }
    } finally {
      setLoadingList(false);
    }
  }, []);

  useEffect(() => {
    fetchSantriList();
  }, [fetchSantriList]);

  useEffect(() => {
    const handleFocus = () => fetchSantriList();
    const handleVisibility = () => {
      if (document.visibilityState === 'visible') fetchSantriList();
    };
    window.addEventListener('focus', handleFocus);
    document.addEventListener('visibilitychange', handleVisibility);
    return () => {
      window.removeEventListener('focus', handleFocus);
      document.removeEventListener('visibilitychange', handleVisibility);
    };
  }, [fetchSantriList]);

  // ══════════════════════════════════════════════════════════════════
  // LOAD face-api.js SAAT MASUK LAYAR KAMERA
  // ══════════════════════════════════════════════════════════════════

  useEffect(() => {
    if (currentScreen !== 'camera') return;
    if (faceApiLoaded) {
      setFaceApiReady(true);
      return;
    }
    setFaceApiReady(false);
    setFaceApiError(null);
    loadFaceApi()
      .then(() => setFaceApiReady(true))
      .catch((err) => setFaceApiError('Gagal memuat model AI: ' + String(err?.message || err)));
  }, [currentScreen]);

  // ══════════════════════════════════════════════════════════════════
  // KONTROL KAMERA FISIK
  // ══════════════════════════════════════════════════════════════════

  const startCamera = async () => {
    setCameraError(null);
    setCameraReady(false);
    if (!navigator.mediaDevices?.getUserMedia) {
      setCameraError('Browser tidak mendukung akses kamera.');
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { width: { ideal: 640 }, height: { ideal: 480 }, facingMode: 'user' },
        audio: false,
      });
      streamRef.current = stream;
      setCameraActive(true);
      if (videoRef.current) {
        videoRef.current.srcObject = stream;
        videoRef.current.onloadedmetadata = () => {
          videoRef.current
            ?.play()
            .then(() => setCameraReady(true))
            .catch(() => setCameraReady(true));
        };
      }
    } catch (err: any) {
      setCameraError('Kamera tidak terdeteksi atau izin belum diberikan. Aktifkan izin webcam.');
      setCameraActive(false);
      setCameraReady(false);
    }
  };

  const stopCamera = () => {
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    }
    if (videoRef.current) {
      videoRef.current.srcObject = null;
    }
    setCameraActive(false);
    setCameraReady(false);
  };

  useEffect(() => {
    if (currentScreen === 'camera' && streamRef.current && videoRef.current) {
      if (videoRef.current.srcObject !== streamRef.current) {
        videoRef.current.srcObject = streamRef.current;
        videoRef.current.onloadedmetadata = () => {
          videoRef.current
            ?.play()
            .then(() => setCameraReady(true))
            .catch(() => setCameraReady(true));
        };
      }
    }
  }, [currentScreen, cameraActive]);

  // ══════════════════════════════════════════════════════════════════
  // NAVIGASI ANTAR LAYAR
  // ══════════════════════════════════════════════════════════════════

  const handleSelectSantri = (santri: Santri, isReenroll = false) => {
    selectedSantriRef.current = santri;
    setSelectedSantri(santri);
    setIsReenrolling(isReenroll);
    setCapturedPhotos([]);
    capturedPhotosRef.current = [];
    setCurrentStage(0);
    currentStageRef.current = 0;
    setHoldProgress(0);
    setStageSuccess(false);
    stageSuccessRef.current = false;
    setIsCapturing(false);
    isCapturingRef.current = false;
    setIsUploading(false);
    isUploadingRef.current = false;
    setUploadError(null);
    setFaceDetected(false);
    setRuleStatus({ eulerOk: false, eyesOk: false, proximityOk: false, holdOk: false });
    setLiveFeedback('Posisikan wajah di dalam oval (>= 60% area oval)');
    setFeedbackColor('yellow');
    holdStartTimeRef.current = null;
    setCurrentScreen('camera');
    setTimeout(() => startCamera(), 150);
  };

  const handleBackToHub = (targetTab?: 'unregistered' | 'registered') => {
    if (detectionLoopRef.current) {
      cancelAnimationFrame(detectionLoopRef.current);
      detectionLoopRef.current = null;
    }
    stopCamera();
    setCapturedPhotos([]);
    capturedPhotosRef.current = [];
    setCurrentStage(0);
    currentStageRef.current = 0;
    setHoldProgress(0);
    setStageSuccess(false);
    stageSuccessRef.current = false;
    setIsCapturing(false);
    isCapturingRef.current = false;
    setIsReenrolling(false);
    setIsUploading(false);
    isUploadingRef.current = false;
    setUploadProgressText('');
    setUploadError(null);
    holdStartTimeRef.current = null;
    if (targetTab) setActiveTab(targetTab);
    setCurrentScreen('hub');
    fetchSantriList();
  };

  // ══════════════════════════════════════════════════════════════════
  // CAPTURE FRAME DARI VIDEO KE BLOB JPEG RESOLUSI TINGGI
  // ══════════════════════════════════════════════════════════════════

  const captureFrameBlob = async (): Promise<Blob> => {
    const video = videoRef.current;
    if (video && video.videoWidth > 0 && video.videoHeight > 0) {
      const canvas = document.createElement('canvas');
      canvas.width = video.videoWidth;
      canvas.height = video.videoHeight;
      const ctx = canvas.getContext('2d');
      if (ctx) {
        ctx.translate(canvas.width, 0);
        ctx.scale(-1, 1);
        ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
        return new Promise<Blob>((resolve) => {
          canvas.toBlob(
            (blob) => resolve(blob || new Blob([], { type: 'image/jpeg' })),
            'image/jpeg',
            0.95
          );
        });
      }
    }
    const canvas = document.createElement('canvas');
    canvas.width = 640;
    canvas.height = 480;
    return new Promise<Blob>((resolve) => {
      canvas.toBlob(
        (blob) => resolve(blob || new Blob([], { type: 'image/jpeg' })),
        'image/jpeg',
        0.95
      );
    });
  };

  // ══════════════════════════════════════════════════════════════════
  // UPLOAD SAMPEL BIOMETRIK KE BACKEND
  // ══════════════════════════════════════════════════════════════════

  const handleUploadAllSamples = async (photos: Blob[]) => {
    const santri = selectedSantriRef.current || selectedSantri;
    if (!santri) {
      showToast('error', 'Gagal memproses: Data santri tidak ditemukan.');
      return;
    }

    if (photos.length < 1) {
      showToast('error', 'Upload dibatalkan: Foto wajah belum terekam.');
      return;
    }

    isUploadingRef.current = true;
    setIsUploading(true);
    setUploadError(null);
    setUploadProgressText('Menyimpan Data Biometrik Presisi Tinggi ke Server...');

    if (detectionLoopRef.current) {
      cancelAnimationFrame(detectionLoopRef.current);
      detectionLoopRef.current = null;
    }
    stopCamera();

    try {
      const token = localStorage.getItem('access_token');
      const baseUrl = getApiBaseUrl();

      for (let i = 0; i < photos.length; i++) {
        setUploadProgressText(
          `Mengekstrak Vektor 512-d ArcFace (RGB 112x112) & Menyimpan ke PostgreSQL...`
        );

        const formData = new FormData();
        formData.append('file', photos[i], `face_frontal_${i}_${Date.now()}.jpg`);
        const uploadUrl = `${baseUrl}/face-enrollment/${santri.id}/upload?overwrite=true`;

        const res = await fetch(uploadUrl, {
          method: 'POST',
          headers: token ? { Authorization: `Bearer ${token}` } : {},
          body: formData,
        });

        if (res.status === 401) {
          handleUnauthorized();
          throw new Error('Sesi telah berakhir. Silakan login kembali.');
        }

        if (!res.ok) {
          const errData = await res.json().catch(() => ({}));
          throw new Error(errData.detail || 'Gagal menyimpan sampel biometrik wajah');
        }
      }

      setUploadProgressText('Data biometrik berhasil diverifikasi & disimpan!');
      showToast(
        'success',
        `🎉 Alhamdulillah! Biometrik wajah presisi tinggi ${santri.nama_lengkap} berhasil disimpan!`
      );

      setTimeout(() => {
        setIsUploading(false);
        isUploadingRef.current = false;
        setUploadProgressText('');
        handleBackToHub('registered');
      }, 600);
    } catch (err: any) {
      console.error('Error saat upload biometrik:', err);
      const errMsg = err.message || 'Gagal mengunggah sampel biometrik wajah ke server.';
      showToast('error', errMsg);
      setIsUploading(false);
      isUploadingRef.current = false;
      setUploadProgressText('');
      setUploadError(errMsg);
    }
  };

  uploadAllSamplesRef.current = handleUploadAllSamples;

  // ══════════════════════════════════════════════════════════════════
  // ENGINE DETEKSI WAJAH REAL-TIME (face-api.js)
  // IMPLEMENTASI 4 ATURAN KETAT:
  // 1. Sudut Euler (rotX, rotY, rotZ) dalam [-5°, +5°]
  // 2. Mata Kiri & Kanan Terbuka > 0.85
  // 3. Proximity Wajah >= 60% dari area oval
  // 4. Hold Timer 3.0 Detik (3000 ms) tanpa bergerak
  // ══════════════════════════════════════════════════════════════════

  const startDetectionLoop = useCallback(() => {
    if (!faceapi || !videoRef.current) return;

    const loop = async () => {
      if (isCapturingRef.current || stageSuccessRef.current || isUploadingRef.current) {
        detectionLoopRef.current = requestAnimationFrame(loop);
        return;
      }

      const video = videoRef.current;
      if (!video || video.paused || video.ended || video.videoWidth === 0) {
        detectionLoopRef.current = requestAnimationFrame(loop);
        return;
      }

      try {
        const detections = await faceapi
          .detectAllFaces(
            video,
            new faceapi.TinyFaceDetectorOptions({ inputSize: 320, scoreThreshold: 0.5 })
          )
          .withFaceLandmarks(true)
          .withFaceExpressions();

        const videoW = video.videoWidth;
        const videoH = video.videoHeight;

        if (!detections || detections.length === 0) {
          setFaceDetected(false);
          setLiveFeedback('Tidak ada wajah terdeteksi di dalam oval');
          setFeedbackColor('red');
          holdStartTimeRef.current = null;
          setHoldProgress(0);
          setRuleStatus({ eulerOk: false, eyesOk: false, proximityOk: false, holdOk: false });
          setDebugInfo('No face');
          detectionLoopRef.current = requestAnimationFrame(loop);
          return;
        }

        if (detections.length > 1) {
          setFaceDetected(true);
          setLiveFeedback('Terdeteksi lebih dari 1 wajah! Pastikan hanya 1 orang di kamera.');
          setFeedbackColor('red');
          holdStartTimeRef.current = null;
          setHoldProgress(0);
          setRuleStatus({ eulerOk: false, eyesOk: false, proximityOk: false, holdOk: false });
          detectionLoopRef.current = requestAnimationFrame(loop);
          return;
        }

        const det = detections[0];
        const box = det.detection.box;
        const landmarks = det.landmarks;

        // Mirror koordinat X karena video ditampilkan dengan scaleX(-1)
        const mirroredBoxX = videoW - (box.x + box.width);
        const mirroredLandmarks = {
          positions: landmarks.positions.map((p: any) => ({ x: videoW - p.x, y: p.y })),
        };

        // ── EVALUASI ATURAN 3: PROXIMITY (>= 60% Area Oval) ──
        const proxCheck = evaluateFaceOvalAndProximity(
          mirroredBoxX,
          box.y,
          box.width,
          box.height,
          videoW,
          videoH
        );
        const proximityOk = proxCheck.ok && proxCheck.proximityRatio >= MIN_PROXIMITY_COVERAGE;

        // ── EVALUASI ATURAN 1: SUDUT KEPALA LURUS (rotX, rotY, rotZ dalam -5° s/d 5°) ──
        const { rotX, rotY, rotZ } = estimateEulerAnglesFromLandmarks(mirroredLandmarks);
        const eulerOk =
          Math.abs(rotX) <= MAX_EULER_ANGLE_DEG &&
          Math.abs(rotY) <= MAX_EULER_ANGLE_DEG &&
          Math.abs(rotZ) <= MAX_EULER_ANGLE_DEG;

        // ── EVALUASI ATURAN 2: MATA KIRI & KANAN TERBUKA (> 0.85) ──
        const { leftEyeOpen, rightEyeOpen } = estimateEyeOpenProbabilities(mirroredLandmarks);
        const eyesOk = leftEyeOpen > MIN_EYE_OPEN_PROB && rightEyeOpen > MIN_EYE_OPEN_PROB;

        setDebugInfo(
          `rotX:${rotX.toFixed(1)}° rotY:${rotY.toFixed(1)}° rotZ:${rotZ.toFixed(1)}° | ` +
            `EyeL:${(leftEyeOpen * 100).toFixed(0)}% EyeR:${(rightEyeOpen * 100).toFixed(0)}% | ` +
            `Prox:${(proxCheck.proximityRatio * 100).toFixed(0)}%`
        );

        // Jika Aturan 3 (Proximity >= 60% & Posisi Oval) belum terpenuhi -> RESET TIMER
        if (!proximityOk) {
          setFaceDetected(true);
          setLiveFeedback(proxCheck.reason);
          setFeedbackColor('red');
          holdStartTimeRef.current = null;
          setHoldProgress(0);
          setRuleStatus({ eulerOk, eyesOk, proximityOk: false, holdOk: false });
          detectionLoopRef.current = requestAnimationFrame(loop);
          return;
        }

        // Jika Aturan 1 (Euler Angles -5° s/d 5°) belum terpenuhi -> RESET TIMER
        if (!eulerOk) {
          let angleHint = 'Tegakkan kepala lurus ke kamera (maks ±5°)';
          if (Math.abs(rotY) > MAX_EULER_ANGLE_DEG) {
            angleHint = `Hadapkan wajah lurus ke depan (rotY: ${rotY.toFixed(1)}°, batas ±5°)`;
          } else if (Math.abs(rotX) > MAX_EULER_ANGLE_DEG) {
            angleHint =
              rotX > 0
                ? `Angkat dagu sedikit agar kepala lurus (rotX: ${rotX.toFixed(1)}°, batas ±5°)`
                : `Turunkan dagu sedikit agar kepala lurus (rotX: ${rotX.toFixed(1)}°, batas ±5°)`;
          } else if (Math.abs(rotZ) > MAX_EULER_ANGLE_DEG) {
            angleHint = `Tegakkan kemiringan kepala (rotZ: ${rotZ.toFixed(1)}°, batas ±5°)`;
          }
          setFaceDetected(true);
          setLiveFeedback(angleHint);
          setFeedbackColor('yellow');
          holdStartTimeRef.current = null;
          setHoldProgress(0);
          setRuleStatus({ eulerOk: false, eyesOk, proximityOk: true, holdOk: false });
          detectionLoopRef.current = requestAnimationFrame(loop);
          return;
        }

        // Jika Aturan 2 (Mata Terbuka > 0.85) belum terpenuhi -> RESET TIMER
        if (!eyesOk) {
          setFaceDetected(true);
          setLiveFeedback(
            `Buka kedua mata dengan jelas (Kiri: ${(leftEyeOpen * 100).toFixed(0)}%, Kanan: ${(
              rightEyeOpen * 100
            ).toFixed(0)}%, wajib > 85%)`
          );
          setFeedbackColor('yellow');
          holdStartTimeRef.current = null;
          setHoldProgress(0);
          setRuleStatus({ eulerOk: true, eyesOk: false, proximityOk: true, holdOk: false });
          detectionLoopRef.current = requestAnimationFrame(loop);
          return;
        }

        // ── ATURAN 4: HOLD TIMER 3.0 DETIK PENUH (3000 ms) ──
        setFaceDetected(true);
        const now = Date.now();
        if (holdStartTimeRef.current === null) {
          holdStartTimeRef.current = now;
        }
        const elapsed = now - holdStartTimeRef.current;
        const progress = Math.min(1.0, elapsed / HOLD_DURATION_MS);
        const remainingSec = Math.max(0.0, (HOLD_DURATION_MS - elapsed) / 1000.0);

        setHoldProgress(progress);
        setRuleStatus({
          eulerOk: true,
          eyesOk: true,
          proximityOk: true,
          holdOk: progress >= 1.0,
        });
        setLiveFeedback(
          `Tahan posisi sempurna jangan bergerak... ${remainingSec.toFixed(1)} dtk (${(
            progress * 100
          ).toFixed(0)}%)`
        );
        setFeedbackColor('green');

        if (progress >= 1.0) {
          // ── AUTO-CAPTURE SETELAH 3.0 DETIK STABIL ──
          isCapturingRef.current = true;
          setIsCapturing(true);
          playShutterSound();
          setFlashActive(true);
          setTimeout(() => setFlashActive(false), 220);
          holdStartTimeRef.current = null;

          const blob = await captureFrameBlob();
          setStageSuccess(true);
          stageSuccessRef.current = true;

          const nextPhotos = [...capturedPhotosRef.current, blob];
          capturedPhotosRef.current = nextPhotos;
          setCapturedPhotos(nextPhotos);

          setLiveFeedback('✓ Akuisisi Biometrik 3.0 Detik Selesai! Menyimpan ke server...');
          setFeedbackColor('green');
          setTimeout(() => {
            uploadAllSamplesRef.current(nextPhotos);
          }, 350);
          return;
        }
      } catch (err) {
        console.warn('Detection error (dilanjutkan):', err);
      }

      detectionLoopRef.current = requestAnimationFrame(loop);
    };

    detectionLoopRef.current = requestAnimationFrame(loop);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [playShutterSound]);

  useEffect(() => {
    if (currentScreen !== 'camera' || !cameraReady || !faceApiReady) return;

    holdStartTimeRef.current = null;
    setHoldProgress(0);
    setFaceDetected(false);
    setLiveFeedback('Mempersiapkan sistem deteksi...');
    setFeedbackColor('yellow');

    startDetectionLoop();

    return () => {
      if (detectionLoopRef.current) {
        cancelAnimationFrame(detectionLoopRef.current);
        detectionLoopRef.current = null;
      }
    };
  }, [currentScreen, cameraReady, faceApiReady, startDetectionLoop]);

  const handleDeleteFace = async (santri: Santri) => {
    if (
      !window.confirm(`Yakin menghapus seluruh data biometrik wajah santri ${santri.nama_lengkap}?`)
    )
      return;
    try {
      await api.delete(`/face-enrollment/${santri.id}`);
      showToast('success', `Data biometrik ${santri.nama_lengkap} berhasil dihapus.`);
      await fetchSantriList();
    } catch (err: any) {
      showToast('error', err.message || 'Gagal menghapus data biometrik.');
    }
  };

  const filtered = santriList.filter((s) => {
    const q = searchTerm.toLowerCase();
    return (
      (s.nama_lengkap || '').toLowerCase().includes(q) ||
      (s.nis || '').toLowerCase().includes(q) ||
      (s.kelas_nama || '').toLowerCase().includes(q)
    );
  });
  const isFaceRegistered = (s: Santri) => Boolean(s.face_registered);
  const unregisteredList = filtered.filter((s) => !isFaceRegistered(s));
  const registeredList = filtered.filter((s) => isFaceRegistered(s));

  // ══════════════════════════════════════════════════════════════════
  // RENDER LAYAR 1: HUB PEMILIHAN SANTRI
  // ══════════════════════════════════════════════════════════════════

  if (currentScreen === 'hub') {
    return (
      <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
        {feedback && (
          <div
            style={{
              position: 'fixed',
              top: '20px',
              right: '24px',
              zIndex: 9999,
              backgroundColor: feedback.type === 'success' ? 'var(--emerald-800)' : '#dc2626',
              color: '#ffffff',
              padding: '12px 20px',
              borderRadius: 'var(--radius-md)',
              boxShadow: 'var(--shadow-lg)',
              display: 'flex',
              alignItems: 'center',
              gap: '10px',
              fontSize: '0.90rem',
              fontWeight: 700,
            }}
          >
            {feedback.type === 'success' ? <CheckCircle2 size={18} /> : <XCircle size={18} />}
            <span>{feedback.message}</span>
          </div>
        )}

        <div
          className="card"
          style={{
            padding: '24px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '16px',
          }}
        >
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', marginBottom: '4px' }}>
              <span
                style={{
                  width: '38px',
                  height: '38px',
                  borderRadius: 'var(--radius-md)',
                  backgroundColor: 'var(--emerald-100)',
                  color: 'var(--emerald-700)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                }}
              >
                <ScanFace size={22} />
              </span>
              <h2 style={{ fontSize: '1.30rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
                Registrasi Wajah AI Santri (e-KYC Presisi Tinggi)
              </h2>
            </div>
            <p style={{ fontSize: '0.86rem', color: 'var(--text-secondary)', margin: 0 }}>
              Validasi 4 aturan ketat: Sudut Kepala Lurus (±5°), Mata Terbuka (&gt; 85%), Jarak Wajah (&ge; 60% oval), &amp; Hold Timer 3.0 Detik.
            </p>
          </div>
          <button
            type="button"
            onClick={fetchSantriList}
            className="btn btn-secondary"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '6px' }}
          >
            <RefreshCw size={15} />
            <span>Sinkronkan Data</span>
          </button>
        </div>

        <div
          className="card"
          style={{
            padding: '16px 20px',
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'space-between',
            flexWrap: 'wrap',
            gap: '14px',
          }}
        >
          <div
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: '8px',
              backgroundColor: 'var(--bg-app)',
              padding: '9px 14px',
              borderRadius: 'var(--radius-md)',
              border: '1px solid var(--border-subtle)',
              width: '100%',
              maxWidth: '380px',
            }}
          >
            <Search size={16} color="var(--text-muted)" />
            <input
              type="text"
              placeholder="Cari nama, NIS, atau kelas santri..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
              style={{
                border: 'none',
                background: 'transparent',
                outline: 'none',
                width: '100%',
                fontSize: '0.86rem',
              }}
            />
          </div>

          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
            <button
              type="button"
              onClick={() => setActiveTab('unregistered')}
              className={`btn btn-sm ${activeTab === 'unregistered' ? 'btn-primary' : 'btn-secondary'}`}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                fontWeight: 700,
                padding: '9px 18px',
                fontSize: '0.86rem',
                backgroundColor: activeTab === 'unregistered' ? '#d97706' : undefined,
                color: activeTab === 'unregistered' ? '#ffffff' : undefined,
                borderColor: activeTab === 'unregistered' ? '#d97706' : undefined,
              }}
            >
              <AlertTriangle size={16} />
              <span>Belum Registrasi ({unregisteredList.length})</span>
            </button>

            <button
              type="button"
              onClick={() => setActiveTab('registered')}
              className={`btn btn-sm ${activeTab === 'registered' ? 'btn-primary' : 'btn-secondary'}`}
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                fontWeight: 700,
                padding: '9px 18px',
                fontSize: '0.86rem',
                backgroundColor: activeTab === 'registered' ? 'var(--emerald-700)' : undefined,
                color: activeTab === 'registered' ? '#ffffff' : undefined,
                borderColor: activeTab === 'registered' ? 'var(--emerald-700)' : undefined,
              }}
            >
              <CheckCircle2 size={16} />
              <span>Sudah Registrasi ({registeredList.length})</span>
            </button>
          </div>
        </div>

        <div className="card" style={{ padding: '0px', overflow: 'hidden' }}>
          <div className="table-responsive">
            <table className="table" style={{ width: '100%', borderCollapse: 'collapse' }}>
              <thead>
                <tr
                  style={{
                    backgroundColor: 'var(--bg-app)',
                    borderBottom: '1px solid var(--border-subtle)',
                  }}
                >
                  <th style={{ padding: '14px 20px', textAlign: 'left', fontSize: '0.78rem', color: 'var(--text-secondary)' }}>SANTRI</th>
                  <th style={{ padding: '14px 16px', textAlign: 'left', fontSize: '0.78rem', color: 'var(--text-secondary)' }}>NIS</th>
                  <th style={{ padding: '14px 16px', textAlign: 'left', fontSize: '0.78rem', color: 'var(--text-secondary)' }}>KELAS</th>
                  <th style={{ padding: '14px 16px', textAlign: 'left', fontSize: '0.78rem', color: 'var(--text-secondary)' }}>GENDER</th>
                  <th style={{ padding: '14px 16px', textAlign: 'left', fontSize: '0.78rem', color: 'var(--text-secondary)' }}>STATUS BIOMETRIK</th>
                  <th style={{ padding: '14px 20px', textAlign: 'center', fontSize: '0.78rem', color: 'var(--text-secondary)' }}>AKSI REGISTRASI</th>
                </tr>
              </thead>
              <tbody>
                {loadingList ? (
                  <tr>
                    <td colSpan={6} style={{ textAlign: 'center', padding: '40px' }}>
                      <div className="spinner" style={{ margin: '0 auto 10px' }} />
                      <span style={{ fontSize: '0.86rem', color: 'var(--text-secondary)' }}>
                        Memuat data santri...
                      </span>
                    </td>
                  </tr>
                ) : (activeTab === 'unregistered' ? unregisteredList : registeredList).length === 0 ? (
                  <tr>
                    <td colSpan={6} style={{ textAlign: 'center', padding: '44px 20px', color: 'var(--text-secondary)' }}>
                      <UserCheck size={40} style={{ margin: '0 auto 10px', color: 'var(--text-muted)' }} />
                      <div style={{ fontWeight: 700, fontSize: '0.95rem', color: 'var(--text-main)' }}>
                        {activeTab === 'unregistered'
                          ? 'Alhamdulillah! Semua santri sudah memiliki data biometrik wajah terdaftar.'
                          : 'Belum ada santri dengan data wajah terdaftar.'}
                      </div>
                    </td>
                  </tr>
                ) : (
                  (activeTab === 'unregistered' ? unregisteredList : registeredList).map((s) => (
                    <tr key={s.id} style={{ borderBottom: '1px solid var(--border-subtle)' }}>
                      <td style={{ padding: '14px 20px' }}>
                        <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                          <div
                            style={{
                              width: '38px',
                              height: '38px',
                              borderRadius: '50%',
                              backgroundColor: s.face_registered ? 'var(--emerald-100)' : '#fef3c7',
                              color: s.face_registered ? 'var(--emerald-800)' : '#d97706',
                              display: 'flex',
                              alignItems: 'center',
                              justifyContent: 'center',
                              fontWeight: 800,
                              fontSize: '0.95rem',
                            }}
                          >
                            {(String(s?.nama_lengkap || 'S').charAt(0).toUpperCase()) || 'S'}
                          </div>
                          <div>
                            <div style={{ fontWeight: 700, fontSize: '0.88rem', color: 'var(--text-main)' }}>
                              {s.nama_lengkap}
                            </div>
                            <div style={{ fontSize: '0.76rem', color: 'var(--text-secondary)' }}>
                              ID: #{s.id}
                            </div>
                          </div>
                        </div>
                      </td>
                      <td style={{ padding: '14px 16px', fontSize: '0.84rem', fontWeight: 600 }}>
                        {s.nis}
                      </td>
                      <td style={{ padding: '14px 16px' }}>
                        <span className="badge badge-emerald" style={{ fontSize: '0.76rem' }}>
                          {s.kelas_nama || 'Belum Ada'}
                        </span>
                      </td>
                      <td style={{ padding: '14px 16px', fontSize: '0.82rem', fontWeight: 600 }}>
                        {s.jenis_kelamin === 'laki-laki' ? 'Putra (L)' : 'Putri (P)'}
                      </td>
                      <td style={{ padding: '14px 16px' }}>
                        {s.face_registered ? (
                          <span
                            className="badge badge-emerald"
                            style={{
                              fontSize: '0.74rem',
                              padding: '4px 10px',
                              display: 'inline-flex',
                              alignItems: 'center',
                              gap: '4px',
                            }}
                          >
                            <CheckCircle2 size={12} /> Wajah Terdaftar
                          </span>
                        ) : (
                          <span
                            className="badge badge-gold"
                            style={{
                              fontSize: '0.74rem',
                              padding: '4px 10px',
                              display: 'inline-flex',
                              alignItems: 'center',
                              gap: '4px',
                            }}
                          >
                            <AlertTriangle size={12} /> Belum Terdaftar
                          </span>
                        )}
                      </td>
                      <td style={{ padding: '14px 20px', textAlign: 'center' }}>
                        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: '8px' }}>
                          {activeTab === 'unregistered' ? (
                            <button
                              type="button"
                              onClick={() => handleSelectSantri(s, false)}
                              className="btn btn-primary btn-sm"
                              style={{
                                display: 'inline-flex',
                                alignItems: 'center',
                                gap: '6px',
                                fontWeight: 700,
                                fontSize: '0.82rem',
                              }}
                            >
                              <Camera size={14} />
                              <span>Buka Kamera e-KYC</span>
                            </button>
                          ) : (
                            <>
                              <button
                                type="button"
                                onClick={() => {
                                  if (
                                    window.confirm(
                                      `Mulai registrasi ulang untuk ${s.nama_lengkap}? Data biometrik lama akan ditimpa.`
                                    )
                                  ) {
                                    handleSelectSantri(s, true);
                                  }
                                }}
                                className="btn btn-sm"
                                style={{
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '6px',
                                  fontWeight: 700,
                                  fontSize: '0.82rem',
                                  backgroundColor: '#2563eb',
                                  color: '#ffffff',
                                }}
                              >
                                <RefreshCw size={14} />
                                <span>Registrasi Ulang</span>
                              </button>
                              <button
                                type="button"
                                onClick={() => handleDeleteFace(s)}
                                className="btn btn-sm"
                                style={{
                                  display: 'inline-flex',
                                  alignItems: 'center',
                                  gap: '4px',
                                  fontWeight: 700,
                                  fontSize: '0.82rem',
                                  backgroundColor: '#dc2626',
                                  color: '#ffffff',
                                }}
                                title="Hapus Data Biometrik"
                              >
                                <Trash2 size={14} />
                              </button>
                            </>
                          )}
                        </div>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>
      </div>
    );
  }

  // ══════════════════════════════════════════════════════════════════
  // RENDER LAYAR 2: KAMERA LIVENESS e-KYC (4 ATURAN KETAT + 3.0s HOLD)
  // ══════════════════════════════════════════════════════════════════

  const activeStageConfig = STAGES[0];

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '20px' }}>
      {isUploading && (
        <div
          style={{
            position: 'fixed',
            top: 0,
            left: 0,
            right: 0,
            bottom: 0,
            backgroundColor: 'rgba(15, 23, 42, 0.92)',
            backdropFilter: 'blur(10px)',
            zIndex: 99999,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            gap: '16px',
            color: '#ffffff',
          }}
        >
          <div
            style={{
              width: '84px',
              height: '84px',
              borderRadius: '50%',
              backgroundColor: 'rgba(16, 185, 129, 0.25)',
              border: '3px solid #10b981',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: '0 0 35px rgba(16, 185, 129, 0.4)',
            }}
          >
            <RefreshCw size={40} className="animate-spin" color="#34d399" />
          </div>
          <div style={{ fontSize: '1.30rem', fontWeight: 800, textAlign: 'center' }}>
            Menyimpan Data Biometrik ke Database...
          </div>
          <div style={{ fontSize: '0.90rem', color: '#cbd5e1', textAlign: 'center', maxWidth: '440px' }}>
            {uploadProgressText ||
              'Menghasilkan vektor biometrik ArcFace dan memperbarui status registrasi...'}
          </div>
        </div>
      )}

      {uploadError && !isUploading && (
        <div
          style={{
            position: 'fixed',
            top: 0,
            left: 0,
            right: 0,
            bottom: 0,
            backgroundColor: 'rgba(15, 23, 42, 0.88)',
            backdropFilter: 'blur(8px)',
            zIndex: 99999,
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            gap: '16px',
            padding: '24px',
          }}
        >
          <div
            className="card"
            style={{
              maxWidth: '460px',
              width: '100%',
              padding: '24px',
              textAlign: 'center',
              border: '1.5px solid #ef4444',
              backgroundColor: '#0f172a',
              color: '#ffffff',
            }}
          >
            <div
              style={{
                width: '60px',
                height: '60px',
                borderRadius: '50%',
                backgroundColor: 'rgba(239, 68, 68, 0.2)',
                color: '#ef4444',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                margin: '0 auto 16px',
              }}
            >
              <AlertTriangle size={32} />
            </div>
            <h3 style={{ fontSize: '1.2rem', fontWeight: 800, marginBottom: '8px', color: '#ffffff' }}>
              Gagal Menyimpan Sampel Wajah
            </h3>
            <p style={{ fontSize: '0.86rem', color: '#cbd5e1', lineHeight: 1.5, marginBottom: '20px' }}>
              {uploadError}
            </p>
            <div style={{ display: 'flex', gap: '10px', justifyContent: 'center' }}>
              <button
                type="button"
                onClick={() => handleBackToHub()}
                className="btn btn-secondary"
                style={{ fontSize: '0.86rem' }}
              >
                Kembali ke Hub
              </button>
              <button
                type="button"
                onClick={() => handleUploadAllSamples(capturedPhotosRef.current)}
                className="btn btn-primary"
                style={{
                  fontSize: '0.86rem',
                  display: 'inline-flex',
                  alignItems: 'center',
                  gap: '6px',
                }}
              >
                <RefreshCw size={15} />
                <span>Coba Upload Ulang</span>
              </button>
            </div>
          </div>
        </div>
      )}

      {feedback && (
        <div
          style={{
            position: 'fixed',
            top: '20px',
            right: '24px',
            zIndex: 9999,
            backgroundColor: feedback.type === 'success' ? 'var(--emerald-800)' : '#dc2626',
            color: '#ffffff',
            padding: '12px 20px',
            borderRadius: 'var(--radius-md)',
            boxShadow: 'var(--shadow-lg)',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
            fontSize: '0.90rem',
            fontWeight: 700,
          }}
        >
          {feedback.type === 'success' ? <CheckCircle2 size={18} /> : <XCircle size={18} />}
          <span>{feedback.message}</span>
        </div>
      )}

      {/* Top Bar */}
      <div
        className="card"
        style={{
          padding: '16px 24px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '12px',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '14px' }}>
          <button
            type="button"
            onClick={() => handleBackToHub()}
            className="btn btn-secondary btn-sm"
            style={{ display: 'inline-flex', alignItems: 'center', gap: '6px', fontWeight: 700 }}
          >
            <ArrowLeft size={16} />
            <span>Kembali ke Hub Santri</span>
          </button>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
              <h3 style={{ fontSize: '1.15rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
                {selectedSantri?.nama_lengkap}
              </h3>
              {isReenrolling ? (
                <span
                  className="badge"
                  style={{
                    backgroundColor: '#fef3c7',
                    color: '#b45309',
                    border: '1px solid #f59e0b',
                    fontSize: '0.72rem',
                  }}
                >
                  Registrasi Ulang
                </span>
              ) : (
                <span className="badge badge-emerald" style={{ fontSize: '0.72rem' }}>
                  Pendaftaran Baru
                </span>
              )}
            </div>
            <p style={{ fontSize: '0.78rem', color: 'var(--text-secondary)', margin: '2px 0 0 0' }}>
              NIS: {selectedSantri?.nis} • Kelas: {selectedSantri?.kelas_nama || '-'}
            </p>
          </div>
        </div>
        <span
          className="badge badge-emerald"
          style={{
            padding: '6px 12px',
            fontSize: '0.76rem',
            fontWeight: 700,
            display: 'inline-flex',
            alignItems: 'center',
            gap: '4px',
          }}
        >
          <Sparkles size={13} /> 4 ATURAN KETAT • HOLD 3.0 DETIK
        </span>
      </div>

      {cameraError && (
        <div
          style={{
            backgroundColor: '#fffbeb',
            border: '1px solid #f59e0b',
            borderRadius: 'var(--radius-md)',
            padding: '12px 16px',
            color: '#92400e',
            fontSize: '0.84rem',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
          }}
        >
          <AlertTriangle size={18} color="#d97706" />
          <span>{cameraError}</span>
        </div>
      )}

      {!faceApiReady && !faceApiError && currentScreen === 'camera' && (
        <div
          style={{
            backgroundColor: '#ecfdf5',
            border: '1px solid var(--emerald-500)',
            borderRadius: 'var(--radius-md)',
            padding: '12px 16px',
            color: 'var(--emerald-800)',
            fontSize: '0.84rem',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
          }}
        >
          <RefreshCw size={18} className="animate-spin" />
          <span>Memuat model AI deteksi wajah... (sekali load, ~2-5 detik)</span>
        </div>
      )}

      {faceApiError && (
        <div
          style={{
            backgroundColor: '#fef2f2',
            border: '1px solid #fca5a5',
            borderRadius: 'var(--radius-md)',
            padding: '12px 16px',
            color: '#b91c1c',
            fontSize: '0.84rem',
            display: 'flex',
            alignItems: 'center',
            gap: '10px',
          }}
        >
          <XCircle size={18} />
          <span>{faceApiError}</span>
        </div>
      )}

      {/* Main Grid */}
      <div style={{ display: 'grid', gridTemplateColumns: '1.35fr 1fr', gap: '24px' }}>
        {/* Kamera Viewfinder */}
        <div
          style={{
            backgroundColor: '#020617',
            borderRadius: 'var(--radius-xl)',
            overflow: 'hidden',
            border: `2px solid ${
              feedbackColor === 'green'
                ? 'rgba(16, 185, 129, 0.75)'
                : feedbackColor === 'red'
                  ? 'rgba(220, 38, 38, 0.75)'
                  : 'rgba(245, 158, 11, 0.55)'
            }`,
            position: 'relative',
            height: '490px',
            display: 'flex',
            flexDirection: 'column',
            alignItems: 'center',
            justifyContent: 'center',
            boxShadow: 'var(--shadow-lg)',
            transition: 'border-color 0.3s ease',
          }}
        >
          <video
            ref={videoRef}
            autoPlay
            playsInline
            muted
            style={{
              position: 'absolute',
              top: 0,
              left: 0,
              width: '100%',
              height: '100%',
              objectFit: 'cover',
              transform: 'scaleX(-1)',
              display: cameraActive ? 'block' : 'none',
              zIndex: 1,
            }}
          />

          {flashActive && (
            <div
              style={{
                position: 'absolute',
                top: 0,
                left: 0,
                right: 0,
                bottom: 0,
                backgroundColor: 'rgba(255, 255, 255, 0.85)',
                zIndex: 25,
                pointerEvents: 'none',
              }}
            />
          )}

          {/* Top HUD */}
          <div
            style={{
              position: 'absolute',
              top: '16px',
              left: '20px',
              right: '20px',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              zIndex: 10,
            }}
          >
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '8px',
                backgroundColor: 'rgba(0, 0, 0, 0.65)',
                padding: '6px 14px',
                borderRadius: 'var(--radius-full)',
                backdropFilter: 'blur(8px)',
                border: '1px solid rgba(255, 255, 255, 0.15)',
              }}
            >
              <span
                style={{
                  width: '10px',
                  height: '10px',
                  borderRadius: '50%',
                  backgroundColor: cameraReady && faceApiReady ? '#10b981' : '#f59e0b',
                  boxShadow: cameraReady && faceApiReady ? '0 0 10px #10b981' : 'none',
                }}
              />
              <span style={{ color: '#ffffff', fontWeight: 800, fontSize: '0.78rem' }}>
                {!faceApiReady
                  ? 'MEMUAT MODEL AI...'
                  : cameraReady
                    ? 'AI AKTIF • EULER ±5° • MATA >85% • PROX >=60%'
                    : 'MEMPERSIAPKAN KAMERA...'}
              </span>
            </div>
            <div
              style={{
                backgroundColor: stageSuccess
                  ? 'rgba(16, 185, 129, 0.95)'
                  : 'rgba(217, 119, 6, 0.90)',
                color: '#ffffff',
                padding: '6px 14px',
                borderRadius: 'var(--radius-full)',
                fontWeight: 800,
                fontSize: '0.76rem',
                border: '1px solid rgba(255, 255, 255, 0.20)',
              }}
            >
              Hold Timer: 3.0 Detik
            </div>
          </div>

          {/* Feedback Real-time */}
          <div style={{ position: 'absolute', top: '62px', left: '16px', right: '16px', textAlign: 'center', zIndex: 15 }}>
            <span
              style={{
                backgroundColor:
                  feedbackColor === 'red'
                    ? 'rgba(220, 38, 38, 0.90)'
                    : feedbackColor === 'green'
                      ? 'rgba(16, 185, 129, 0.92)'
                      : 'rgba(0, 0, 0, 0.78)',
                color: '#fff',
                padding: '6px 18px',
                borderRadius: '20px',
                fontSize: '0.82rem',
                fontWeight: 700,
                display: 'inline-block',
              }}
            >
              {!faceApiReady
                ? '⏳ Memuat model AI deteksi wajah...'
                : !cameraReady
                  ? '📷 Mempersiapkan kamera...'
                  : liveFeedback}
            </span>
          </div>

          {/* Telemetri Real-time */}
          {faceDetected && (
            <div
              style={{
                position: 'absolute',
                top: '100px',
                right: '14px',
                backgroundColor: 'rgba(0,0,0,0.72)',
                color: '#a7f3d0',
                padding: '4px 10px',
                borderRadius: '8px',
                fontSize: '0.68rem',
                fontFamily: 'monospace',
                zIndex: 15,
                backdropFilter: 'blur(4px)',
              }}
            >
              {debugInfo}
            </div>
          )}

          {/* Oval Guide + Progress Ring */}
          <div
            style={{
              width: '240px',
              height: '310px',
              borderRadius: '50%',
              position: 'relative',
              display: 'flex',
              flexDirection: 'column',
              alignItems: 'center',
              justifyContent: 'center',
              zIndex: 5,
              boxShadow: stageSuccess
                ? '0 0 50px rgba(52, 211, 153, 0.75)'
                : feedbackColor === 'green'
                  ? `0 0 35px rgba(16, 185, 129, ${0.3 + holdProgress * 0.5})`
                  : feedbackColor === 'red'
                    ? '0 0 25px rgba(220, 38, 38, 0.4)'
                    : '0 0 20px rgba(255, 255, 255, 0.1)',
              transition: 'box-shadow 0.25s ease',
            }}
          >
            <svg
              width="240"
              height="310"
              viewBox="0 0 240 310"
              style={{
                position: 'absolute',
                top: 0,
                left: 0,
                width: '100%',
                height: '100%',
                pointerEvents: 'none',
              }}
            >
              <ellipse
                cx="120"
                cy="155"
                rx="114"
                ry="149"
                fill="none"
                stroke={
                  stageSuccess
                    ? '#10b981'
                    : feedbackColor === 'red'
                      ? 'rgba(220,38,38,0.5)'
                      : 'rgba(16, 185, 129, 0.35)'
                }
                strokeWidth="3.5"
                strokeDasharray="6 4"
              />
              <ellipse
                cx="120"
                cy="155"
                rx="114"
                ry="149"
                fill="none"
                stroke={
                  stageSuccess ? '#34d399' : feedbackColor === 'green' ? '#10b981' : 'transparent'
                }
                strokeWidth="5"
                strokeDasharray={`${2 * Math.PI * 131}`}
                strokeDashoffset={`${2 * Math.PI * 131 * (1 - holdProgress)}`}
                strokeLinecap="round"
                transform="rotate(-90 120 155)"
                style={{ transition: 'stroke-dashoffset 0.08s linear' }}
              />
            </svg>

            <div style={{ position: 'absolute', width: '22px', height: '2px', backgroundColor: '#34d399', opacity: 0.6 }} />
            <div style={{ position: 'absolute', width: '2px', height: '22px', backgroundColor: '#34d399', opacity: 0.6 }} />

            <div
              style={{
                marginTop: '190px',
                backgroundColor: stageSuccess
                  ? 'rgba(6, 95, 70, 0.90)'
                  : feedbackColor === 'green'
                    ? 'rgba(5, 46, 22, 0.88)'
                    : 'rgba(0, 0, 0, 0.75)',
                color: stageSuccess
                  ? '#a7f3d0'
                  : feedbackColor === 'green'
                    ? '#6ee7b7'
                    : '#94a3b8',
                padding: '5px 14px',
                borderRadius: 'var(--radius-full)',
                fontSize: '0.78rem',
                fontWeight: 800,
                textAlign: 'center',
                border: '1px solid rgba(16, 185, 129, 0.45)',
                backdropFilter: 'blur(6px)',
              }}
            >
              {stageSuccess
                ? '✓ Akuisisi Berhasil!'
                : feedbackColor === 'green' && holdProgress > 0
                  ? `Tahan 3.0s: ${(holdProgress * 100).toFixed(0)}%`
                  : !faceDetected
                    ? 'Arahkan wajah ke kamera'
                    : 'Penuhi 4 aturan ketat'}
            </div>
          </div>

          {/* Bottom Banner */}
          <div
            style={{
              position: 'absolute',
              bottom: '16px',
              left: '20px',
              right: '20px',
              backgroundColor:
                feedbackColor === 'red' ? 'rgba(127, 29, 29, 0.94)' : 'rgba(6, 78, 59, 0.94)',
              border: `1.5px solid ${
                feedbackColor === 'red' ? 'rgba(220,38,38,0.45)' : 'rgba(16, 185, 129, 0.45)'
              }`,
              borderRadius: 'var(--radius-lg)',
              padding: '12px 18px',
              backdropFilter: 'blur(10px)',
              zIndex: 10,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
              <div
                style={{
                  width: '34px',
                  height: '34px',
                  borderRadius: '50%',
                  backgroundColor: stageSuccess ? '#10b981' : 'rgba(52, 211, 153, 0.25)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  color: '#ffffff',
                  fontWeight: 800,
                  fontSize: '0.90rem',
                }}
              >
                {stageSuccess ? <CheckCircle2 size={18} /> : 1}
              </div>
              <div>
                <div style={{ color: '#ffffff', fontSize: '0.84rem', fontWeight: 800 }}>
                  {activeStageConfig.instruction}
                </div>
                <div style={{ color: '#a7f3d0', fontSize: '0.73rem', marginTop: '2px' }}>
                  Tahan kondisi sempurna selama 3.0 detik penuh tanpa bergerak untuk auto-capture.
                </div>
              </div>
            </div>

            <div style={{ position: 'relative', width: '38px', height: '38px', flexShrink: 0 }}>
              <svg width="38" height="38" viewBox="0 0 38 38">
                <circle cx="19" cy="19" r="15" fill="none" stroke="rgba(255,255,255,0.2)" strokeWidth="3" />
                <circle
                  cx="19"
                  cy="19"
                  r="15"
                  fill="none"
                  stroke={
                    stageSuccess
                      ? '#34d399'
                      : feedbackColor === 'green'
                        ? '#10b981'
                        : 'rgba(255,255,255,0.3)'
                  }
                  strokeWidth="3.5"
                  strokeDasharray={`${2 * Math.PI * 15}`}
                  strokeDashoffset={`${2 * Math.PI * 15 * (1 - holdProgress)}`}
                  strokeLinecap="round"
                  transform="rotate(-90 19 19)"
                  style={{ transition: 'stroke-dashoffset 0.08s linear' }}
                />
              </svg>
            </div>
          </div>
        </div>

        {/* Right: Panel Checklist 4 Aturan Ketat Real-Time */}
        <div className="card" style={{ padding: '24px', display: 'flex', flexDirection: 'column', gap: '18px' }}>
          <div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
              <ShieldCheck size={20} color="var(--emerald-600)" />
              <h3 style={{ fontSize: '1.15rem', fontWeight: 800, color: 'var(--text-main)', margin: 0 }}>
                4 Aturan Biometrik Ketat (Real-Time)
              </h3>
            </div>
            <p style={{ fontSize: '0.80rem', color: 'var(--text-secondary)', margin: 0 }}>
              Keempat syarat di bawah ini wajib terpenuhi bersamaan selama 3.0 detik penuh sebelum sistem menjepret wajah otomatis.
            </p>
          </div>

          <div style={{ display: 'flex', flexDirection: 'column', gap: '10px' }}>
            {[
              {
                id: 1,
                title: '1. Sudut Kepala Lurus (Euler Angles)',
                desc: 'Toleransi rotX, rotY, dan rotZ maksimal -5° s/d +5°. Kepala wajib tegak lurus.',
                ok: ruleStatus.eulerOk,
              },
              {
                id: 2,
                title: '2. Kedua Mata Terbuka Jelas',
                desc: 'Probabilitas mata kiri dan kanan terbuka wajib > 0.85 (85%).',
                ok: ruleStatus.eyesOk,
              },
              {
                id: 3,
                title: '3. Jarak Wajah Dekat (Proximity >= 60%)',
                desc: 'Bounding box wajah wajib menutupi minimal 60% dari area oval panduan.',
                ok: ruleStatus.proximityOk,
              },
              {
                id: 4,
                title: '4. Hold Timer Stabil 3.0 Detik',
                desc: 'Pertahankan ketiga kondisi di atas selama 3.0 detik penuh tanpa bergerak.',
                ok: ruleStatus.holdOk,
              },
            ].map((item) => (
              <div
                key={item.id}
                style={{
                  padding: '14px 16px',
                  borderRadius: 'var(--radius-lg)',
                  border: item.ok ? '1.5px solid var(--emerald-500)' : '1px solid var(--border-subtle)',
                  backgroundColor: item.ok ? '#ecfdf5' : 'var(--bg-app)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  transition: 'all 0.2s ease',
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
                  <div
                    style={{
                      width: '30px',
                      height: '30px',
                      borderRadius: '50%',
                      backgroundColor: item.ok ? 'var(--emerald-600)' : '#cbd5e1',
                      color: '#ffffff',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      fontSize: '0.82rem',
                      fontWeight: 800,
                      flexShrink: 0,
                    }}
                  >
                    {item.ok ? <CheckCircle2 size={17} /> : item.id}
                  </div>
                  <div>
                    <div
                      style={{
                        fontSize: '0.86rem',
                        fontWeight: 700,
                        color: item.ok ? 'var(--emerald-800)' : 'var(--text-main)',
                      }}
                    >
                      {item.title}
                    </div>
                    <div style={{ fontSize: '0.74rem', color: 'var(--text-secondary)' }}>
                      {item.desc}
                    </div>
                  </div>
                </div>
                <span
                  className={`badge ${item.ok ? 'badge-emerald' : 'badge-gold'}`}
                  style={{ fontSize: '0.70rem', padding: '3px 8px', flexShrink: 0 }}
                >
                  {item.ok ? 'Terpenuhi ✓' : 'Menunggu'}
                </span>
              </div>
            ))}
          </div>

          <div
            style={{
              backgroundColor:
                feedbackColor === 'green'
                  ? '#ecfdf5'
                  : feedbackColor === 'red'
                    ? '#fef2f2'
                    : 'var(--bg-app)',
              padding: '14px',
              borderRadius: 'var(--radius-md)',
              border: `1px solid ${
                feedbackColor === 'green'
                  ? 'var(--emerald-300)'
                  : feedbackColor === 'red'
                    ? '#fca5a5'
                    : 'var(--border-subtle)'
              }`,
              fontSize: '0.80rem',
              lineHeight: 1.5,
            }}
          >
            <div
              style={{
                fontWeight: 700,
                marginBottom: '4px',
                color:
                  feedbackColor === 'green'
                    ? 'var(--emerald-800)'
                    : feedbackColor === 'red'
                      ? '#b91c1c'
                      : 'var(--text-main)',
              }}
            >
              {feedbackColor === 'green'
                ? `✓ Semua Syarat Terpenuhi — Menahan Pose (${(holdProgress * 3.0).toFixed(1)} / 3.0 dtk)`
                : feedbackColor === 'red'
                  ? '✗ Posisi Wajah Perlu Dikoreksi'
                  : '◉ Sesuaikan Sudut Kepala & Bukaan Mata'}
            </div>
            <div style={{ color: 'var(--text-secondary)' }}>{liveFeedback}</div>
          </div>
        </div>
      </div>
    </div>
  );
};
