import { useState } from 'react';
import { AlertDialog, Badge, Button, CheckboxInput, EmptyState, Switch, Table, Text, TextInput, useToast } from '@astryxdesign/core';
import { messageOf, post } from '../api';
import { FormDialog, LoadError, Page, PasswordDialog, RowsSkeleton, useLoad } from '../ui';

type Professor = { id: string; fullName: string; email: string; employeeId: string; isHod: boolean; active: boolean; courseIds: string[] };
type Course = { id: string; courseCode: string; courseName: string; year: string | null };

export function Professors() {
  const { data, error, reload } = useLoad<{ professors: Professor[] }>('/hod/professors');
  const courses = useLoad<{ courses: Course[] }>('/hod/courses');
  const toast = useToast();
  const [dialog, setDialog] = useState<{ kind: 'add' } | { kind: 'edit' | 'subjects' | 'reset'; p: Professor } | null>(null);
  const [busy, setBusy] = useState(false);
  const [secret, setSecret] = useState<{ name: string; signIn: string; password: string } | null>(null);
  const close = () => setDialog(null);
  const saved = (body: string) => {
    close();
    toast({ body });
    reload();
  };
  const codes = (p: Professor) => (courses.data?.courses ?? []).filter((c) => p.courseIds.includes(c.id)).map((c) => c.courseCode);

  const reset = async (p: Professor) => {
    setBusy(true);
    try {
      const r = await post<{ temporaryPassword: string }>(`/hod/professors/${p.id}/reset-password`);
      setSecret({ name: p.fullName, signIn: p.employeeId, password: r.temporaryPassword });
    } catch (err) {
      toast({ body: messageOf(err), type: 'error' });
    }
    setBusy(false);
    close();
  };

  return (
    <Page title="Professors" actions={<Button label="Add professor" variant="primary" size="lg" onClick={() => setDialog({ kind: 'add' })} />}>
      {error && <LoadError message={error} onRetry={reload} />}
      {!data && !error && <RowsSkeleton />}
      {data && (
        <div className="box box-scroll">
          {data.professors.length === 0 ? (
            <div style={{ padding: 24 }}>
              <EmptyState title="No professors yet" headingLevel={2} isCompact />
            </div>
          ) : (
            <Table<Professor>
              data={data.professors}
              idKey="id"
              columns={[
                {
                  key: 'fullName',
                  header: 'Professor',
                  renderCell: (p) => (
                    <div className="tight">
                      <span className="row">
                        <Text weight="medium">{p.fullName}</Text>
                        {p.isHod && <Badge variant="info" label="HOD" />}
                        {!p.active && <Badge variant="neutral" label="Turned off" />}
                      </span>
                      <Text type="supporting" color="secondary" wordBreak="break-word">
                        {p.employeeId} · {p.email}
                      </Text>
                    </div>
                  ),
                },
                { key: 'courseIds', header: 'Subjects', renderCell: (p) => codes(p).join(', ') || '–' },
                {
                  key: 'actions',
                  header: '',
                  align: 'end',
                  width: { type: 'pixel', value: 300 },
                  renderCell: (p) => (
                    <div className="row-end" style={{ flexWrap: 'nowrap' }}>
                      {!p.isHod && <Button label="Reset password" variant="ghost" aria-label={`Reset password for ${p.fullName}`} onClick={() => setDialog({ kind: 'reset', p })} />}
                      <Button label="Subjects" variant="secondary" aria-label={`Subjects for ${p.fullName}`} onClick={() => setDialog({ kind: 'subjects', p })} />
                      {!p.isHod && <Button label="Edit" variant="secondary" aria-label={`Edit ${p.fullName}`} onClick={() => setDialog({ kind: 'edit', p })} />}
                    </div>
                  ),
                },
              ]}
            />
          )}
        </div>
      )}
      {dialog?.kind === 'add' && (
        <AddProfessor
          onClose={close}
          onDone={(s) => {
            close();
            setSecret(s);
            reload();
          }}
        />
      )}
      {dialog?.kind === 'edit' && <EditProfessor p={dialog.p} onClose={close} onDone={() => saved('Professor saved')} />}
      {dialog?.kind === 'subjects' && <Subjects p={dialog.p} courses={courses.data?.courses ?? []} onClose={close} onDone={() => saved('Subjects saved')} />}
      {dialog?.kind === 'reset' && (
        <AlertDialog
          isOpen
          onOpenChange={(o) => !o && !busy && close()}
          title={`Reset ${dialog.p.fullName}'s password?`}
          description="Their current password stops working and they are signed out everywhere. You get a temporary password to pass on."
          actionLabel="Reset password"
          actionVariant="primary"
          isActionLoading={busy}
          onAction={() => reset(dialog.p)}
        />
      )}
      {secret && <PasswordDialog {...secret} onClose={() => setSecret(null)} />}
    </Page>
  );
}

