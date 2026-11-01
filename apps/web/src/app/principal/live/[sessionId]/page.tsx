'use client';

import React, { useEffect, useState, useRef } from 'react';
import QRCode from 'qrcode';

interface SessionData {
  id: string;
  status: string;
  scheduleId: string;
  courseName: string;
  courseCode: string;
  facultyName: string;
  classroom: string;
  startedAt: string;
  endedAt?: string;
  qrRefreshSeconds: number;
  totalEnrolled: number;
  presentCount: number;
  remainingCount: number;
  currentQr: {
    id: string;
    token: string;
    generation: number;
    expiresAt: string;
    expiresInSeconds: number;
  } | null;
  recentCheckIns: Array<{
    recordId: string;
    studentName: string;
    studentIdNumber: string;
    markedAt: string;
    status: string;
  }>;
}

export default function PrincipalLiveSessionPage({
  params,
}: {
  params: { sessionId: string };
}) {
  const { sessionId } = params;
  const [session, setSession] = useState<SessionData | null>(null);
  const [qrDataUrl, setQrDataUrl] = useState<string>('');
  const [secondsRemaining, setSecondsRemaining] = useState<number>(20);
  const [loading, setLoading] = useState<boolean>(true);
  const [error, setError] = useState<string | null>(null);
  const [isRotating, setIsRotating] = useState<boolean>(false);
  const [isEnding, setIsEnding] = useState<boolean>(false);
  const [endedSummary, setEndedSummary] = useState<any | null>(null);

  // Poll session state
  const fetchSession = async () => {
    try {
      // In web dashboard preview, use default dev token or stored auth token
      const token = typeof window !== 'undefined' ? localStorage.getItem('auth_token') || 'dev-token-principal-user-001' : '';
      const res = await fetch(`/api/v1/attendance-sessions/${sessionId}`, {
        headers: {
          Authorization: `Bearer ${token}`,
        },
      });

      if (!res.ok) {
        throw new Error(`Failed to load session (HTTP ${res.status})`);
      }

      const data = await res.json();
      if (data.success && data.session) {
        setSession(data.session);
        if (data.session.currentQr) {
          setSecondsRemaining(data.session.currentQr.expiresInSeconds);
          // Render QR image
          QRCode.toDataURL(data.session.currentQr.token, {
            width: 320,
            margin: 2,
            color: { dark: '#0f172a', light: '#ffffff' },
          }).then(setQrDataUrl);
        }
      }
    } catch (err: any) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchSession();
    const interval = setInterval(fetchSession, 2500);
    return () => clearInterval(interval);
  }, [sessionId]);

  // Local second-by-second countdown ticker
  useEffect(() => {
    const timer = setInterval(() => {
      setSecondsRemaining((prev) => (prev > 0 ? prev - 1 : 0));
    }, 1000);
    return () => clearInterval(timer);
  }, []);

  const handleManualRotate = async () => {
    setIsRotating(true);
    try {
      const token = localStorage.getItem('auth_token') || 'dev-token-principal-user-001';
      const res = await fetch(`/api/v1/attendance-sessions/${sessionId}/qr`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}` },
      });
      if (res.ok) {
        await fetchSession();
      }
    } catch (err) {
      console.error(err);
    } finally {
      setIsRotating(false);
    }
  };

  const handleEndSession = async () => {
    if (!confirm('Are you sure you want to end this attendance session? No further check-ins will be accepted.')) {
      return;
    }
    setIsEnding(true);
    try {
      const token = localStorage.getItem('auth_token') || 'dev-token-principal-user-001';
      const res = await fetch(`/api/v1/attendance-sessions/${sessionId}/end`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}` },
      });
      const data = await res.json();
      if (data.success) {
        setEndedSummary(data.summary);
      }
    } catch (err) {
      console.error(err);
    } finally {
      setIsEnding(false);
    }
  };

  if (loading) {
    return (
      <div className="flex h-[80vh] items-center justify-center">
        <div className="text-center">
          <div className="h-10 w-10 animate-spin rounded-full border-4 border-indigo-500 border-t-transparent mx-auto mb-4"></div>
          <p className="text-slate-400">Connecting to attendance session...</p>
        </div>
      </div>
    );
  }

  if (endedSummary) {
    return (
      <div className="max-w-xl mx-auto my-16 p-8 bg-slate-800 rounded-2xl border border-slate-700 shadow-2xl text-center">
        <div className="w-16 h-16 bg-emerald-500/20 text-emerald-400 rounded-full flex items-center justify-center mx-auto mb-6 text-2xl font-bold">
          ✓
        </div>
        <h2 className="text-2xl font-bold text-white mb-2">Attendance Session Completed</h2>
        <p className="text-slate-400 mb-6">Session #{sessionId.slice(0, 8)} has ended and records are finalized.</p>
        <div className="grid grid-cols-3 gap-4 mb-8">
          <div className="bg-slate-900/60 p-4 rounded-xl">
            <div className="text-2xl font-bold text-white">{endedSummary.totalEnrolled}</div>
            <div className="text-xs text-slate-400">Enrolled</div>
          </div>
          <div className="bg-slate-900/60 p-4 rounded-xl">
            <div className="text-2xl font-bold text-emerald-400">{endedSummary.presentCount}</div>
            <div className="text-xs text-slate-400">Present</div>
          </div>
          <div className="bg-slate-900/60 p-4 rounded-xl">
            <div className="text-2xl font-bold text-indigo-400">{endedSummary.attendancePercentage}%</div>
            <div className="text-xs text-slate-400">Turnout</div>
          </div>
        </div>
        <div className="flex gap-4 justify-center">
          <a href="/reports" className="px-5 py-2.5 rounded-lg bg-indigo-600 hover:bg-indigo-500 text-white font-medium text-sm transition">
            Export Report (CSV)
          </a>
          <a href="/" className="px-5 py-2.5 rounded-lg bg-slate-700 hover:bg-slate-600 text-white font-medium text-sm transition">
            Return to Dashboard
          </a>
        </div>
      </div>
    );
  }

  if (!session) {
    return (
      <div className="max-w-md mx-auto my-16 p-6 bg-red-950/40 border border-red-800 rounded-xl text-center">
        <h2 className="text-lg font-bold text-red-200 mb-2">Session Not Found</h2>
        <p className="text-sm text-red-400">{error || 'Could not locate attendance session'}</p>
        <a href="/" className="inline-block mt-4 text-indigo-400 hover:underline text-sm">Back to Dashboard</a>
      </div>
    );
  }

  const attendancePercent = session.totalEnrolled > 0
    ? Math.round((session.presentCount / session.totalEnrolled) * 100)
    : 0;

  return (
    <div className="max-w-7xl mx-auto px-6 py-8">
      {/* Header bar */}
      <div className="flex flex-wrap items-center justify-between gap-4 mb-8 bg-slate-800/80 p-6 rounded-2xl border border-slate-700/80 backdrop-blur">
        <div>
          <div className="flex items-center gap-2 mb-1">
            <span className="px-2.5 py-0.5 rounded-full text-xs font-semibold bg-emerald-500/20 text-emerald-400 border border-emerald-500/30">
              ● LIVE SESSION
            </span>
            <span className="text-xs text-slate-400 font-mono">#{session.id.slice(0, 8)}</span>
          </div>
          <h1 className="text-2xl font-bold text-white">{session.courseName} ({session.courseCode})</h1>
          <p className="text-sm text-slate-400">
            Instructor: {session.facultyName} &bull; Room: {session.classroom} &bull; Started at {new Date(session.startedAt).toLocaleTimeString()}
          </p>
        </div>
        <div className="flex items-center gap-3">
          <button
            onClick={handleManualRotate}
            disabled={isRotating}
            className="px-4 py-2 bg-slate-700 hover:bg-slate-600 active:scale-95 text-slate-200 text-sm font-medium rounded-xl transition flex items-center gap-2"
          >
            🔄 Rotate QR
          </button>
          <button
            onClick={handleEndSession}
            disabled={isEnding}
            className="px-4 py-2 bg-rose-600 hover:bg-rose-500 active:scale-95 text-white text-sm font-medium rounded-xl transition shadow-lg shadow-rose-600/20"
          >
            ⏹ End Session
          </button>
        </div>
      </div>

      {/* Main Grid */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-8">
        {/* Left: Dynamic QR Code & Countdown */}
        <div className="lg:col-span-7 bg-slate-800/60 rounded-3xl p-8 border border-slate-700 flex flex-col items-center justify-center text-center shadow-2xl relative overflow-hidden">
          <div className="mb-4">
            <div className="inline-flex items-center gap-2 px-3 py-1 bg-indigo-500/10 border border-indigo-500/30 rounded-full text-indigo-400 text-xs font-semibold">
              <span>Token Gen: #{session.currentQr?.generation || 1}</span>
              <span>&bull;</span>
              <span>Single-Use Consumption</span>
            </div>
          </div>

          {/* QR Code Container */}
          <div className="p-4 bg-white rounded-2xl shadow-2xl border-4 border-slate-600 mb-6 transition-all duration-300">
            {qrDataUrl ? (
              <img src={qrDataUrl} alt="Dynamic Attendance QR" className="w-72 h-72 rounded-lg" />
            ) : (
              <div className="w-72 h-72 flex items-center justify-center bg-slate-100 text-slate-400">
                Generating QR...
              </div>
            )}
          </div>

          {/* Countdown timer */}
          <div className="w-full max-w-xs mb-3">
            <div className="flex justify-between text-xs font-semibold mb-1">
              <span className="text-slate-400">Rotation Countdown</span>
              <span className={secondsRemaining <= 5 ? 'text-rose-400 font-bold animate-pulse' : 'text-indigo-400 font-bold'}>
                {secondsRemaining}s
              </span>
            </div>
            <div className="w-full bg-slate-700 rounded-full h-2 overflow-hidden">
              <div
                className={`h-full transition-all duration-1000 ${
                  secondsRemaining <= 5 ? 'bg-rose-500' : 'bg-indigo-500'
                }`}
                style={{ width: `${(secondsRemaining / (session.qrRefreshSeconds || 20)) * 100}%` }}
              ></div>
            </div>
          </div>
          <p className="text-xs text-slate-400 max-w-sm">
            This QR code refreshes automatically every {session.qrRefreshSeconds}s and rotates immediately upon each successful student scan.
          </p>
        </div>

        {/* Right: Real-time Stats & Scans Feed */}
        <div className="lg:col-span-5 flex flex-col gap-6">
          {/* Key Metric Cards */}
          <div className="grid grid-cols-3 gap-4">
            <div className="bg-slate-800/80 p-5 rounded-2xl border border-slate-700">
              <span className="text-xs text-slate-400 font-medium">Present</span>
              <div className="text-3xl font-extrabold text-emerald-400 mt-1">{session.presentCount}</div>
              <span className="text-xs text-slate-500">{attendancePercent}% of class</span>
            </div>
            <div className="bg-slate-800/80 p-5 rounded-2xl border border-slate-700">
              <span className="text-xs text-slate-400 font-medium">Remaining</span>
              <div className="text-3xl font-extrabold text-amber-400 mt-1">{session.remainingCount}</div>
              <span className="text-xs text-slate-500">Unrecorded</span>
            </div>
            <div className="bg-slate-800/80 p-5 rounded-2xl border border-slate-700">
              <span className="text-xs text-slate-400 font-medium">Enrolled</span>
              <div className="text-3xl font-extrabold text-white mt-1">{session.totalEnrolled}</div>
              <span className="text-xs text-slate-500">Total in Course</span>
            </div>
          </div>

          {/* Recent Scans Feed */}
          <div className="bg-slate-800/80 rounded-2xl border border-slate-700 p-6 flex-1 flex flex-col">
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-base font-bold text-white flex items-center gap-2">
                <span>Recent Check-ins</span>
                <span className="text-xs font-normal text-slate-400">({session.recentCheckIns.length})</span>
              </h3>
              <span className="text-xs text-emerald-400 flex items-center gap-1 font-mono">
                <span className="h-2 w-2 rounded-full bg-emerald-400 animate-ping"></span>
                SYNCED
              </span>
            </div>

            {session.recentCheckIns.length === 0 ? (
              <div className="flex-1 flex flex-col items-center justify-center text-center p-6 text-slate-500">
                <span className="text-3xl mb-2">📱</span>
                <p className="text-sm font-medium">Waiting for first student scan...</p>
                <p className="text-xs text-slate-500">Students should open the mobile app and scan the screen</p>
              </div>
            ) : (
              <div className="space-y-3 overflow-y-auto max-h-[360px] pr-1">
                {session.recentCheckIns.map((checkin, idx) => (
                  <div
                    key={checkin.recordId}
                    className={`flex items-center justify-between p-3 rounded-xl border ${
                      idx === 0
                        ? 'bg-emerald-500/10 border-emerald-500/40 text-emerald-200'
                        : 'bg-slate-900/40 border-slate-700/60 text-slate-300'
                    }`}
                  >
                    <div>
                      <div className="font-semibold text-sm text-white flex items-center gap-2">
                        {checkin.studentName}
                        {idx === 0 && (
                          <span className="text-[10px] px-1.5 py-0.5 rounded bg-emerald-500/30 text-emerald-300 font-mono">
                            LATEST
                          </span>
                        )}
                      </div>
                      <div className="text-xs text-slate-400 font-mono">{checkin.studentIdNumber}</div>
                    </div>
                    <div className="text-right">
                      <span className="px-2 py-0.5 rounded text-[11px] font-bold bg-emerald-500/20 text-emerald-400">
                        {checkin.status}
                      </span>
                      <div className="text-[11px] text-slate-500 mt-0.5">
                        {new Date(checkin.markedAt).toLocaleTimeString()}
                      </div>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}
