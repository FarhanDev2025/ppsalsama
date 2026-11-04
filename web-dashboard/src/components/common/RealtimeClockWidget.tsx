// web-dashboard/src/components/common/RealtimeClockWidget.tsx
// Widget Jam Digital Emas Real-Time (Detik Berjalan) & Penanggalan Hijriah Identik Tampilan Mobile

import React, { useState, useEffect } from 'react';
import { Clock, Calendar, Sparkles } from 'lucide-react';
import { formatFullHeaderDate } from '../../utils/hijriDate';

interface RealtimeClockWidgetProps {
  className?: string;
  roleTitle?: string;
}

export const RealtimeClockWidget: React.FC<RealtimeClockWidgetProps> = ({
  className = '',
  roleTitle,
}) => {
  const [currentTime, setCurrentTime] = useState<Date>(new Date());

  useEffect(() => {
    const timer = setInterval(() => {
      setCurrentTime(new Date());
    }, 1000);
    return () => clearInterval(timer);
  }, []);

  const hours = String(currentTime.getHours()).padStart(2, '0');
  const minutes = String(currentTime.getMinutes()).padStart(2, '0');
  const seconds = String(currentTime.getSeconds()).padStart(2, '0');

  const fullDateString = formatFullHeaderDate(currentTime);

  return (
    <div
      className={`relative overflow-hidden rounded-2xl bg-gradient-to-r from-emerald-900 via-emerald-800 to-teal-900 p-4 sm:p-5 text-white shadow-lg border border-emerald-700/50 ${className}`}
    >
      {/* Decorative Background Ornaments */}
      <div className="absolute -right-8 -top-8 w-36 h-36 rounded-full bg-emerald-500/10 blur-2xl pointer-events-none" />
      <div className="absolute -left-8 -bottom-8 w-36 h-36 rounded-full bg-amber-500/10 blur-2xl pointer-events-none" />

      <div className="relative z-10 flex flex-col sm:flex-row items-center justify-between gap-4">
        {/* Left: Role Info & Date */}
        <div className="flex items-center gap-3 w-full sm:w-auto">
          <div className="w-12 h-12 rounded-xl bg-gradient-to-br from-amber-400/20 to-emerald-500/20 border border-amber-400/30 flex items-center justify-center shrink-0 shadow-inner">
            <Clock className="w-6 h-6 text-amber-400 animate-pulse" />
          </div>
          <div>
            {roleTitle && (
              <div className="flex items-center gap-1.5 text-xs font-semibold text-emerald-200 uppercase tracking-wider mb-0.5">
                <Sparkles className="w-3.5 h-3.5 text-amber-400" />
                <span>{roleTitle}</span>
              </div>
            )}
            <div className="flex items-center gap-2 text-sm sm:text-base font-medium text-emerald-50">
              <Calendar className="w-4 h-4 text-amber-400 shrink-0" />
              <span className="font-semibold tracking-wide drop-shadow-sm">{fullDateString}</span>
            </div>
            <div className="text-xs text-emerald-300/80 mt-0.5 font-medium">
              Sistem Presensi AI Terintegrasi Pesantren • Sinkronisasi Server 100%
            </div>
          </div>
        </div>

        {/* Right: Golden Digital Clock with Ticking Seconds */}
        <div className="flex items-center gap-3 bg-black/30 backdrop-blur-md px-4 py-2 sm:py-2.5 rounded-xl border border-amber-400/30 shadow-inner w-full sm:w-auto justify-center">
          <div className="flex items-baseline font-mono font-black tracking-widest text-amber-400 drop-shadow-[0_0_12px_rgba(251,191,36,0.4)]">
            <span className="text-2xl sm:text-3xl text-amber-300">{hours}</span>
            <span className="text-2xl sm:text-3xl text-amber-400 mx-0.5 animate-pulse">:</span>
            <span className="text-2xl sm:text-3xl text-amber-300">{minutes}</span>
            <span className="text-xl sm:text-2xl text-amber-400 mx-0.5 animate-pulse">:</span>
            <span className="text-lg sm:text-xl text-amber-400/90">{seconds}</span>
          </div>
          <div className="flex flex-col items-center pl-2 border-l border-white/10">
            <span className="text-[10px] font-bold tracking-wider text-amber-400">WIB</span>
            <span className="inline-block w-2 h-2 rounded-full bg-emerald-400 animate-ping mt-1" />
          </div>
        </div>
      </div>
    </div>
  );
};
