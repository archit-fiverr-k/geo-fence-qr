import { useMemo, useState } from 'react';
import { Badge, Button, DateInput, EmptyState, SegmentedControl, SegmentedControlItem, Selector, Switch, Table, TableColumn, Text, TextInput } from '@astryxdesign/core';
import { downloadCsv, LoadError, Page, percentText, RowsSkeleton, shortDate, time12, useLoad, YEARS } from '../ui';

type Tally = { total: number; attended: number; percentage: number | null };
type StudentRow = Tally & { id: string; fullName: string; rollNumber: string; year: string; section: string | null };
type SubjectRow = Tally & { courseCode: string; courseName: string };
type GroupRow = Tally & { year: string; section: string | null; students: number };
type ClassRow = {
  id: string; classDate: string; startTime: string; courseCode: string; courseName: string; professorName: string; audience: string; present: number; eligible: number; locationChecked: boolean;
};
type Report = { students: StudentRow[]; subjects: SubjectRow[]; groups: GroupRow[]; classes: ClassRow[] };
type Course = { id: string; courseCode: string; courseName: string };

const SHOWN = 200;

export function Reports() {
  const courses = useLoad<{ courses: Course[] }>('/hod/courses');
  const [year, setYear] = useState<string | null>(null);
  const [section, setSection] = useState('');
  const [courseId, setCourseId] = useState<string | null>(null);
  const [from, setFrom] = useState<string | undefined>();
  const [to, setTo] = useState<string | undefined>();
  const [view, setView] = useState('students');
  const [limit, setLimit] = useState('75');
  const [onlyLow, setOnlyLow] = useState(false);

  const cleanSection = section.trim().toUpperCase();
  const params = new URLSearchParams();
  if (year) params.set('year', year);
  if (/^[A-Z0-9]{1,5}$/.test(cleanSection)) params.set('section', cleanSection);
  if (courseId) params.set('courseId', courseId);
  if (from) params.set('from', from);
  if (to) params.set('to', to);
  const { data, error, stale, reload } = useLoad<Report>(`/hod/report?${params}`);

  const threshold = Math.min(100, Math.max(0, Number(limit) || 0));
  const isLow = (t: Tally) => t.percentage !== null && t.percentage < threshold;
  const students = useMemo(() => {
    const list = data?.students ?? [];
    return onlyLow ? list.filter(isLow).sort((a, b) => a.percentage! - b.percentage!) : list;
  }, [data, onlyLow, threshold]);
  const lowCount = (data?.students ?? []).filter(isLow).length;

  const attendance: TableColumn<any>[] = [
    { key: 'attended', header: 'Attended', align: 'end', renderCell: (r) => <Text hasTabularNumbers>{`${r.attended} of ${r.total}`}</Text> },
    {
      key: 'percentage',
      header: 'Attendance',
      align: 'end',
      renderCell: (r) => (isLow(r) ? <Badge variant="error" label={`${r.percentage}% low`} /> : <Text hasTabularNumbers>{percentText(r.percentage)}</Text>),
    },
  ];

  const views: Record<string, { rows: any[]; id: any; columns: TableColumn<any>[]; csv: Array<Array<string | number | null>> }> = {
    students: {
      rows: students,
      id: 'id',
      columns: [
        { key: 'rollNumber', header: 'Roll number' },
        { key: 'fullName', header: 'Name' },
        { key: 'year', header: 'Class', renderCell: (r) => [r.year, r.section].filter(Boolean).join(', ') },
        ...attendance,
      ],
      csv: [
        ['Roll number', 'Name', 'Year', 'Section', 'Classes held', 'Attended', 'Attendance %'],
        ...students.map((r) => [r.rollNumber, r.fullName, r.year, r.section, r.total, r.attended, r.percentage]),
      ],
    },
    subjects: {
      rows: data?.subjects ?? [],
      id: 'courseCode',
      columns: [{ key: 'courseCode', header: 'Code' }, { key: 'courseName', header: 'Subject' }, attendance[1]],
      csv: [['Code', 'Subject', 'Attendance %'], ...(data?.subjects ?? []).map((r) => [r.courseCode, r.courseName, r.percentage])],
    },
    sections: {
      rows: data?.groups ?? [],
      id: (r: GroupRow) => `${r.year}${r.section}`,
      columns: [
        { key: 'year', header: 'Year' },
        { key: 'section', header: 'Section' },
        { key: 'students', header: 'Students', align: 'end' },
        attendance[1],
      ],
      csv: [['Year', 'Section', 'Students', 'Attendance %'], ...(data?.groups ?? []).map((r) => [r.year, r.section, r.students, r.percentage])],
    },
    classes: {
      rows: data?.classes ?? [],
      id: 'id',
      columns: [
        { key: 'classDate', header: 'Date', renderCell: (r) => <Text hasTabularNumbers>{`${shortDate(r.classDate)}, ${time12(r.startTime)}`}</Text> },
        {
          key: 'courseName',
          header: 'Class',
          renderCell: (r) => (
            <div className="tight">
              <Text weight="medium">{r.courseName}</Text>
              <Text type="supporting" color="secondary">{`${r.audience} · ${r.professorName}`}</Text>
            </div>
          ),
        },
        { key: 'present', header: 'Present', align: 'end', renderCell: (r) => <Text hasTabularNumbers>{`${r.present} of ${r.eligible}`}</Text> },
        { key: 'locationChecked', header: 'Location', renderCell: (r) => (r.locationChecked ? 'Checked' : <Badge variant="neutral" label="No location check" />) },
      ],
      csv: [
        ['Date', 'Start', 'Code', 'Subject', 'For', 'Professor', 'Present', 'Students', 'Location checked'],
        ...(data?.classes ?? []).map((r) => [r.classDate, r.startTime, r.courseCode, r.courseName, r.audience, r.professorName, r.present, r.eligible, r.locationChecked ? 'Yes' : 'No']),
      ],
    },
  };
  const v = views[view];

  return (
    <Page
      title="Reports"
      meta="Only classes where attendance has been closed are counted."
      actions={<Button label="Download CSV" variant="secondary" size="lg" isDisabled={!data || stale || v.rows.length === 0} onClick={() => downloadCsv(`attendance-${view}.csv`, v.csv)} />}>
      <div className="filters">
        <Selector label="Year" placeholder="All years" size="lg" options={YEARS} value={year} onChange={setYear} hasClear />
        <TextInput label="Section" placeholder="All sections" size="lg" value={section} onChange={setSection} hasClear />
        <Selector
          label="Subject"
          placeholder="All subjects"
          size="lg"
          hasClear
          options={(courses.data?.courses ?? []).map((c) => ({ value: c.id, label: `${c.courseCode} · ${c.courseName}` }))}
          value={courseId}
          onChange={setCourseId}
        />
        <DateInput label="From" placeholder="Any date" size="lg" hasClear value={from as any} onChange={setFrom} />
        <DateInput label="To" placeholder="Any date" size="lg" hasClear value={to as any} onChange={setTo} />
      </div>
      <div className="segments">
      <SegmentedControl label="Group by" value={view} onChange={setView} size="lg">
        <SegmentedControlItem value="students" label="Students" />
        <SegmentedControlItem value="subjects" label="Subjects" />
        <SegmentedControlItem value="sections" label="Sections" />
        <SegmentedControlItem value="classes" label="Classes" />
      </SegmentedControl>
      </div>
      {view === 'students' && (
        <div className="row" style={{ gap: 24, alignItems: 'end' }}>
          <TextInput label="Low attendance is below (%)" inputMode="numeric" size="lg" width={190} value={limit} onChange={(x) => setLimit(x.replace(/\D/g, '').slice(0, 3))} />
          <Switch label={`Show only low attendance (${lowCount})`} value={onlyLow} onChange={setOnlyLow} />
        </div>
      )}
      {error && <LoadError message={error} onRetry={reload} />}
      {!data && !error && <RowsSkeleton />}
      {data && (
        <div className="stack" aria-busy={stale}>
          <div className="box box-scroll">
            {v.rows.length === 0 ? (
              <div style={{ padding: 24 }}>
                <EmptyState title={onlyLow && view === 'students' ? 'No one is below the limit' : 'Nothing to show'} description="Try different filters." headingLevel={2} isCompact />
              </div>
            ) : (
              <Table data={v.rows.slice(0, SHOWN)} idKey={v.id} columns={v.columns} />
            )}
          </div>
          {v.rows.length > SHOWN && (
            <Text color="secondary">
              Showing the first {SHOWN} of {v.rows.length}. The CSV has all of them.
            </Text>
          )}
        </div>
      )}
    </Page>
  );
}
