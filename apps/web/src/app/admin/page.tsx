'use client';

import React, { useEffect, useState } from 'react';

export default function AdminConsolePage() {
  const [activeTab, setActiveTab] = useState<'users' | 'courses' | 'audit'>('users');
  const [users, setUsers] = useState<any[]>([]);
  const [courses, setCourses] = useState<any[]>([]);
  const [auditLogs, setAuditLogs] = useState<any[]>([]);
  const [loading, setLoading] = useState<boolean>(true);

  const token = typeof window !== 'undefined' ? localStorage.getItem('auth_token') || 'dev-token-principal-user-001' : '';

  useEffect(() => {
    Promise.all([
      fetch('/api/v1/admin/users', { headers: { Authorization: `Bearer ${token}` } }),
      fetch('/api/v1/admin/courses', { headers: { Authorization: `Bearer ${token}` } }),
      fetch('/api/v1/admin/audit-logs', { headers: { Authorization: `Bearer ${token}` } }),
    ])
      .then(async ([uRes, cRes, aRes]) => {
        if (uRes.ok) setUsers((await uRes.json()).users || []);
        if (cRes.ok) setCourses((await cRes.json()).courses || []);
        if (aRes.ok) setAuditLogs((await aRes.json()).logs || []);
      })
      .catch(console.error)
      .finally(() => setLoading(false));
  }, []);

  return (
    <div className="max-w-7xl mx-auto px-6 py-10">
      <div className="mb-8">
        <h1 className="text-3xl font-extrabold text-white">Administrative Management Console</h1>
        <p className="text-slate-400 text-sm">
          Institutional identity provisioning, course administration, and immutable security audit logs.
        </p>
      </div>

      {/* Tabs */}
      <div className="flex border-b border-slate-800 mb-6 gap-6 text-sm font-semibold">
        <button
          onClick={() => setActiveTab('users')}
          className={`pb-3 transition border-b-2 ${
            activeTab === 'users'
              ? 'border-indigo-500 text-white'
              : 'border-transparent text-slate-400 hover:text-slate-200'
          }`}
        >
          University Users ({users.length})
        </button>
        <button
          onClick={() => setActiveTab('courses')}
          className={`pb-3 transition border-b-2 ${
            activeTab === 'courses'
              ? 'border-indigo-500 text-white'
              : 'border-transparent text-slate-400 hover:text-slate-200'
          }`}
        >
          Courses & Curricula ({courses.length})
        </button>
        <button
          onClick={() => setActiveTab('audit')}
          className={`pb-3 transition border-b-2 ${
            activeTab === 'audit'
              ? 'border-indigo-500 text-white'
              : 'border-transparent text-slate-400 hover:text-slate-200'
          }`}
        >
          Security Audit Logs ({auditLogs.length})
        </button>
      </div>

      {loading ? (
        <div className="p-12 text-center text-slate-400">Loading console data...</div>
      ) : activeTab === 'users' ? (
        <div className="bg-slate-800/80 rounded-2xl border border-slate-700/80 overflow-hidden shadow-xl">
          <table className="w-full text-left text-xs">
            <thead className="bg-slate-950/60 text-slate-400 font-semibold border-b border-slate-700">
              <tr>
                <th className="p-4">Full Name</th>
                <th className="p-4">Email</th>
                <th className="p-4">Institutional ID</th>
                <th className="p-4">Role</th>
                <th className="p-4">Department</th>
                <th className="p-4">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-700/60 text-slate-300">
              {users.map((u) => (
                <tr key={u.id} className="hover:bg-slate-700/30 transition">
                  <td className="p-4 font-semibold text-white">{u.fullName}</td>
                  <td className="p-4 text-slate-400 font-mono">{u.email}</td>
                  <td className="p-4 font-mono">{u.studentIdNumber || u.facultyIdNumber || '—'}</td>
                  <td className="p-4">
                    <span className={`px-2 py-0.5 rounded text-[11px] font-bold ${
                      u.role === 'ADMINISTRATOR' ? 'bg-purple-500/20 text-purple-300' :
                      u.role === 'PRINCIPAL' ? 'bg-amber-500/20 text-amber-300' :
                      u.role === 'FACULTY' ? 'bg-blue-500/20 text-blue-300' :
                      'bg-emerald-500/20 text-emerald-300'
                    }`}>
                      {u.role}
                    </span>
                  </td>
                  <td className="p-4 text-slate-400">{u.department || 'General'}</td>
                  <td className="p-4">
                    <span className="px-2 py-0.5 rounded-full text-[10px] font-semibold bg-emerald-500/20 text-emerald-400">
                      {u.status}
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : activeTab === 'courses' ? (
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
          {courses.map((c) => (
            <div key={c.id} className="bg-slate-800/80 p-6 rounded-2xl border border-slate-700/80 shadow-lg">
              <div className="flex items-center justify-between mb-2">
                <span className="font-mono text-xs px-2 py-0.5 bg-indigo-500/20 text-indigo-300 rounded font-bold">
                  {c.courseCode}
                </span>
                <span className="text-xs text-slate-400">{c.credits} Credits</span>
              </div>
              <h3 className="font-bold text-white text-base mb-1">{c.courseName}</h3>
              <p className="text-xs text-slate-400 mb-4">{c.department?.name || 'Department'}</p>
              <div className="flex justify-between text-xs text-slate-400 border-t border-slate-700/60 pt-3">
                <span>{c._count?.enrollments || 0} Students Enrolled</span>
                <span>{c._count?.schedules || 0} Schedules</span>
              </div>
            </div>
          ))}
        </div>
      ) : (
        <div className="bg-slate-800/80 rounded-2xl border border-slate-700/80 overflow-hidden shadow-xl">
          <table className="w-full text-left text-xs">
            <thead className="bg-slate-950/60 text-slate-400 font-semibold border-b border-slate-700">
              <tr>
                <th className="p-4">Action</th>
                <th className="p-4">Entity</th>
                <th className="p-4">Performed By</th>
                <th className="p-4">Timestamp</th>
                <th className="p-4">Metadata</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-700/60 text-slate-300 font-mono text-[11px]">
              {auditLogs.map((log) => (
                <tr key={log.id} className="hover:bg-slate-700/30 transition">
                  <td className="p-4 font-bold text-indigo-400">{log.action}</td>
                  <td className="p-4 text-slate-300">{log.entityType} ({log.entityId.slice(0, 8)}...)</td>
                  <td className="p-4 text-slate-400">{log.performedByUser?.fullName || 'System / Service'}</td>
                  <td className="p-4 text-slate-400">{new Date(log.createdAt).toLocaleString()}</td>
                  <td className="p-4 text-slate-500 max-w-xs truncate">
                    {JSON.stringify(log.metadata)}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  );
}
