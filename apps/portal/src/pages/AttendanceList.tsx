import { useMemo, useState } from 'react';
import { useParams } from 'react-router';
import { Badge, Button, EmptyState, Link, SegmentedControl, SegmentedControlItem, Table, Text, TextInput } from '@astryxdesign/core';
import { Lecture } from '../api';
import { clock, downloadCsv, LoadError, longDate, Page, RowsSkeleton, time12, useLoad } from '../ui';

type Entry = { student_id: string; roll_number: string; full_name: string; section: string | null; status: string; marked_at: string | null };
type Data = { lecture: Lecture; roster: Entry[]; presentCount: number; eligibleCount: number };

export function AttendanceList() {
  const { id } = useParams();
  const { data, error, reload } = useLoad<Data>(`/professor/classes/${id}/attendance`);
  const [filter, setFilter] = useState('all');
  const [search, setSearch] = useState('');
  const rows = useMemo(() => {
    const q = search.trim().toLowerCase();
    return (data?.roster ?? []).filter(
      (r) =>
        (filter === 'all' || (r.status === 'PRESENT') === (filter === 'present')) &&
        (!q || r.full_name.toLowerCase().includes(q) || r.roll_number?.toLowerCase().includes(q)),
    );
  }, [data, filter, search]);

  if (!data) {
    return <Page title="Attendance">{error ? <LoadError message={error} onRetry={reload} /> : <RowsSkeleton />}</Page>;
  }
  const { lecture: l, presentCount, eligibleCount } = data;
  const download = () =>
    downloadCsv(`${l.courseCode}-${l.classDate}.csv`, [
      ['Roll number', 'Name', 'Section', 'Status', 'Marked at'],
      ...data.roster.map((r) => [r.roll_number, r.full_name, r.section, r.status === 'PRESENT' ? 'Present' : 'Absent', r.marked_at ? clock(r.marked_at) : null]),
    ]);
  return (
    <Page
      title={l.courseName}
      meta={`${longDate(l.classDate)}, ${time12(l.startTime)} to ${time12(l.endTime)} · ${l.audience} · ${l.classroom ?? ''}`}
      actions={<Button label="Download CSV" variant="secondary" size="lg" onClick={download} />}>
      <Link href="/classes">Back to classes</Link>
      <div className="filters">
        <SegmentedControl label="Show" value={filter} onChange={setFilter} size="lg">
          <SegmentedControlItem value="all" label={`All ${eligibleCount}`} />
          <SegmentedControlItem value="present" label={`Present ${presentCount}`} />
          <SegmentedControlItem value="absent" label={`Absent ${eligibleCount - presentCount}`} />
        </SegmentedControl>
        <TextInput label="Search students" isLabelHidden placeholder="Search name or roll number" type="search" size="lg" value={search} onChange={setSearch} hasClear />
      </div>
      <div className="box box-scroll">
        {rows.length === 0 ? (
          <div style={{ padding: 24 }}>
            <EmptyState title={data.roster.length ? 'No students match' : 'No students in this class'} headingLevel={2} isCompact />
          </div>
        ) : (
          <Table<Entry>
            data={rows}
            idKey="student_id"
            columns={[
              { key: 'roll_number', header: 'Roll number' },
              { key: 'full_name', header: 'Name' },
              { key: 'section', header: 'Section' },
              { key: 'status', header: 'Status', renderCell: (r) => <Badge variant={r.status === 'PRESENT' ? 'success' : 'error'} label={r.status === 'PRESENT' ? 'Present' : 'Absent'} /> },
              { key: 'marked_at', header: 'Marked at', renderCell: (r) => <Text hasTabularNumbers>{r.marked_at ? clock(r.marked_at) : '–'}</Text> },
            ]}
          />
        )}
      </div>
    </Page>
  );
}
