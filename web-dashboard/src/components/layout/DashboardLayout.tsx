import React, { useState, useEffect } from 'react';
import { Sidebar } from './Sidebar';
import { Header } from './Header';
import { AIAssistantWidget } from '../ai/AIAssistantWidget';

interface DashboardLayoutProps {
  currentTab: string;
  setCurrentTab: (tab: string) => void;
  children: React.ReactNode;
}

export const DashboardLayout: React.FC<DashboardLayoutProps> = ({
  currentTab,
  setCurrentTab,
  children,
}) => {
  const [sidebarOpen, setSidebarOpen] = useState(false);

  // Menutup sidebar overlay ketika tombol Escape ditekan
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && sidebarOpen) {
        setSidebarOpen(false);
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [sidebarOpen]);

  return (
    <div
      style={{
        position: 'relative',
        minHeight: '100vh',
        width: '100%',
        backgroundColor: 'var(--bg-app)',
        overflowX: 'hidden',
      }}
    >
      {/* Backdrop Overlay Gelap Transparan di Belakang Sidebar */}
      <div
        onClick={() => setSidebarOpen(false)}
        style={{
          position: 'fixed',
          inset: 0,
          backgroundColor: 'rgba(0, 0, 0, 0.45)',
          backdropFilter: 'blur(3px)',
          WebkitBackdropFilter: 'blur(3px)',
          zIndex: 40,
          opacity: sidebarOpen ? 1 : 0,
          pointerEvents: sidebarOpen ? 'auto' : 'none',
          transition: 'opacity 0.25s ease-in-out',
        }}
        aria-hidden="true"
      />

      {/* Floating Overlay Drawer Sidebar (Melayang di atas Konten, Bebas Geser Konten) */}
      <Sidebar
        activeTab={currentTab}
        setActiveTab={setCurrentTab}
        isOpen={sidebarOpen}
        setIsOpen={setSidebarOpen}
        collapsed={!sidebarOpen}
        setCollapsed={(c) => setSidebarOpen(!c)}
      />

      {/* Main Content Area - Lebar 100% Penuh, Tidak Pernah Tergeser/Lompat Saat Sidebar Buka/Tutup */}
      <div
        style={{
          width: '100%',
          minWidth: 0,
          display: 'flex',
          flexDirection: 'column',
          minHeight: '100vh',
        }}
      >
        <Header
          currentTab={currentTab}
          onNavigate={setCurrentTab}
          onToggleSidebar={() => setSidebarOpen(!sidebarOpen)}
          isSidebarOpen={sidebarOpen}
        />

        <main
          style={{
            flex: 1,
            padding: '28px',
            maxWidth: '1600px',
            width: '100%',
            margin: '0 auto',
          }}
        >
          {children}
        </main>
      </div>

      {/* Floating Interactive AI Assistant */}
      <AIAssistantWidget />
    </div>
  );
};
