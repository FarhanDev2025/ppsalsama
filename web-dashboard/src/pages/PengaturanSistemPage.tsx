import React, { useState } from 'react';
import {
  Settings,
  MapPin,
  Save,
  Info,
  CheckCircle,
  Clock,
  RotateCcw,
  Cpu,
  Navigation,
  ScanFace,
  Activity,
  Loader,
} from 'lucide-react';

// ─── Types ────────────────────────────────────────────────────────────────────
interface SectionProps {
  title: string;
  subtitle: string;
  icon: React.ElementType;
  children: React.ReactNode;
  accent?: string;
}

interface SliderFieldProps {
  label: string;
  description: string;
  value: number;
  min: number;
  max: number;
  step: number;
  unit: string;
  onChange: (v: number) => void;
  goodRange?: [number, number];
}

// ─── Settings State ────────────────────────────────────────────────────────────
const DEFAULTS = {
  // ArcFace
  arcface_threshold: 0.55,
  arcface_min_hits: 2,
  arcface_cooldown_track: 120,
  arcface_cooldown_santri: 600,

  // YOLO
  yolo_confidence: 0.40,
  yolo_skip_frame: 2,
  yolo_max_persons: 20,
  yolo_iou_threshold: 0.45,

  // Geofence
  geofence_radius_meter: 250,
  geofence_lat: -6.914744,
  geofence_lng: 107.609810,
  geofence_tolerance_menit_guru: 15,
  geofence_late_threshold_menit: 10,

  // Presensi timing
  presensi_jam_mulai: '06:30',
  presensi_jam_selesai: '08:30',
  presensi_hari_aktif: ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'],

  // Notifikasi
  notif_delay_detik: 30,
  notif_retry_gagal: 3,
  notif_whatsapp_enabled: true,
  notif_web_push_enabled: true,
};

// ─── Sub Components ──────────────────────────────────────────────────────────
const SettingsSection: React.FC<SectionProps> = ({ title, subtitle, icon: Icon, children, accent = 'var(--emerald-700)' }) => (
  <div className="card" style={{ overflow: 'hidden' }}>
    <div
      style={{
        padding: '18px 24px',
        borderBottom: '1px solid var(--border-subtle)',
        background: 'linear-gradient(90deg, rgba(13, 92, 58, 0.05) 0%, transparent 100%)',
        display: 'flex',
        alignItems: 'center',
        gap: '12px',
      }}
    >
      <div
        style={{
          width: '38px',
          height: '38px',
          borderRadius: 'var(--radius-md)',
          background: `${accent}18`,
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'center',
        }}
      >
        <Icon size={20} color={accent} />
      </div>
      <div>
        <h3 style={{ fontSize: '0.98rem', fontWeight: 700, color: 'var(--text-main)' }}>{title}</h3>
        <p style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>{subtitle}</p>
      </div>
    </div>
    <div style={{ padding: '24px' }}>
      {children}
    </div>
  </div>
);

