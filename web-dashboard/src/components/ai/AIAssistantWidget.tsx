import React, { useState, useEffect, useRef } from 'react';
import {
  Bot,
  Send,
  X,
  Sparkles,
  RotateCcw,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { api } from '../../services/api';

interface Message {
  id: string;
  sender: 'user' | 'assistant';
  text: string;
  data?: any;
  timestamp: string;
}

interface AIAssistantResponse {
  pertanyaan: string;
  jawaban: string;
  data?: any;
  role?: string;
  suggested_questions?: string[];
}

const FAB_SIZE = 56;
const SAFE_MARGIN = 16;
const DRAG_THRESHOLD_PX = 5;
const FAB_STORAGE_KEY = 'pesantren_ai_fab_position_v1';

interface FabPosition {
  x: number;
  y: number;
}

const clampFabPosition = (x: number, y: number): FabPosition => {
  if (typeof window === 'undefined') return { x, y };
  const maxX = Math.max(SAFE_MARGIN, window.innerWidth - FAB_SIZE - SAFE_MARGIN);
  const maxY = Math.max(SAFE_MARGIN, window.innerHeight - FAB_SIZE - SAFE_MARGIN);
  return {
    x: Math.min(Math.max(x, SAFE_MARGIN), maxX),
    y: Math.min(Math.max(y, SAFE_MARGIN), maxY),
  };
};

const loadInitialFabPosition = (): FabPosition => {
  if (typeof window === 'undefined') return { x: 24, y: 24 };
  try {
    const raw = localStorage.getItem(FAB_STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (typeof parsed?.x === 'number' && typeof parsed?.y === 'number') {
        return clampFabPosition(parsed.x, parsed.y);
      }
    }
  } catch (_) {}
  return clampFabPosition(window.innerWidth - FAB_SIZE - 24, window.innerHeight - FAB_SIZE - 24);
};

export const AIAssistantWidget: React.FC = () => {
  const { user } = useAuth();
  const [isOpen, setIsOpen] = useState(false);
  const [inputQuestion, setInputQuestion] = useState('');
  const [loading, setLoading] = useState(false);
  const [suggestions, setSuggestions] = useState<string[]>([]);
  const [messages, setMessages] = useState<Message[]>([]);
  const messagesEndRef = useRef<HTMLDivElement>(null);

  const [fabPos, setFabPos] = useState<FabPosition>(() => loadInitialFabPosition());
  const [isDragging, setIsDragging] = useState(false);
  const [viewport, setViewport] = useState(() =>
    typeof window !== 'undefined'
      ? { w: window.innerWidth, h: window.innerHeight }
      : { w: 1280, h: 720 }
  );
  const justDraggedRef = useRef(false);

  // Jaga posisi tetap di dalam viewport saat ukuran jendela berubah
  useEffect(() => {
    const handleResize = () => {
      setViewport({ w: window.innerWidth, h: window.innerHeight });
      setFabPos((prev) => clampFabPosition(prev.x, prev.y));
    };
    window.addEventListener('resize', handleResize);
    return () => window.removeEventListener('resize', handleResize);
  }, []);

  const handleFabPointerDown = (e: React.PointerEvent<HTMLButtonElement>) => {
    if (e.button !== 0 && e.pointerType === 'mouse') return;
    const startClientX = e.clientX;
    const startClientY = e.clientY;
    const startX = fabPos.x;
    const startY = fabPos.y;
    let hasMoved = false;
    let latestPos = { x: startX, y: startY };

    setIsDragging(true);

    const handlePointerMove = (moveEvent: PointerEvent) => {
      const dx = moveEvent.clientX - startClientX;
      const dy = moveEvent.clientY - startClientY;
      if (!hasMoved && Math.hypot(dx, dy) > DRAG_THRESHOLD_PX) {
        hasMoved = true;
      }
      if (hasMoved) {
        latestPos = clampFabPosition(startX + dx, startY + dy);
        setFabPos(latestPos);
      }
    };

    const handlePointerUp = () => {
      window.removeEventListener('pointermove', handlePointerMove);
      window.removeEventListener('pointerup', handlePointerUp);
      window.removeEventListener('pointercancel', handlePointerUp);
      setIsDragging(false);

      if (hasMoved) {
        justDraggedRef.current = true;
        try {
          localStorage.setItem(FAB_STORAGE_KEY, JSON.stringify(latestPos));
        } catch (_) {}
        setTimeout(() => {
          justDraggedRef.current = false;
        }, 100);
      }
    };

    window.addEventListener('pointermove', handlePointerMove);
    window.addEventListener('pointerup', handlePointerUp);
    window.addEventListener('pointercancel', handlePointerUp);
  };

  const handleFabClick = () => {
    if (justDraggedRef.current) return;
    setIsOpen(true);
  };

  // Hitung posisi panel chat agar mengikuti sisi layar tombol dan tidak terpotong
  const panelWidth = Math.min(420, Math.max(280, viewport.w - SAFE_MARGIN * 2));
  const panelHeight = Math.min(620, Math.max(360, viewport.h - SAFE_MARGIN * 2));
  const isRightHalf = fabPos.x + FAB_SIZE / 2 >= viewport.w / 2;
  const isBottomHalf = fabPos.y + FAB_SIZE / 2 >= viewport.h / 2;
  const rawPanelLeft = isRightHalf ? fabPos.x + FAB_SIZE - panelWidth : fabPos.x;
  const rawPanelTop = isBottomHalf ? fabPos.y + FAB_SIZE - panelHeight : fabPos.y;
  const panelLeft = Math.min(
    Math.max(rawPanelLeft, SAFE_MARGIN),
    Math.max(SAFE_MARGIN, viewport.w - panelWidth - SAFE_MARGIN)
  );
  const panelTop = Math.min(
    Math.max(rawPanelTop, SAFE_MARGIN),
    Math.max(SAFE_MARGIN, viewport.h - panelHeight - SAFE_MARGIN)
  );

  const rawRole = String(user?.role || (user as any)?.role_nama || 'admin').toLowerCase();
  const role = rawRole === 'wali_santri' ? 'wali' : rawRole;

  // Role info badge config
  const roleConfig = (() => {
    switch (role) {
      case 'admin':
        return {
          title: 'Admin',
          scopeBadge: 'Akses Penuh Seluruh Sistem',
          desc: 'Dapat menanyakan seluruh data kehadiran, CCTV, guru, santri, dan statistik.',
        };
      case 'guru':
        return {
          title: 'Dewan Guru',
          scopeBadge: 'Akses Kelas & Jadwal Ampu',
          desc: 'Terbatas pada jadwal mengajar, santri binaan, dan presensi kelas.',
        };
      case 'santri':
        return {
          title: 'Santri',
          scopeBadge: 'Akses Privat Personal',
          desc: 'Khusus memantau jadwal belajar, presensi pribadi, dan rekapan nilai KBM.',
        };
      case 'wali':
        return {
          title: 'Wali Santri',
          scopeBadge: 'Monitoring Putra/Putri',
          desc: 'Khusus memantau jam masuk, riwayat kehadiran, dan jadwal belajar anak.',
        };
      default:
        return {
          title: 'Pengguna',
          scopeBadge: 'Akses Standar',
          desc: 'Akses data berbasis hak otorisasi akun.',
        };
    }
  })();

  // Inisialisasi saran pertanyaan & pesan selamat datang
  useEffect(() => {
    const fetchSuggestions = async () => {
      try {
        const res = await api.get<{ role: string; suggestions: string[] }>('/ai-assistant/suggestions');
        if (res?.suggestions?.length) {
          setSuggestions(res.suggestions);
        }
      } catch {
        // Fallback suggestions
        if (role === 'admin') {
          setSuggestions([
            'Bagaimana rekap kehadiran santri hari ini?',
            'Berapa jumlah total santri dan guru aktif?',
            'Bagaimana status kamera CCTV AI saat ini?',
            'Siapa saja santri yang belum hadir hari ini?',
          ]);
        } else if (role === 'guru') {
          setSuggestions([
            'Apa jadwal mengajar saya hari ini?',
            'Bagaimana kehadiran santri di kelas saya hari ini?',
            'Berapa santri di kelas binaan saya?',
          ]);
        } else if (role === 'santri') {
          setSuggestions([
            'Bagaimana status presensi saya hari ini?',
            'Jam berapa saya terdeteksi hadir oleh kamera AI?',
            'Apa jadwal belajar dan halaqah saya hari ini?',
            'Bagaimana rekapan nilai akademik saya?',
          ]);
        } else {
          setSuggestions([
            'Apakah anak saya sudah masuk pondok hari ini?',
            'Jam berapa anak saya terdeteksi oleh kamera AI?',
            'Apa jadwal pelajaran anak saya hari ini?',
          ]);
        }
      }
    };

    fetchSuggestions();

    const welcomeMsg: Message = {
      id: 'welcome',
      sender: 'assistant',
      text: `Assalamu'alaikum ${user?.nama_lengkap || 'Pengguna'}! Saya adalah Asisten AI Pesantren terintegrasi PostgreSQL.\nAnda berada pada Mode ${roleConfig.title} (${roleConfig.scopeBadge}). Ada yang bisa saya bantu hari ini?`,
      timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
    };

    setMessages([welcomeMsg]);
  }, [role, user?.nama_lengkap]);

  // Auto scroll ke bawah
  useEffect(() => {
    if (isOpen) {
      messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
    }
  }, [messages, isOpen]);

  const handleSend = async (questionToSend?: string) => {
    const q = (questionToSend || inputQuestion).trim();
    if (!q || loading) return;

    const userMsg: Message = {
      id: Date.now().toString(),
      sender: 'user',
      text: q,
      timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
    };

    setMessages((prev) => [...prev, userMsg]);
    setInputQuestion('');
    setLoading(true);

    try {
      const response = await api.post<AIAssistantResponse>('/ai-assistant/ask', {
        pertanyaan: q,
      });

      const aiMsg: Message = {
        id: (Date.now() + 1).toString(),
        sender: 'assistant',
        text: response.jawaban,
        data: response.data,
        timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
      };

      setMessages((prev) => [...prev, aiMsg]);

      if (response.suggested_questions?.length) {
        setSuggestions(response.suggested_questions);
      }
    } catch (err: any) {
      const errorMsg: Message = {
        id: (Date.now() + 1).toString(),
        sender: 'assistant',
        text: `⚠️ Maaf, terjadi kendala saat memproses pertanyaan Anda: ${err.message || 'Gagal terhubung ke AI Service'}. Silakan coba beberapa saat lagi.`,
        timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
      };
      setMessages((prev) => [...prev, errorMsg]);
    } finally {
      setLoading(false);
    }
  };

  const handleClear = () => {
    setMessages([
      {
        id: 'welcome-reset',
        sender: 'assistant',
        text: `Percakapan telah direset. Silakan ajukan pertanyaan baru seputar data dan kegiatan pondok.`,
        timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }),
      },
    ]);
  };

  return (
    <>
      {/* ── Keyframes & Styles ── */}
      <style>{`
        @keyframes pulseGlowButton {
          0%, 100% {
            box-shadow: 0 4px 20px rgba(11, 59, 36, 0.4), 0 0 12px rgba(212, 175, 55, 0.4);
          }
          50% {
            box-shadow: 0 8px 30px rgba(11, 59, 36, 0.6), 0 0 24px rgba(255, 230, 138, 0.8);
          }
        }
        @keyframes typingBounce {
          0%, 80%, 100% { transform: translateY(0); }
          40% { transform: translateY(-6px); }
        }
      `}</style>

      {/* ── Floating Circular Draggable Launcher Button ── */}
      {!isOpen && (
        <button
          type="button"
          onPointerDown={handleFabPointerDown}
          onClick={handleFabClick}
          title="Tanya Asisten AI (geser untuk memindahkan)"
          aria-label="Tanya Asisten AI (geser untuk memindahkan)"
          style={{
            position: 'fixed',
            top: `${fabPos.y}px`,
            left: `${fabPos.x}px`,
            width: `${FAB_SIZE}px`,
            height: `${FAB_SIZE}px`,
            padding: 0,
            zIndex: 999,
            display: 'flex',
            alignItems: 'center',
            justifyContent: 'center',
            borderRadius: '50%',
            background: 'linear-gradient(135deg, #0B3B24 0%, #062E1B 100%)',
            color: '#FFFFFF',
            border: '2px solid #D4AF37',
            cursor: isDragging ? 'grabbing' : 'grab',
            touchAction: 'none',
            userSelect: 'none',
            animation: isDragging ? 'none' : 'pulseGlowButton 3.5s ease-in-out infinite',
            transition: isDragging ? 'none' : 'transform 0.2s ease',
            boxShadow: '0 8px 24px rgba(11, 59, 36, 0.45)',
          }}
          onMouseEnter={(e) => {
            if (!isDragging) e.currentTarget.style.transform = 'scale(1.06)';
          }}
          onMouseLeave={(e) => {
            e.currentTarget.style.transform = 'scale(1)';
          }}
        >
          <Sparkles size={24} color="#FDE68A" />
          <span
            style={{
              position: 'absolute',
              top: '2px',
              right: '2px',
              width: '12px',
              height: '12px',
              borderRadius: '50%',
              backgroundColor: '#4ADE80',
              border: '2px solid #062E1B',
              boxShadow: '0 0 6px #4ADE80',
            }}
          />
        </button>
      )}

      {/* ── Expandable Floating Chat Modal ── */}
      {isOpen && (
        <div
          style={{
            position: 'fixed',
            top: `${panelTop}px`,
            left: `${panelLeft}px`,
            width: `${panelWidth}px`,
            height: `${panelHeight}px`,
            backgroundColor: '#FFFFFF',
            borderRadius: '24px',
            boxShadow: '0 25px 60px -15px rgba(11, 59, 36, 0.35), 0 10px 25px -5px rgba(0, 0, 0, 0.15)',
            border: '1.5px solid rgba(212, 175, 55, 0.45)',
            display: 'flex',
            flexDirection: 'column',
            overflow: 'hidden',
            zIndex: 1000,
            fontFamily: "'Plus Jakarta Sans', sans-serif",
          }}
        >
          {/* Header */}
          <div
            style={{
              padding: '16px 20px',
              background: 'linear-gradient(135deg, #0B3B24 0%, #062E1B 100%)',
              color: '#FFFFFF',
              borderBottom: '1px solid rgba(212, 175, 55, 0.3)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '12px' }}>
              <div
                style={{
                  width: '38px',
                  height: '38px',
                  borderRadius: '50%',
                  background: 'radial-gradient(circle, rgba(16, 78, 48, 0.9) 0%, rgba(6, 42, 24, 0.98) 100%)',
                  border: '1.5px solid #D4AF37',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'center',
                  boxShadow: '0 0 12px rgba(212, 175, 55, 0.4)',
                }}
              >
                <Bot size={20} color="#FDE68A" />
              </div>
              <div>
                <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                  <h3 style={{ margin: 0, fontSize: '0.96rem', fontWeight: 800, color: '#FFF7D6' }}>
                    Asisten AI Pesantren
                  </h3>
                  <span
                    style={{
                      width: '8px',
                      height: '8px',
                      borderRadius: '50%',
                      backgroundColor: '#4ADE80',
                      boxShadow: '0 0 6px #4ADE80',
                    }}
                  />
                </div>
                <div style={{ fontSize: '0.68rem', color: '#D4AF37', fontWeight: 600 }}>
                  {roleConfig.title} • {roleConfig.scopeBadge}
                </div>
              </div>
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: '6px' }}>
              <button
                onClick={handleClear}
                title="Reset percakapan"
                style={{
                  background: 'rgba(255, 255, 255, 0.1)',
                  border: 'none',
                  borderRadius: '8px',
                  padding: '6px',
                  color: '#FAF6EA',
                  cursor: 'pointer',
                  display: 'flex',
                  alignItems: 'center',
                }}
              >
                <RotateCcw size={16} />
              </button>
              <button
                onClick={() => setIsOpen(false)}
                title="Tutup"
                style={{
                  background: 'rgba(255, 255, 255, 0.1)',
                  border: 'none',
                  borderRadius: '8px',
                  padding: '6px',
                  color: '#FAF6EA',
                  cursor: 'pointer',
                  display: 'flex',
                  alignItems: 'center',
                }}
              >
                <X size={18} />
              </button>
            </div>
          </div>

          {/* RBAC Info Bar */}
          <div
            style={{
              padding: '8px 16px',
              backgroundColor: '#F8FAFC',
              borderBottom: '1px solid #E2E8F0',
              fontSize: '0.70rem',
              color: '#64748B',
              display: 'flex',
              alignItems: 'center',
              gap: '6px',
            }}
          >
            <Sparkles size={12} color="#D4AF37" />
            <span>{roleConfig.desc}</span>
          </div>

          {/* Chat Messages Body */}
          <div
            style={{
              flex: 1,
              padding: '16px',
              overflowY: 'auto',
              backgroundColor: '#F9FBFA',
              display: 'flex',
              flexDirection: 'column',
              gap: '14px',
            }}
          >
            {messages.map((m) => {
              const isUser = m.sender === 'user';
              return (
                <div
                  key={m.id}
                  style={{
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: isUser ? 'flex-end' : 'flex-start',
                  }}
                >
                  <div
                    style={{
                      maxWidth: '86%',
                      padding: '12px 14px',
                      borderRadius: isUser ? '16px 16px 2px 16px' : '16px 16px 16px 2px',
                      backgroundColor: isUser ? '#0B3B24' : '#FFFFFF',
                      color: isUser ? '#FFFFFF' : '#1E293B',
                      fontSize: '0.84rem',
                      lineHeight: 1.5,
                      boxShadow: '0 2px 8px rgba(0, 0, 0, 0.06)',
                      border: isUser ? '1px solid rgba(212, 175, 55, 0.3)' : '1px solid #E2E8F0',
                      whiteSpace: 'pre-line',
                    }}
                  >
                    {m.text}
                  </div>
                  <span
                    style={{
                      fontSize: '0.64rem',
                      color: '#94A3B8',
                      marginTop: '4px',
                      paddingLeft: '4px',
                      paddingRight: '4px',
                    }}
                  >
                    {m.timestamp}
                  </span>
                </div>
              );
            })}

            {loading && (
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px', padding: '8px 12px' }}>
                <div
                  style={{
                    width: '28px',
                    height: '28px',
                    borderRadius: '50%',
                    backgroundColor: '#EAF3EC',
                    border: '1px solid #C5E0CC',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                  }}
                >
                  <Bot size={15} color="#135C35" />
                </div>
                <div style={{ display: 'flex', gap: '4px' }}>
                  <span style={{ width: '6px', height: '6px', borderRadius: '50%', backgroundColor: '#0B3B24', animation: 'typingBounce 1.2s infinite ease-in-out' }} />
                  <span style={{ width: '6px', height: '6px', borderRadius: '50%', backgroundColor: '#0B3B24', animation: 'typingBounce 1.2s infinite ease-in-out 0.2s' }} />
                  <span style={{ width: '6px', height: '6px', borderRadius: '50%', backgroundColor: '#0B3B24', animation: 'typingBounce 1.2s infinite ease-in-out 0.4s' }} />
                </div>
                <span style={{ fontSize: '0.74rem', color: '#64748B', fontStyle: 'italic' }}>
                  Memproses kueri database...
                </span>
              </div>
            )}

            <div ref={messagesEndRef} />
          </div>

          {/* Quick Suggestions Chips */}
          {suggestions.length > 0 && (
            <div
              style={{
                padding: '8px 14px',
                backgroundColor: '#FFFFFF',
                borderTop: '1px solid #F1F5F9',
                display: 'flex',
                gap: '6px',
                overflowX: 'auto',
                whiteSpace: 'nowrap',
              }}
            >
              {suggestions.map((s, idx) => (
                <button
                  key={idx}
                  onClick={() => handleSend(s)}
                  disabled={loading}
                  style={{
                    padding: '4px 10px',
                    borderRadius: '999px',
                    border: '1px solid #C5E0CC',
                    backgroundColor: '#EBF3ED',
                    color: '#0B3B24',
                    fontSize: '0.70rem',
                    fontWeight: 600,
                    cursor: loading ? 'not-allowed' : 'pointer',
                    flexShrink: 0,
                    transition: 'all 0.15s ease',
                  }}
                  onMouseEnter={(e) => {
                    e.currentTarget.style.backgroundColor = '#0B3B24';
                    e.currentTarget.style.color = '#FFFFFF';
                  }}
                  onMouseLeave={(e) => {
                    e.currentTarget.style.backgroundColor = '#EBF3ED';
                    e.currentTarget.style.color = '#0B3B24';
                  }}
                >
                  {s}
                </button>
              ))}
            </div>
          )}

          {/* Input Footer */}
          <form
            onSubmit={(e) => {
              e.preventDefault();
              handleSend();
            }}
            style={{
              padding: '12px 14px',
              backgroundColor: '#FFFFFF',
              borderTop: '1px solid #E2E8F0',
              display: 'flex',
              gap: '8px',
              alignItems: 'center',
            }}
          >
            <input
              type="text"
              value={inputQuestion}
              onChange={(e) => setInputQuestion(e.target.value)}
              placeholder={
                role === 'admin'
                  ? 'Tanyakan rekap presensi, nama santri, jadwal, CCTV...'
                  : 'Tanyakan informasi sesuai peran Anda...'
              }
              disabled={loading}
              style={{
                flex: 1,
                padding: '10px 14px',
                borderRadius: '12px',
                border: '1.5px solid #E2E8F0',
                fontSize: '0.84rem',
                color: '#0F172A',
                outline: 'none',
              }}
              onFocus={(e) => {
                e.target.style.borderColor = '#0B3B24';
              }}
              onBlur={(e) => {
                e.target.style.borderColor = '#E2E8F0';
              }}
            />
            <button
              type="submit"
              disabled={loading || !inputQuestion.trim()}
              style={{
                width: '40px',
                height: '40px',
                borderRadius: '12px',
                background: inputQuestion.trim() && !loading ? 'linear-gradient(135deg, #0B3B24 0%, #062E1B 100%)' : '#E2E8F0',
                border: '1px solid rgba(212, 175, 55, 0.4)',
                color: '#FFFFFF',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                cursor: inputQuestion.trim() && !loading ? 'pointer' : 'not-allowed',
                transition: 'all 0.15s ease',
                flexShrink: 0,
              }}
            >
              <Send size={16} color={inputQuestion.trim() && !loading ? '#FDE68A' : '#94A3B8'} />
            </button>
          </form>
        </div>
      )}
    </>
  );
};
