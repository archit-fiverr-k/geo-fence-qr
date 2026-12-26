import { useMemo, useState } from 'react';
import { AlertDialog, Badge, Button, EmptyState, Selector, Switch, Table, Text, TextInput, useToast } from '@astryxdesign/core';
import { messageOf, post } from '../api';
import { FormDialog, LoadError, Page, PasswordDialog, RowsSkeleton, useLoad, YEARS } from '../ui';

type Student = { id: string; fullName: string; email: string; rollNumber: string; year: string | null; section: string | null; active: boolean };
const SHOWN = 200;

export function Students() {
  const { data, error, reload } = useLoad<{ students: Student[] }>('/hod/students');
  const toast = useToast();
  const [search, setSearch] = useState('');
  const [year, setYear] = useState<string | null>(null);
  const [section, setSection] = useState<string | null>(null);
  const [editing, setEditing] = useState<Student | null>(null);
  const [resetting, setResetting] = useState<Student | null>(null);
  const [busy, setBusy] = useState(false);
  const [secret, setSecret] = useState<{ student: Student; password: string } | null>(null);

  const all = data?.students ?? [];
  const sections = useMemo(() => [...new Set(all.map((s) => s.section).filter((s): s is string => !!s))].sort(), [data]);
  const rows = useMemo(() => {
    const q = search.trim().toLowerCase();
    return all.filter(
      (s) =>
        (!year || s.year === year) &&
        (!section || s.section === section) &&
        (!q || [s.fullName, s.rollNumber, s.email].some((v) => v?.toLowerCase().includes(q))),
    );
  }, [data, search, year, section]);

  const reset = async () => {
    setBusy(true);
    try {
      const r = await post<{ temporaryPassword: string }>(`/hod/students/${resetting!.id}/reset-password`);
      setSecret({ student: resetting!, password: r.temporaryPassword });
    } catch (err) {
      toast({ body: messageOf(err), type: 'error' });
    }
    setBusy(false);
    setResetting(null);
  };

  return (
    <Page title="Students" meta={data ? `${all.length} in your department` : undefined}>
      <div className="filters">
        <TextInput label="Search" placeholder="Name, roll number or email" type="search" size="lg" value={search} onChange={setSearch} hasClear />
        <Selector label="Year" placeholder="All years" size="lg" options={YEARS} value={year} onChange={setYear} hasClear />
        <Selector label="Section" placeholder="All sections" size="lg" options={sections} value={section} onChange={setSection} hasClear />
      </div>
      {error && <LoadError message={error} onRetry={reload} />}
      {!data && !error && <RowsSkeleton />}
      {data && (
        <>
          <div className="box box-scroll">
            {rows.length === 0 ? (
              <div style={{ padding: 24 }}>
                <EmptyState
                  title={all.length ? 'No students match' : 'No students yet'}
                  description={all.length ? undefined : 'Students appear here once you approve their registration.'}
                  headingLevel={2}
                  isCompact
                />
              </div>
            ) : (
              <Table<Student>
                data={rows.slice(0, SHOWN)}
                idKey="id"
                columns={[
                  {
                    key: 'fullName',
                    header: 'Student',
                    renderCell: (s) => (
                      <div className="tight">
                        <span className="row">
                          <Text weight="medium">{s.fullName}</Text>
                          {!s.active && <Badge variant="neutral" label="Turned off" />}
                        </span>
                        <Text type="supporting" color="secondary" wordBreak="break-word">
                          {s.email}
                        </Text>
                      </div>
                    ),
                  },
                  { key: 'rollNumber', header: 'Roll number' },
                  { key: 'year', header: 'Class', renderCell: (s) => [s.year, s.section].filter(Boolean).join(', ') || '–' },
                  {
                    key: 'actions',
                    header: '',
                    align: 'end',
                    width: { type: 'pixel', value: 220 },
                    renderCell: (s) => (
                      <div className="row-end" style={{ flexWrap: 'nowrap' }}>
                        <Button label="Reset password" variant="ghost" aria-label={`Reset password for ${s.fullName}`} onClick={() => setResetting(s)} />
                        <Button label="Edit" variant="secondary" aria-label={`Edit ${s.fullName}`} onClick={() => setEditing(s)} />
                      </div>
                    ),
                  },
                ]}
              />
            )}
          </div>
          {rows.length > SHOWN && (
            <Text color="secondary">
              Showing the first {SHOWN} of {rows.length}. Search or filter to find someone.
            </Text>
          )}
        </>
      )}
      {editing && (
        <EditStudent
          student={editing}
          onClose={() => setEditing(null)}
          onDone={() => {
            setEditing(null);
            toast({ body: 'Student saved' });
            reload();
          }}
        />
      )}
      {resetting && (
        <AlertDialog
          isOpen
          onOpenChange={(o) => !o && !busy && setResetting(null)}
          title={`Reset ${resetting.fullName}'s password?`}
          description="Their current password stops working and their phone is signed out. You get a temporary password to pass on."
          actionLabel="Reset password"
          actionVariant="primary"
          isActionLoading={busy}
          onAction={reset}
        />
      )}
      {secret && <PasswordDialog name={secret.student.fullName} signIn={secret.student.rollNumber} password={secret.password} onClose={() => setSecret(null)} />}
    </Page>
  );
}

function EditStudent({ student, onClose, onDone }: { student: Student; onClose: () => void; onDone: () => void }) {
  const [f, setF] = useState({ fullName: student.fullName, rollNumber: student.rollNumber, year: student.year ?? '', section: student.section ?? '', active: student.active });
  return (
    <FormDialog
      title="Edit student"
      subtitle={student.email}
      submitLabel="Save student"
      onClose={onClose}
      onSubmit={async () => {
        if (!f.fullName.trim() || !f.rollNumber.trim() || !f.year || !f.section.trim()) throw new Error('Fill in every field.');
        await post(`/hod/students/${student.id}`, f);
        onDone();
      }}>
      <TextInput label="Full name" size="lg" value={f.fullName} onChange={(fullName) => setF({ ...f, fullName })} />
      <TextInput label="Roll number" size="lg" value={f.rollNumber} onChange={(rollNumber) => setF({ ...f, rollNumber })} />
      <div className="two">
        <Selector label="Year" size="lg" options={YEARS} value={f.year} onChange={(year) => setF({ ...f, year })} placeholder="Choose a year" />
        <TextInput label="Section" size="lg" value={f.section} onChange={(section) => setF({ ...f, section })} />
      </div>
      <Text type="supporting" color="secondary">
        Moving a student to another year or section changes which past classes count toward their attendance.
      </Text>
      <Switch label="Can sign in" description="Turn off for students who have left." value={f.active} onChange={(active) => setF({ ...f, active })} />
    </FormDialog>
  );
}
