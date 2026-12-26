import { useMemo, useState } from 'react';
import { useNavigate } from 'react-router';
import { AlertDialog, Badge, Button, DateInput, EmptyState, Heading, Selector, Text, TextInput, TimeInput, useToast } from '@astryxdesign/core';
import { Lecture, messageOf, post } from '../api';
import { FormDialog, LoadError, longDate, Page, RowsSkeleton, time12, useLoad, YEARS } from '../ui';

const STATUS = {
  SCHEDULED: { label: 'Scheduled', variant: 'neutral' },
  ATTENDANCE_OPEN: { label: 'Attendance open', variant: 'warning' },
  COMPLETED: { label: 'Completed', variant: 'success' },
  CANCELLED: { label: 'Cancelled', variant: 'error' },
} as const;

export function Classes() {
  const { data, error, reload } = useLoad<{ classes: Lecture[] }>('/professor/dashboard');
  const navigate = useNavigate();
  const toast = useToast();
  const [scheduling, setScheduling] = useState(false);
  const [confirm, setConfirm] = useState<{ kind: 'start' | 'cancel'; lecture: Lecture } | null>(null);
  const [busy, setBusy] = useState(false);

  const groups = useMemo(() => {
    const all = data?.classes ?? [];
    const today = all.filter((c) => c.isToday || c.status === 'ATTENDANCE_OPEN');
    const rest = all.filter((c) => !today.includes(c));
    const todayDate = today.find((c) => c.isToday)?.classDate ?? new Date().toLocaleDateString('en-CA');
    return {
      today,
      upcoming: rest.filter((c) => c.classDate > todayDate),
      past: rest.filter((c) => c.classDate < todayDate).reverse(),
    };
  }, [data]);

  const open = async (lecture: Lecture) => {
    setBusy(true);
    try {
      const r = await post<{ session_id: string }>('/attendance/session/start', { lectureId: lecture.lectureId });
      navigate(`/live/${r.session_id}`);
    } catch (err) {
      toast({ body: messageOf(err), type: 'error' });
      reload();
      setConfirm(null);
      setBusy(false);
    }
  };
  const cancel = async (lecture: Lecture) => {
    setBusy(true);
    try {
      await post(`/professor/classes/${lecture.lectureId}/cancel`);
      toast({ body: 'Class cancelled' });
    } catch (err) {
      toast({ body: messageOf(err), type: 'error' });
    }
    setBusy(false);
    setConfirm(null);
    reload();
  };

  // Only the next class to teach gets the strong button.
  const nextId = groups.today.find((c) => c.status === 'SCHEDULED')?.lectureId;

  const row = (c: Lecture, showDate: boolean) => (
    <div className="class-row" key={c.lectureId}>
      <div className="tight">
        <Text weight="semibold" hasTabularNumbers>
          {time12(c.startTime)}
        </Text>
        <Text type="supporting" color="secondary" hasTabularNumbers>
          to {time12(c.endTime)}
        </Text>
      </div>
      <div className="tight">
        <Text weight="semibold">{c.courseName}</Text>
        <Text color="secondary">
          {[showDate && longDate(c.classDate), c.courseCode, c.audience, c.classroom].filter(Boolean).join(' · ')}
        </Text>
        <div className="row">
          <Badge {...STATUS[c.status]} />
          {(c.status === 'COMPLETED' || c.status === 'ATTENDANCE_OPEN') && (
            <Text type="supporting" color="secondary">
              {c.presentCount} of {c.eligibleCount} present
            </Text>
          )}
        </div>
      </div>
      <div className="row-end">
        {c.status === 'SCHEDULED' && (
          <Button label="Cancel class" variant="ghost" size="lg" onClick={() => setConfirm({ kind: 'cancel', lecture: c })} />
        )}
        {c.status === 'SCHEDULED' && c.isToday && (
          <Button
            label="Start attendance"
            variant={c.lectureId === nextId ? 'primary' : 'secondary'}
            size="lg"
            onClick={() => setConfirm({ kind: 'start', lecture: c })}
          />
        )}
        {c.status === 'ATTENDANCE_OPEN' && <Button label="Show QR code" variant="primary" size="lg" isDisabled={busy} onClick={() => open(c)} />}
        {c.status === 'COMPLETED' && (
          <Button label="View attendance" variant="secondary" size="lg" onClick={() => navigate(`/classes/${c.lectureId}`)} />
        )}
      </div>
    </div>
  );

  const section = (title: string, list: Lecture[], showDate = true) =>
    list.length > 0 && (
      <section className="stack">
        <Heading level={2}>{title}</Heading>
        <div className="box">{list.map((c) => row(c, showDate))}</div>
      </section>
    );

  return (
    <Page
      title="Classes"
      actions={<Button label="Schedule class" variant={nextId ? 'secondary' : 'primary'} size="lg" onClick={() => setScheduling(true)} />}>
      {error && <LoadError message={error} onRetry={reload} />}
      {!data && !error && <RowsSkeleton />}
      {data && (
        <>
          {groups.today.length > 0 ? (
            section('Today', groups.today, false)
          ) : (
            <div className="box" style={{ padding: 24 }}>
              <EmptyState title="No classes today" description="Schedule one to take attendance." headingLevel={2} isCompact />
            </div>
          )}
          {section('Upcoming', groups.upcoming)}
          {section('Last 7 days', groups.past)}
        </>
      )}
      {scheduling && (
        <ScheduleDialog
          onClose={() => setScheduling(false)}
          onDone={() => {
            setScheduling(false);
            toast({ body: 'Class scheduled' });
            reload();
          }}
        />
      )}
      {confirm && (
        <AlertDialog
          isOpen
          onOpenChange={(o) => !o && !busy && setConfirm(null)}
          title={confirm.kind === 'start' ? 'Start attendance?' : 'Cancel this class?'}
          description={
            confirm.kind === 'start'
              ? `${confirm.lecture.courseName}, ${confirm.lecture.audience}. Classes started on a laptop don't check that students are in the room. To check their location, start from the phone app instead.`
              : `${confirm.lecture.courseName}, ${longDate(confirm.lecture.classDate)} at ${time12(confirm.lecture.startTime)}. Students will see it as cancelled. This can't be undone.`
          }
          cancelLabel={confirm.kind === 'start' ? 'Not now' : 'Keep class'}
          actionLabel={confirm.kind === 'start' ? 'Start attendance' : 'Cancel class'}
          actionVariant={confirm.kind === 'start' ? 'primary' : 'destructive'}
          isActionLoading={busy}
          onAction={() => (confirm.kind === 'start' ? open(confirm.lecture) : cancel(confirm.lecture))}
        />
      )}
    </Page>
  );
}