function AddProfessor({ onClose, onDone }: { onClose: () => void; onDone: (s: { name: string; signIn: string; password: string }) => void }) {
  const [f, setF] = useState({ fullName: '', email: '', employeeId: '' });
  return (
    <FormDialog
      title="Add professor"
      subtitle="You get a temporary password to give them."
      submitLabel="Add professor"
      onClose={onClose}
      onSubmit={async () => {
        if (!f.fullName.trim() || !f.email.trim() || !f.employeeId.trim()) throw new Error('Fill in every field.');
        const r = await post<{ temporaryPassword: string }>('/hod/professors', f);
        onDone({ name: f.fullName.trim(), signIn: f.employeeId.trim().toUpperCase(), password: r.temporaryPassword });
      }}>
      <TextInput label="Full name" size="lg" value={f.fullName} onChange={(fullName) => setF({ ...f, fullName })} hasAutoFocus />
      <TextInput label="Email" type="email" size="lg" value={f.email} onChange={(email) => setF({ ...f, email })} />
      <TextInput label="Employee ID" size="lg" value={f.employeeId} onChange={(employeeId) => setF({ ...f, employeeId })} />
    </FormDialog>
  );
}

function EditProfessor({ p, onClose, onDone }: { p: Professor; onClose: () => void; onDone: () => void }) {
  const [f, setF] = useState({ fullName: p.fullName, employeeId: p.employeeId, active: p.active });
  return (
    <FormDialog
      title="Edit professor"
      subtitle={p.email}
      submitLabel="Save professor"
      onClose={onClose}
      onSubmit={async () => {
        if (!f.fullName.trim() || !f.employeeId.trim()) throw new Error('Fill in every field.');
        await post(`/hod/professors/${p.id}`, f);
        onDone();
      }}>
      <TextInput label="Full name" size="lg" value={f.fullName} onChange={(fullName) => setF({ ...f, fullName })} />
      <TextInput label="Employee ID" size="lg" value={f.employeeId} onChange={(employeeId) => setF({ ...f, employeeId })} />
      <Switch label="Can sign in" description="Turning this off signs them out everywhere. Their past classes are kept." value={f.active} onChange={(active) => setF({ ...f, active })} />
    </FormDialog>
  );
}

function Subjects({ p, courses, onClose, onDone }: { p: Professor; courses: Course[]; onClose: () => void; onDone: () => void }) {
  const [ids, setIds] = useState(() => new Set(p.courseIds));
  return (
    <FormDialog
      title={`Subjects for ${p.fullName}`}
      subtitle="These are listed first when they schedule a class."
      submitLabel="Save subjects"
      onClose={onClose}
      onSubmit={async () => {
        await post(`/hod/professors/${p.id}/subjects`, { courseIds: [...ids] });
        onDone();
      }}>
      <div className="checks">
        {courses.length === 0 && <Text color="secondary">Your department has no subjects yet.</Text>}
        {courses.map((c) => (
          <CheckboxInput
            key={c.id}
            label={`${c.courseCode} · ${c.courseName}`}
            description={c.year ?? undefined}
            value={ids.has(c.id)}
            onChange={(on) => {
              const next = new Set(ids);
              if (on) next.add(c.id);
              else next.delete(c.id);
              setIds(next);
            }}
          />
        ))}
      </div>
    </FormDialog>
  );
}