const SliderField: React.FC<SliderFieldProps> = ({ label, description, value, min, max, step, unit, onChange, goodRange }) => {
  const pct = ((value - min) / (max - min)) * 100;
  const isGood = goodRange ? value >= goodRange[0] && value <= goodRange[1] : true;

  return (
    <div style={{ marginBottom: '24px' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-start', marginBottom: '6px' }}>
        <div>
          <div style={{ fontSize: '0.86rem', fontWeight: 700, color: 'var(--text-main)' }}>{label}</div>
          <div style={{ fontSize: '0.76rem', color: 'var(--text-muted)', marginTop: '2px' }}>{description}</div>
        </div>
        <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
          <span
            style={{
              fontSize: '1.1rem',
              fontWeight: 900,
              color: isGood ? 'var(--emerald-700)' : '#b45309',
              minWidth: '60px',
              textAlign: 'right',
            }}
          >
            {value}{unit}
          </span>
          {goodRange && (
            <span
              style={{
                fontSize: '0.70rem',
                fontWeight: 700,
                padding: '2px 7px',
                borderRadius: 'var(--radius-full)',
                background: isGood ? '#d1fae5' : '#fef3c7',
                color: isGood ? '#065f46' : '#b45309',
              }}
            >
              {isGood ? '✓ OK' : '⚠ Periksa'}
            </span>
          )}
        </div>
      </div>

      <div style={{ position: 'relative', height: '6px', background: '#e2e8f0', borderRadius: '3px', cursor: 'pointer' }}>
        <div
          style={{
            position: 'absolute',
            left: 0,
            top: 0,
            height: '100%',
            width: `${pct}%`,
            background: isGood
              ? 'linear-gradient(90deg, var(--emerald-400), var(--emerald-600))'
              : 'linear-gradient(90deg, #f59e0b, #b45309)',
            borderRadius: '3px',
            transition: 'width 0.15s',
          }}
        />
        <input
          type="range"
          min={min}
          max={max}
          step={step}
          value={value}
          onChange={(e) => onChange(Number(e.target.value))}
          style={{
            position: 'absolute',
            top: '-6px',
            left: 0,
            width: '100%',
            height: '18px',
            opacity: 0,
            cursor: 'pointer',
            zIndex: 2,
          }}
        />
        <div
          style={{
            position: 'absolute',
            top: '50%',
            left: `${pct}%`,
            transform: 'translate(-50%, -50%)',
            width: '16px',
            height: '16px',
            borderRadius: '50%',
            background: 'white',
            border: `3px solid ${isGood ? 'var(--emerald-600)' : '#b45309'}`,
            boxShadow: '0 1px 4px rgba(0,0,0,0.2)',
            zIndex: 1,
            pointerEvents: 'none',
          }}
        />
      </div>

      <div style={{ display: 'flex', justifyContent: 'space-between', marginTop: '4px' }}>
        <span style={{ fontSize: '0.70rem', color: 'var(--text-muted)' }}>{min}{unit}</span>
        {goodRange && (
          <span style={{ fontSize: '0.70rem', color: 'var(--emerald-600)' }}>
            Rekomendasi: {goodRange[0]}–{goodRange[1]}{unit}
          </span>
        )}
        <span style={{ fontSize: '0.70rem', color: 'var(--text-muted)' }}>{max}{unit}</span>
      </div>
    </div>
  );
};

const ToggleSwitch: React.FC<{ label: string; description: string; checked: boolean; onChange: (v: boolean) => void }> = ({ label, description, checked, onChange }) => (
  <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', padding: '12px 0', borderBottom: '1px solid var(--border-subtle)' }}>
    <div>
      <div style={{ fontSize: '0.86rem', fontWeight: 600, color: 'var(--text-main)' }}>{label}</div>
      <div style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>{description}</div>
    </div>
    <button
      onClick={() => onChange(!checked)}
      style={{
        width: '48px',
        height: '26px',
        borderRadius: '13px',
        background: checked ? 'var(--emerald-600)' : '#d1d5db',
        border: 'none',
        cursor: 'pointer',
        position: 'relative',
        transition: 'background 0.2s',
        flexShrink: 0,
      }}
    >
      <div
        style={{
          width: '20px',
          height: '20px',
          borderRadius: '50%',
          background: '#fff',
          position: 'absolute',
          top: '3px',
          left: checked ? '25px' : '3px',
          transition: 'left 0.2s',
          boxShadow: '0 1px 4px rgba(0,0,0,0.2)',
        }}
      />
    </button>
  </div>
);

const SETTINGS_STORAGE_KEY = 'pesantren_ai_ui_settings_v1';

// ─── Main Component ────────────────────────────────────────────────────────────
export const PengaturanSistemPage: React.FC = () => {
  const [settings, setSettings] = useState(() => {
    try {
      const saved = localStorage.getItem(SETTINGS_STORAGE_KEY);
      if (saved) {
        const parsed = JSON.parse(saved);
        return { ...DEFAULTS, ...parsed };
      }
    } catch (_) {}
    return { ...DEFAULTS };
  });
  const [isSaving, setIsSaving] = useState(false);
  const [savedAt, setSavedAt] = useState<string | null>(null);
  const [hariAktif, setHariAktif] = useState<string[]>(() => {
    try {
      const saved = localStorage.getItem(SETTINGS_STORAGE_KEY);
      if (saved) {
        const parsed = JSON.parse(saved);
        if (Array.isArray(parsed.presensi_hari_aktif)) return parsed.presensi_hari_aktif;
      }
    } catch (_) {}
    return DEFAULTS.presensi_hari_aktif;
  });

  const updateSetting = <K extends keyof typeof DEFAULTS>(key: K, value: typeof DEFAULTS[K]) => {
    setSettings((prev: typeof DEFAULTS) => ({ ...prev, [key]: value }));
  };

  const handleReset = () => {
    setSettings({ ...DEFAULTS });
    setHariAktif([...DEFAULTS.presensi_hari_aktif]);
    try {
      localStorage.removeItem(SETTINGS_STORAGE_KEY);
    } catch (_) {}
    setSavedAt(null);
  };

  const handleSave = async () => {
    setIsSaving(true);
    try {
      localStorage.setItem(
        SETTINGS_STORAGE_KEY,
        JSON.stringify({ ...settings, presensi_hari_aktif: hariAktif })
      );
      setSavedAt(new Date().toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }));
    } finally {
      setIsSaving(false);
    }
  };

  const toggleHari = (hari: string) => {
    setHariAktif((prev) =>
      prev.includes(hari) ? prev.filter((h) => h !== hari) : [...prev, hari]
    );
  };

  const HARI_LIST = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

  return (
    <div className="animate-fade-in" style={{ display: 'flex', flexDirection: 'column', gap: '24px' }}>
      {/* ── Page Header ─────────────────────────────────────────────────────── */}
      <div
        style={{
          background: 'linear-gradient(135deg, var(--emerald-800) 0%, var(--emerald-950) 100%)',
          borderRadius: 'var(--radius-xl)',
          padding: '28px 32px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          flexWrap: 'wrap',
          gap: '16px',
          boxShadow: 'var(--shadow-emerald)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '16px', flexWrap: 'wrap' }}>
          <div
            style={{
              width: '52px',
              height: '52px',
              borderRadius: 'var(--radius-md)',
              background: 'linear-gradient(135deg, var(--gold-400) 0%, var(--gold-600) 100%)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              boxShadow: 'var(--shadow-gold)',
              flexShrink: 0,
            }}
          >
            <Settings size={28} color="#064E3B" />
          </div>
          <div>
            <h1 style={{ fontSize: '1.5rem', fontWeight: 800, color: '#ffffff', marginBottom: '4px' }}>
              Pengaturan Sistem
            </h1>
            <p style={{ color: 'var(--emerald-300)', fontSize: '0.88rem' }}>
              Konfigurasi threshold AI, Geofence GPS, jadwal presensi, dan notifikasi otomatis
            </p>
          </div>
        </div>

        <div style={{ display: 'flex', gap: '12px', alignItems: 'center', flexWrap: 'wrap' }}>
          {savedAt && (
            <div style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '0.80rem', color: 'var(--emerald-300)' }}>
              <CheckCircle size={14} />
              Disimpan pukul {savedAt}
            </div>
          )}
          <button
            className="btn btn-sm btn-secondary"
            onClick={handleReset}
            style={{ background: 'rgba(255,255,255,0.12)', color: '#fff', border: '1px solid rgba(255,255,255,0.2)', display: 'flex', alignItems: 'center', gap: '6px' }}
          >
            <RotateCcw size={14} /> Reset Default
          </button>
          <button
            className="btn btn-gold"
            onClick={handleSave}
            disabled={isSaving}
            style={{ display: 'flex', alignItems: 'center', gap: '8px' }}
          >
            {isSaving ? <Loader size={16} style={{ animation: 'spin 0.8s linear infinite' }} /> : <Save size={16} />}
            {isSaving ? 'Menyimpan...' : 'Simpan Preferensi Lokal'}
          </button>
        </div>
      </div>

      <div
        style={{
          padding: '14px 18px',
          borderRadius: 'var(--radius-md)',
          backgroundColor: '#eff6ff',
          border: '1px solid #bfdbfe',
          color: '#1e3a8a',
          display: 'flex',
          alignItems: 'center',
          gap: '10px',
          fontSize: '0.84rem',
        }}
      >
        <Info size={18} color="#2563eb" style={{ flexShrink: 0 }} />
        <span>
          <strong>Catatan Integrasi:</strong> Parameter inti AI (YOLOv8n-face 640px, Deep SORT Spatial-Temporal, ArcFace 512-d) dan Geofence dikunci di sisi Backend/CV Lab. Halaman ini menyimpan preferensi tampilan secara lokal di browser.
        </span>
      </div>

      {/* ── Section 1: ArcFace AI ─────────────────────────────────────────── */}
      <SettingsSection
        title="Threshold Pengenalan Wajah (ArcFace)"
        subtitle="Parameter akurasi AI Face Recognition InsightFace — Cosine Similarity & Multi-Hit Logic"
        icon={ScanFace}
        accent="#0d5c3a"
      >
        <SliderField
          label="Threshold Similarity Wajah"
          description="Nilai minimum cosine similarity agar wajah dianggap match. Terlalu rendah → false positive. Terlalu tinggi → false negative."
          value={settings.arcface_threshold}
          min={0.30}
          max={0.90}
          step={0.01}
          unit=""
          onChange={(v) => updateSetting('arcface_threshold', v)}
          goodRange={[0.50, 0.65]}
        />
        <SliderField
          label="Minimum Hit Konfirmasi (Multi-Hit)"
          description="Jumlah frame berturut-turut wajah harus diidentifikasi sebelum presensi dianggap valid."
          value={settings.arcface_min_hits}
          min={1}
          max={8}
          step={1}
          unit=" frame"
          onChange={(v) => updateSetting('arcface_min_hits', v)}
          goodRange={[2, 4]}
        />
        <SliderField
          label="Cooldown per Track ID"
          description="Waktu tunggu sebelum Track ID yang sama bisa dihitung presensi lagi (anti-duplikasi per kamera)."
          value={settings.arcface_cooldown_track}
          min={30}
          max={600}
          step={10}
          unit=" detik"
          onChange={(v) => updateSetting('arcface_cooldown_track', v)}
          goodRange={[60, 180]}
        />
        <SliderField
          label="Cooldown per Santri"
          description="Waktu tunggu agar santri yang sama tidak tercatat presensi dua kali dalam satu sesi KBM."
          value={settings.arcface_cooldown_santri}
          min={120}
          max={3600}
          step={60}
          unit=" detik"
          onChange={(v) => updateSetting('arcface_cooldown_santri', v)}
          goodRange={[300, 900]}
        />

        {/* Accuracy estimate */}
        <div
          style={{
            background: 'linear-gradient(135deg, var(--emerald-50) 0%, #d1fae5 100%)',
            borderRadius: 'var(--radius-md)',
            padding: '14px 18px',
            border: '1px solid var(--border-emerald)',
            display: 'flex',
            alignItems: 'center',
            gap: '12px',
          }}
        >
          <Activity size={18} color="var(--emerald-700)" />
          <div>
            <div style={{ fontSize: '0.82rem', fontWeight: 700, color: 'var(--emerald-800)' }}>Estimasi Konfigurasi Saat Ini</div>
            <div style={{ fontSize: '0.76rem', color: 'var(--emerald-700)', marginTop: '2px' }}>
              Threshold {settings.arcface_threshold.toFixed(2)} · Min {settings.arcface_min_hits} hit · Cooldown Track {settings.arcface_cooldown_track}s · Cooldown Santri {settings.arcface_cooldown_santri}s
            </div>
          </div>
          <div style={{ marginLeft: 'auto', textAlign: 'right' }}>
            <div style={{ fontSize: '1.4rem', fontWeight: 900, color: 'var(--emerald-700)' }}>
              {settings.arcface_threshold >= 0.50 && settings.arcface_threshold <= 0.65 ? '96-98%' : settings.arcface_threshold < 0.50 ? '90-94%' : '98-99%'}
            </div>
            <div style={{ fontSize: '0.70rem', color: 'var(--emerald-600)' }}>Est. Akurasi</div>
          </div>
        </div>
      </SettingsSection>

      {/* ── Section 2: YOLOv8 ─────────────────────────────────────────────── */}
      <SettingsSection
        title="Konfigurasi Deteksi YOLOv8n"
        subtitle="Parameter inference YOLOv8 Nano untuk deteksi wajah & orang via CCTV CPU"
        icon={Cpu}
        accent="#1d4ed8"
      >
        <SliderField
          label="Confidence Threshold YOLO"
          description="Nilai minimum confidence score agar deteksi person/wajah dianggap valid oleh YOLO."
          value={settings.yolo_confidence}
          min={0.20}
          max={0.80}
          step={0.01}
          unit=""
          onChange={(v) => updateSetting('yolo_confidence', v)}
          goodRange={[0.35, 0.55]}
        />
        <SliderField
          label="Skip Frame Inference"
          description="Jumlah frame yang dilewati antara dua inferensi YOLO. Hemat CPU namun mengurangi responsivitas."
          value={settings.yolo_skip_frame}
          min={0}
          max={10}
          step={1}
          unit=" frame"
          onChange={(v) => updateSetting('yolo_skip_frame', v)}
          goodRange={[1, 4]}
        />
        <SliderField
          label="Maks. Orang Dilacak Bersamaan"
          description="Batas jumlah person yang bisa dilacak Deep SORT bersamaan dalam satu frame."
          value={settings.yolo_max_persons}
          min={5}
          max={50}
          step={1}
          unit=" orang"
          onChange={(v) => updateSetting('yolo_max_persons', v)}
          goodRange={[10, 30]}
        />
        <SliderField
          label="IoU Threshold (Non-Max Suppression)"
          description="Threshold Intersection over Union untuk menghilangkan deteksi duplikat."
          value={settings.yolo_iou_threshold}
          min={0.20}
          max={0.80}
          step={0.01}
          unit=""
          onChange={(v) => updateSetting('yolo_iou_threshold', v)}
          goodRange={[0.40, 0.55]}
        />
      </SettingsSection>

      {/* ── Section 3: Geofence GPS ───────────────────────────────────────── */}
      <SettingsSection
        title="Geofence GPS Pesantren"
        subtitle="Batas radius area presensi guru via GPS smartphone (Haversine Formula)"
        icon={MapPin}
        accent="#7c3aed"
      >
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px', marginBottom: '20px' }}>
          <div className="form-group" style={{ marginBottom: 0 }}>
            <label className="form-label">Latitude Pusat Pesantren</label>
            <input
              className="form-input"
              type="number"
              step="0.000001"
              value={settings.geofence_lat}
              onChange={(e) => updateSetting('geofence_lat', Number(e.target.value))}
              placeholder="-6.914744"
            />
            <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
              Format: desimal derajat (±90)
            </span>
          </div>
          <div className="form-group" style={{ marginBottom: 0 }}>
            <label className="form-label">Longitude Pusat Pesantren</label>
            <input
              className="form-input"
              type="number"
              step="0.000001"
              value={settings.geofence_lng}
              onChange={(e) => updateSetting('geofence_lng', Number(e.target.value))}
              placeholder="107.609810"
            />
            <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', marginTop: '4px', display: 'block' }}>
              Format: desimal derajat (±180)
            </span>
          </div>
        </div>

        <SliderField
          label="Radius Geofence"
          description="Jarak maksimum dari pusat koordinat agar presensi GPS guru dianggap valid."
          value={settings.geofence_radius_meter}
          min={50}
          max={1000}
          step={10}
          unit=" m"
          onChange={(v) => updateSetting('geofence_radius_meter', v)}
          goodRange={[150, 400]}
        />
        <SliderField
          label="Toleransi Keterlambatan Guru"
          description="Batas waktu dalam menit setelah jam mulai agar guru masih dianggap 'Hadir Tepat Waktu'."
          value={settings.geofence_tolerance_menit_guru}
          min={0}
          max={60}
          step={5}
          unit=" menit"
          onChange={(v) => updateSetting('geofence_tolerance_menit_guru', v)}
          goodRange={[10, 20]}
        />
        <SliderField
          label="Threshold Terlambat Santri"
          description="Menit setelah jam mulai saat santri dianggap 'Terlambat' bukan 'Hadir'."
          value={settings.geofence_late_threshold_menit}
          min={0}
          max={60}
          step={5}
          unit=" menit"
          onChange={(v) => updateSetting('geofence_late_threshold_menit', v)}
          goodRange={[5, 15]}
        />

        {/* Map preview placeholder */}
        <div
          style={{
            borderRadius: 'var(--radius-md)',
            background: 'linear-gradient(135deg, #ede9fe 0%, #ddd6fe 100%)',
            border: '1px solid rgba(124, 58, 237, 0.2)',
            padding: '20px',
            display: 'flex',
            alignItems: 'center',
            gap: '16px',
          }}
        >
          <div
            style={{
              width: '60px',
              height: '60px',
              borderRadius: '50%',
              background: 'rgba(124, 58, 237, 0.15)',
              border: `3px solid rgba(124, 58, 237, 0.4)`,
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              position: 'relative',
            }}
          >
            <Navigation size={24} color="#7c3aed" />
            <div
              style={{
                position: 'absolute',
                width: '100%',
                height: '100%',
                borderRadius: '50%',
                border: '2px dashed rgba(124,58,237,0.3)',
                transform: 'scale(1.8)',
              }}
            />
          </div>
          <div>
            <div style={{ fontWeight: 700, fontSize: '0.90rem', color: '#4c1d95' }}>Geofence Aktif</div>
            <div style={{ fontSize: '0.78rem', color: '#6d28d9', marginTop: '2px' }}>
              Pusat: {settings.geofence_lat.toFixed(6)}, {settings.geofence_lng.toFixed(6)}
            </div>
            <div style={{ fontSize: '0.78rem', color: '#6d28d9' }}>
              Radius: {settings.geofence_radius_meter}m · Area: {(Math.PI * (settings.geofence_radius_meter / 1000) ** 2 * 100).toFixed(2)} ha
            </div>
          </div>
        </div>
      </SettingsSection>

      {/* ── Section 4: Jadwal Presensi ────────────────────────────────────── */}
      <SettingsSection
        title="Jadwal & Jendela Waktu Presensi"
        subtitle="Tentukan jam operasional kamera AI dan hari aktif pencatatan kehadiran santri"
        icon={Clock}
        accent="#b45309"
      >
        <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px', marginBottom: '20px' }}>
          <div className="form-group" style={{ marginBottom: 0 }}>
            <label className="form-label">Jam Mulai Jendela Presensi</label>
            <input
              className="form-input"
              type="time"
              value={settings.presensi_jam_mulai}
              onChange={(e) => updateSetting('presensi_jam_mulai', e.target.value)}
            />
          </div>
          <div className="form-group" style={{ marginBottom: 0 }}>
            <label className="form-label">Jam Tutup Jendela Presensi</label>
            <input
              className="form-input"
              type="time"
              value={settings.presensi_jam_selesai}
              onChange={(e) => updateSetting('presensi_jam_selesai', e.target.value)}
            />
          </div>
        </div>

        <div className="form-group">
          <label className="form-label">Hari Aktif Presensi AI</label>
          <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
            {HARI_LIST.map((hari) => {
              const active = hariAktif.includes(hari);
              return (
                <button
                  key={hari}
                  onClick={() => toggleHari(hari)}
                  style={{
                    padding: '6px 16px',
                    borderRadius: 'var(--radius-full)',
                    border: active ? '2px solid var(--emerald-600)' : '2px solid var(--border-subtle)',
                    background: active ? 'var(--emerald-600)' : '#f8fafc',
                    color: active ? '#ffffff' : 'var(--text-secondary)',
                    fontWeight: 700,
                    fontSize: '0.82rem',
                    cursor: 'pointer',
                    transition: 'all var(--transition-fast)',
                  }}
                >
                  {hari.slice(0, 3)}
                </button>
              );
            })}
          </div>
          <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)', marginTop: '6px', display: 'block' }}>
            {hariAktif.length} hari aktif: {hariAktif.join(', ')}
          </span>
        </div>
      </SettingsSection>

      {/* ── Section 5: Notifikasi ─────────────────────────────────────────── */}
      <SettingsSection
        title="Konfigurasi Sistem Notifikasi"
        subtitle="Atur channel pengiriman pesan otomatis ke wali santri dan pengaturan retry"
        icon={Activity}
        accent="#065f46"
      >
        <ToggleSwitch
          label="Notifikasi WhatsApp (Via API Gateway)"
          description="Kirim pesan WhatsApp otomatis ke wali santri saat kehadiran terdeteksi atau absen."
          checked={settings.notif_whatsapp_enabled}
          onChange={(v) => updateSetting('notif_whatsapp_enabled', v)}
        />
        <ToggleSwitch
          label="Web Push Notification"
          description="Tampilkan notifikasi web push di browser admin dashboard saat event presensi terjadi."
          checked={settings.notif_web_push_enabled}
          onChange={(v) => updateSetting('notif_web_push_enabled', v)}
        />

        <div style={{ marginTop: '20px' }}>
          <SliderField
            label="Delay Pengiriman Notifikasi"
            description="Waktu tunggu setelah presensi terdeteksi sebelum notifikasi dikirim (debounce)."
            value={settings.notif_delay_detik}
            min={0}
            max={300}
            step={5}
            unit=" detik"
            onChange={(v) => updateSetting('notif_delay_detik', v)}
            goodRange={[15, 60]}
          />
          <SliderField
            label="Maks. Percobaan Ulang (Retry)"
            description="Jumlah maksimum percobaan kirim ulang jika pengiriman notifikasi gagal."
            value={settings.notif_retry_gagal}
            min={0}
            max={10}
            step={1}
            unit="x"
            onChange={(v) => updateSetting('notif_retry_gagal', v)}
            goodRange={[2, 5]}
          />
        </div>
      </SettingsSection>

      {/* ── Save Footer ───────────────────────────────────────────────────── */}
      <div
        className="card"
        style={{
          padding: '20px 28px',
          display: 'flex',
          alignItems: 'center',
          justifyContent: 'space-between',
          background: 'linear-gradient(90deg, var(--emerald-50) 0%, #f0fdf4 100%)',
          border: '1.5px solid var(--border-emerald)',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
          <Info size={18} color="var(--emerald-700)" />
          <div>
            <div style={{ fontSize: '0.88rem', fontWeight: 700, color: 'var(--emerald-800)' }}>
              {savedAt ? `Preferensi Lokal Tersimpan (${savedAt})` : 'Preferensi Tampilan Lokal Browser'}
            </div>
            <div style={{ fontSize: '0.76rem', color: 'var(--emerald-600)' }}>
              Menyimpan preferensi ke browser ini (parameter inti AI dikunci di Backend / CV Lab)
            </div>
          </div>
        </div>
        <div style={{ display: 'flex', gap: '12px' }}>
          <button
            className="btn btn-secondary btn-sm"
            onClick={handleReset}
            style={{ display: 'flex', alignItems: 'center', gap: '6px' }}
          >
            <RotateCcw size={14} /> Reset Default
          </button>
          <button
            className="btn btn-primary"
            onClick={handleSave}
            disabled={isSaving}
            style={{ display: 'flex', alignItems: 'center', gap: '8px' }}
          >
            {isSaving ? <Loader size={16} style={{ animation: 'spin 0.8s linear infinite' }} /> : <Save size={16} />}
            {isSaving ? 'Menyimpan...' : 'Simpan Preferensi Lokal'}
          </button>
        </div>
      </div>
    </div>
  );
};
