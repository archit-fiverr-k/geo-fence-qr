'use client';

import React, { useEffect, useState } from 'react';

interface ActiveSession {
  id: string;
  scheduleId: string;
  courseName: string;
  courseCode: string;
  facultyName: string;
  classroom: string;
  startedAt: string;
  status: string;
  presentCount: number;
}

interface Schedule {
  id: string;
  title: string;
  courseCode: string;
  courseName: string;
  facultyName: string;
  classroom: string;
  dayOfWeek: number;
  startTime: string;
  endTime: string;
}

export default function HomePage() {
  const [sessions, setSessions] = useState<ActiveSession[]>([]);
  const [schedules, setSchedules] = useState<Schedule[]>([]);
  const [loading, setLoading] = useState<boolean>(true);
  const [selectedScheduleId, setSelectedScheduleId] = useState<string>('');
  const [isStarting, setIsStarting] = useState<boolean>(false);

  const token = typeof window !== 'undefined' ? localStorage.getItem('auth_token') || 'dev-token-principal-user-001' : '';

  const loadData = async () => {
    try {
      const [sessRes, schedRes] = await Promise.all([
        fetch('/api/v1/attendance-sessions', { headers: { Authorization: `Bearer ${token}` } }),
        fetch('/api/v1/admin/schedules', { headers: { Authorization: `Bearer ${token}` } }),
      ]);

      if (sessRes.ok) {
        const data = await sessRes.json();
        setSessions(data.sessions || []);
      }
      if (schedRes.ok) {
        const data = await schedRes.json();
        setSchedules(data.schedules || []);
        if (data.schedules?.length > 0) {
          setSelectedScheduleId(data.schedules[0].id);
        }
      }
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  const handleStartSession = async () => {
    if (!selectedScheduleId) return;
    setIsStarting(true);
    try {
      const res = await fetch('/api/v1/attendance-sessions', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({
          scheduleId: selectedScheduleId,
          qrRefreshSeconds: 20,
        }),
      });

      const data = await res.json();
      if (data.success && data.session) {
        window.location.href = `/principal/live/${data.session.id}`;
      } else {
        alert(data.message || 'Could not start session');
      }
    } catch (e: any) {
      alert(e.message);
    } finally {
      setIsStarting(false);
    }
  };

  return (
    <div className="max-w-7xl mx-auto px-6 py-10">
      {/* Hero Header */}
      <div className="mb-10 text-center max-w-3xl mx-auto">
        <h1 className="text-4xl font-extrabold text-white tracking-tight mb-3">
          University Attendance Management System
        </h1>
        <p className="text-slate-400 text-base leading-relaxed">
          Production architecture powered by Next.js 14 Route Handlers, managed PostgreSQL, single-use dynamic QR rotation, and serverless authentication token verification.
        </p>
      </div>

      {/* Quick Launch & Active Sessions */}
      <div className="grid grid-cols-1 md:grid-cols-12 gap-8 mb-12">
        {/* Launch Attendance Session Card */}
        <div className="md:col-span-5 bg-slate-800/80 rounded-2xl p-6 border border-slate-700/80 shadow-xl flex flex-col justify-between">
          <div>
            <div className="flex items-center gap-2 mb-3">
              <span className="text-xl">🚀</span>
              <h2 className="text-lg font-bold text-white">Start Attendance Session</h2>
            </div>
            <p className="text-xs text-slate-400 mb-6">
              Select an authorized class lecture to initialize single-use dynamic QR code generation.
            </p>

            <div className="mb-6">
              <label className="block text-xs font-semibold text-slate-300 uppercase tracking-wider mb-2">
                Scheduled Course / Lecture
              </label>
              <select
                value={selectedScheduleId}
                onChange={(e) => setSelectedScheduleId(e.target.value)}
                className="w-full bg-slate-900 border border-slate-700 rounded-xl px-4 py-3 text-sm text-white focus:outline-none focus:border-indigo-500"
              >
                {schedules.map((s) => (
                  <option key={s.id} value={s.id}>
                    {s.courseCode} - {s.courseName} ({s.classroom})
                  </option>
                ))}
              </select>
            </div>
          </div>

          <button
            onClick={handleStartSession}
            disabled={isStarting || schedules.length === 0}
            className="w-full py-3.5 bg-indigo-600 hover:bg-indigo-500 active:scale-98 text-white font-semibold rounded-xl transition shadow-lg shadow-indigo-600/25 flex items-center justify-center gap-2"
          >
            {isStarting ? 'Initializing Session...' : 'Start Session & Display QR'}
          </button>
        </div>

        {/* Live Active Sessions Card */}
        <div className="md:col-span-7 bg-slate-800/80 rounded-2xl p-6 border border-slate-700/80 shadow-xl flex flex-col">
          <div className="flex items-center justify-between mb-4">
            <h2 className="text-lg font-bold text-white flex items-center gap-2">
              <span>Ongoing Active Sessions</span>
              <span className="px-2 py-0.5 rounded-full text-xs bg-indigo-500/20 text-indigo-400 font-mono">
                {sessions.length}
              </span>
            </h2>
            <button
              onClick={loadData}
              className="text-xs text-slate-400 hover:text-white transition"
            >
              Refresh ↻
            </button>
          </div>

          {sessions.length === 0 ? (
            <div className="flex-1 flex flex-col items-center justify-center py-12 text-center text-slate-500">
              <span className="text-4xl mb-2">🎓</span>
              <p className="text-sm font-medium">No attendance sessions currently running.</p>
              <p className="text-xs text-slate-500">Start a new session on the left to begin recording check-ins.</p>
            </div>
          ) : (
            <div className="space-y-3 overflow-y-auto max-h-[300px]">
              {sessions.map((sess) => (
                <div
                  key={sess.id}
                  className="p-4 bg-slate-900/60 rounded-xl border border-slate-700/70 flex items-center justify-between hover:border-slate-600 transition"
                >
                  <div>
                    <div className="font-semibold text-white text-sm">
                      {sess.courseCode} - {sess.courseName}
                    </div>
                    <div className="text-xs text-slate-400">
                      Instructor: {sess.facultyName} &bull; {sess.classroom}
                    </div>
                    <div className="text-xs text-emerald-400 font-medium mt-1">
                      {sess.presentCount} students marked present
                    </div>
                  </div>
                  <a
                    href={`/principal/live/${sess.id}`}
                    className="px-4 py-2 bg-indigo-600 hover:bg-indigo-500 text-white font-medium text-xs rounded-lg transition"
                  >
                    Open Live Screen &rarr;
                  </a>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Role Feature Cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-6">
        <div className="bg-slate-800/40 p-5 rounded-xl border border-slate-700/50">
          <div className="text-2xl mb-2">🛡️</div>
          <h3 className="font-bold text-white text-sm mb-1">Administrator</h3>
          <p className="text-xs text-slate-400 leading-relaxed">
            Manage university courses, faculty assignments, classrooms, student enrollments, and system audit logs.
          </p>
          <a href="/admin" className="text-xs text-indigo-400 hover:underline mt-3 inline-block">Manage Entities &rarr;</a>
        </div>
        <div className="bg-slate-800/40 p-5 rounded-xl border border-slate-700/50">
          <div className="text-2xl mb-2">👨‍🏫</div>
          <h3 className="font-bold text-white text-sm mb-1">Principal / Faculty</h3>
          <p className="text-xs text-slate-400 leading-relaxed">
            Start scheduled class sessions, display dynamically rotated QR codes, and monitor turnout in real time.
          </p>
        </div>
        <div className="bg-slate-800/40 p-5 rounded-xl border border-slate-700/50">
          <div className="text-2xl mb-2">📱</div>
          <h3 className="font-bold text-white text-sm mb-1">Student Mobile App</h3>
          <p className="text-xs text-slate-400 leading-relaxed">
            Flutter app with camera scanner, single-use redemption, attendance percentages, and course history.
          </p>
        </div>
        <div className="bg-slate-800/40 p-5 rounded-xl border border-slate-700/50">
          <div className="text-2xl mb-2">📊</div>
          <h3 className="font-bold text-white text-sm mb-1">Reports & Export</h3>
          <p className="text-xs text-slate-400 leading-relaxed">
            Generate department and course summaries, export official CSV attendance rosters, and review audit traces.
          </p>
          <a href="/reports" className="text-xs text-indigo-400 hover:underline mt-3 inline-block">View Reports &rarr;</a>
        </div>
      </div>
    </div>
  );
}
