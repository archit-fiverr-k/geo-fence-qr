'use client';

import React, { useEffect, useState } from 'react';

export default function ReportsPage() {
  const [courses, setCourses] = useState<any[]>([]);
  const [departments, setDepartments] = useState<any[]>([]);
  const [selectedCourse, setSelectedCourse] = useState<string>('');
  const [selectedDept, setSelectedDept] = useState<string>('');
  const [startDate, setStartDate] = useState<string>('');
  const [endDate, setEndDate] = useState<string>('');
  const [records, setRecords] = useState<any[]>([]);
  const [loading, setLoading] = useState<boolean>(false);

  const token = typeof window !== 'undefined' ? localStorage.getItem('auth_token') || 'dev-token-principal-user-001' : '';

  useEffect(() => {
    // Load metadata
    Promise.all([
      fetch('/api/v1/admin/courses', { headers: { Authorization: `Bearer ${token}` } }),
      fetch('/api/v1/admin/departments', { headers: { Authorization: `Bearer ${token}` } }),
    ])
      .then(async ([cRes, dRes]) => {
        if (cRes.ok) setCourses((await cRes.json()).courses || []);
        if (dRes.ok) setDepartments((await dRes.json()).departments || []);
      })
      .catch(console.error);

    fetchReports();
  }, []);

  const fetchReports = async () => {
    setLoading(true);
    try {
      const params = new URLSearchParams();
      if (selectedCourse) params.append('courseId', selectedCourse);
      if (selectedDept) params.append('departmentId', selectedDept);
      if (startDate) params.append('startDate', startDate);
      if (endDate) params.append('endDate', endDate);

      const res = await fetch(`/api/v1/admin/reports/attendance?${params.toString()}`, {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (res.ok) {
        const data = await res.json();
        setRecords(data.records || []);
      }
    } catch (e) {
      console.error(e);
    } finally {
      setLoading(false);
    }
  };

  const handleExportCsv = () => {
    const params = new URLSearchParams();
    if (selectedCourse) params.append('courseId', selectedCourse);
    if (selectedDept) params.append('departmentId', selectedDept);
    if (startDate) params.append('startDate', startDate);
    if (endDate) params.append('endDate', endDate);
    params.append('format', 'csv');

    window.open(`/api/v1/admin/reports/attendance?${params.toString()}`, '_blank');
  };

  return (
    <div className="max-w-7xl mx-auto px-6 py-10">
      <div className="flex flex-wrap items-center justify-between gap-4 mb-8">
        <div>
          <h1 className="text-3xl font-extrabold text-white">Attendance Reports & Analytics</h1>
          <p className="text-slate-400 text-sm">
            Institutional attendance records with date-range filtering, department segmentation, and CSV export.
          </p>
        </div>
        <button
          onClick={handleExportCsv}
          className="px-5 py-2.5 bg-emerald-600 hover:bg-emerald-500 active:scale-95 text-white font-semibold text-sm rounded-xl transition shadow-lg shadow-emerald-600/20 flex items-center gap-2"
        >
          ⬇ Export CSV
        </button>
      </div>

      {/* Filter bar */}
      <div className="bg-slate-800/80 p-5 rounded-2xl border border-slate-700/80 shadow-lg mb-8 grid grid-cols-1 md:grid-cols-4 gap-4">
        <div>
          <label className="block text-xs font-semibold text-slate-300 uppercase mb-1">Department</label>
          <select
            value={selectedDept}
            onChange={(e) => setSelectedDept(e.target.value)}
            className="w-full bg-slate-900 border border-slate-700 rounded-lg px-3 py-2 text-xs text-white"
          >
            <option value="">All Departments</option>
            {departments.map((d) => (
              <option key={d.id} value={d.id}>{d.name} ({d.code})</option>
            ))}
          </select>
        </div>
        <div>
          <label className="block text-xs font-semibold text-slate-300 uppercase mb-1">Course</label>
          <select
            value={selectedCourse}
            onChange={(e) => setSelectedCourse(e.target.value)}
            className="w-full bg-slate-900 border border-slate-700 rounded-lg px-3 py-2 text-xs text-white"
          >
            <option value="">All Courses</option>
            {courses.map((c) => (
              <option key={c.id} value={c.id}>{c.courseCode} - {c.courseName}</option>
            ))}
          </select>
        </div>
        <div>
          <label className="block text-xs font-semibold text-slate-300 uppercase mb-1">Start Date</label>
          <input
            type="date"
            value={startDate}
            onChange={(e) => setStartDate(e.target.value)}
            className="w-full bg-slate-900 border border-slate-700 rounded-lg px-3 py-2 text-xs text-white"
          />
        </div>
        <div className="flex items-end">
          <button
            onClick={fetchReports}
            className="w-full py-2 bg-indigo-600 hover:bg-indigo-500 text-white font-medium text-xs rounded-lg transition"
          >
            Apply Filters
          </button>
        </div>
      </div>

      {/* Table */}
      <div className="bg-slate-800/80 rounded-2xl border border-slate-700/80 overflow-hidden shadow-xl">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-slate-950/60 text-slate-400 font-semibold border-b border-slate-700">
              <tr>
                <th className="p-4">Student ID</th>
                <th className="p-4">Student Name</th>
                <th className="p-4">Department</th>
                <th className="p-4">Course</th>
                <th className="p-4">Instructor</th>
                <th className="p-4">Marked At</th>
                <th className="p-4">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-700/60 text-slate-300">
              {loading ? (
                <tr>
                  <td colSpan={7} className="p-8 text-center text-slate-400">Loading attendance data...</td>
                </tr>
              ) : records.length === 0 ? (
                <tr>
                  <td colSpan={7} className="p-8 text-center text-slate-500">No attendance records found matching filters.</td>
                </tr>
              ) : (
                records.map((r) => (
                  <tr key={r.id} className="hover:bg-slate-700/30 transition">
                    <td className="p-4 font-mono font-medium text-white">{r.studentIdNumber}</td>
                    <td className="p-4 font-medium text-white">{r.studentName}</td>
                    <td className="p-4 text-slate-400">{r.department}</td>
                    <td className="p-4 font-mono">{r.courseCode}</td>
                    <td className="p-4 text-slate-400">{r.facultyName}</td>
                    <td className="p-4 text-slate-400">{new Date(r.markedAt).toLocaleString()}</td>
                    <td className="p-4">
                      <span className="px-2 py-0.5 rounded-full text-[11px] font-bold bg-emerald-500/20 text-emerald-400">
                        {r.status}
                      </span>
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
