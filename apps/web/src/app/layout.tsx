import './globals.css';
import type { Metadata } from 'next';

export const metadata: Metadata = {
  title: 'Secure University Attendance System',
  description: 'Enterprise Attendance Management with Dynamic Single-Use QR & Atomic PostgreSQL Verification',
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <body className="min-h-screen flex flex-col bg-slate-900 text-slate-100">
        <header className="border-b border-slate-800 bg-slate-950/80 backdrop-blur px-6 py-4 flex items-center justify-between sticky top-0 z-50">
          <div className="flex items-center gap-3">
            <div className="h-9 w-9 rounded-lg bg-indigo-600 flex items-center justify-center font-bold text-white shadow-lg shadow-indigo-500/20">
              UA
            </div>
            <div>
              <h1 className="text-base font-semibold text-white">University Attendance Portal</h1>
              <p className="text-xs text-slate-400">Cryptographically Secure &bull; Single-Use QR Rotation</p>
            </div>
          </div>
          <nav className="flex items-center gap-4 text-sm font-medium">
            <a href="/" className="text-slate-300 hover:text-white transition">Dashboard</a>
            <a href="/reports" className="text-slate-300 hover:text-white transition">Reports</a>
            <a href="/admin" className="text-slate-300 hover:text-white transition">Admin Console</a>
          </nav>
        </header>
        <main className="flex-1">{children}</main>
        <footer className="border-t border-slate-800 py-4 px-6 text-center text-xs text-slate-500">
          &copy; {new Date().getFullYear()} University Attendance Management System &bull; Production Architecture
        </footer>
      </body>
    </html>
  );
}