type Course = { id: string; courseCode: string; courseName: string; year: string | null; assigned: boolean };
type YearGroup = { year: string; studentCount: number; sections: Array<{ section: string | null; studentCount: number }> };
const WHOLE = 'whole';

function ScheduleDialog({ onClose, onDone }: { onClose: () => void; onDone: () => void }) {
  const courses = useLoad<{ courses: Course[] }>('/professor/courses');
  const [courseId, setCourseId] = useState('');
  const groups = useLoad<{ years: YearGroup[] }>(`/professor/years${courseId ? `?courseId=${encodeURIComponent(courseId)}` : ''}`);
  const [year, setYear] = useState('');
  const [section, setSection] = useState(WHOLE);
  const [date, setDate] = useState<string | undefined>(() => new Date().toLocaleDateString('en-CA'));
  const [start, setStart] = useState<string | undefined>();
  const [end, setEnd] = useState<string | undefined>();
  const [room, setRoom] = useState('');

  const group = groups.data?.years.find((y) => y.year === year);
  const students = (n: number) => (n === 1 ? '1 student' : `${n} students`);

  const submit = async () => {
    if (!courseId || !year || !date || !start || !end || !room.trim()) throw new Error('Fill in every field.');
    if (end <= start) throw new Error('The end time must be after the start time.');
    await post('/professor/classes', {
      courseId,
      targetYear: year,
      targetSection: section === WHOLE ? null : section,
      classDate: date,
      startTime: start,
      endTime: end,
      classroom: room,
    });
    onDone();
  };

  return (
    <FormDialog title="Schedule class" submitLabel="Schedule class" onClose={onClose} onSubmit={submit}>
      {courses.error && <LoadError message={courses.error} onRetry={courses.reload} />}
      <Selector
        label="Subject"
        placeholder="Choose a subject"
        size="lg"
        hasSearch
        isLoading={!courses.data && !courses.error}
        options={(courses.data?.courses ?? []).map((c) => ({ value: c.id, label: `${c.courseCode} · ${c.courseName}` }))}
        value={courseId}
        onChange={(id) => {
          setCourseId(id);
          const y = courses.data?.courses.find((c) => c.id === id)?.year;
          if (y && YEARS.includes(y)) {
            setYear(y);
            setSection(WHOLE);
          }
        }}
      />
      <div className="two">
        <Selector
          label="Year"
          placeholder="Choose a year"
          size="lg"
          options={YEARS}
          value={year}
          onChange={(y) => {
            setYear(y);
            setSection(WHOLE);
          }}
        />
        <Selector
          label="Section"
          size="lg"
          isDisabled={!year}
          options={[
            { value: WHOLE, label: group ? `Whole year (${students(group.studentCount)})` : 'Whole year' },
            ...(group?.sections ?? [])
              .filter((s) => s.section)
              .map((s) => ({ value: s.section!, label: `Section ${s.section} (${students(s.studentCount)})` })),
          ]}
          value={section}
          onChange={setSection}
        />
      </div>
      <DateInput label="Date" size="lg" value={date as any} onChange={(v) => setDate(v)} min={new Date().toLocaleDateString('en-CA') as any} />
      <div className="two">
        <TimeInput label="Starts" size="lg" hourFormat="12h" value={start as any} onChange={(v) => setStart(v?.slice(0, 5))} />
        <TimeInput label="Ends" size="lg" hourFormat="12h" value={end as any} onChange={(v) => setEnd(v?.slice(0, 5))} />
      </div>
      <TextInput label="Classroom" placeholder="For example Lab 2" size="lg" value={room} onChange={setRoom} />
    </FormDialog>
  );
}

