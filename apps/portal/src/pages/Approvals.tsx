import { useState } from 'react';
import { useOutletContext } from 'react-router';
import { Banner, Button, CheckboxInput, EmptyState, SegmentedControl, SegmentedControlItem, Table, Text, TextInput, useToast } from '@astryxdesign/core';
import { messageOf, post } from '../api';
import { FormDialog, LoadError, Page, RowsSkeleton, shortDate, useLoad } from '../ui';

type Registration = {
  id: string; fullName: string; email: string; rollNumber: string; year: string; section: string; rejectReason: string | null; createdAt: string;
};
const plural = (n: number, one: string) => (n === 1 ? `1 ${one}` : `${n} ${one}s`);

export function Approvals() {
  const refreshBadge = useOutletContext<() => void>();
  const toast = useToast();
  const [status, setStatus] = useState('PENDING');
  const { data, error, stale, reload } = useLoad<{ registrations: Registration[] }>(`/hod/registrations?status=${status}`);
  const [picked, setPicked] = useState<Set<string>>(new Set());
  const [rejecting, setRejecting] = useState<string[] | null>(null);
  const [reason, setReason] = useState('');
  const [problems, setProblems] = useState<string[]>([]);

  const rows = stale ? null : (data?.registrations ?? null);
  const pending = status === 'PENDING';
  const chosen = (rows ?? []).filter((r) => picked.has(r.id)).map((r) => r.id);
  const refresh = () => {
    setPicked(new Set());
    reload();
    refreshBadge();
  };
  const approve = async (ids: string[]) => {
    try {
      const r = await post<{ approved: number; failed: Array<{ id: string; message: string }> }>('/hod/registrations/approve', { ids });
      setProblems(r.failed.map((f) => `${rows?.find((x) => x.id === f.id)?.fullName ?? 'A student'}: ${f.message}`));
      if (r.approved) toast({ body: `${plural(r.approved, 'student')} approved` });
      refresh();
    } catch (err) {
      toast({ body: messageOf(err), type: 'error' });
    }
  };

  return (
    <Page title="Approvals" meta="Check each student against your class list before approving.">
      <div className="page-head">
        <SegmentedControl label="Show" value={status} onChange={(s) => { setStatus(s); setPicked(new Set()); setProblems([]); }} size="lg">
          <SegmentedControlItem value="PENDING" label="Waiting" />
          <SegmentedControlItem value="REJECTED" label="Rejected" />
        </SegmentedControl>
        {pending && chosen.length > 0 && (
          <div className="row">
            <Button label={`Reject ${chosen.length}`} variant="secondary" size="lg" onClick={() => setRejecting(chosen)} />
            <Button label={`Approve ${plural(chosen.length, 'student')}`} variant="primary" size="lg" clickAction={() => approve(chosen)} />
          </div>
        )}
      </div>
      {problems.length > 0 && (
        <Banner status="warning" title="Some students could not be approved" description={problems.join(' ')} isDismissable onDismiss={() => setProblems([])} />
      )}
      {error && <LoadError message={error} onRetry={reload} />}
      {!rows && !error && <RowsSkeleton />}
      {rows && (
        <div className="box box-scroll">
          {rows.length === 0 ? (
            <div style={{ padding: 24 }}>
              <EmptyState
                title={pending ? 'No one is waiting' : 'No rejected registrations'}
                description={pending ? 'New student registrations appear here.' : undefined}
                headingLevel={2}
                isCompact
              />
            </div>
          ) : (
            <Table<Registration>
              data={rows}
              idKey="id"
              columns={[
                ...(pending
                  ? [
                      {
                        key: 'pick',
                        width: { type: 'pixel' as const, value: 48 },
                        header: (
                          <CheckboxInput
                            label="Select all"
                            isLabelHidden
                            value={chosen.length === rows.length ? true : chosen.length > 0 ? 'indeterminate' : false}
                            onChange={(on) => setPicked(new Set(on ? rows.map((r) => r.id) : []))}
                          />
                        ),
                        renderCell: (r: Registration) => (
                          <CheckboxInput
                            label={`Select ${r.fullName}`}
                            isLabelHidden
                            value={picked.has(r.id)}
                            onChange={(on) =>
                              setPicked((old) => {
                                const next = new Set(old);
                                if (on) next.add(r.id);
                                else next.delete(r.id);
                                return next;
                              })
                            }
                          />
                        ),
                      },
                    ]
                  : []),
                {
                  key: 'fullName',
                  header: 'Student',
                  renderCell: (r) => (
                    <div className="tight">
                      <Text weight="medium">{r.fullName}</Text>
                      <Text type="supporting" color="secondary" wordBreak="break-word">
                        {r.email}
                      </Text>
                    </div>
                  ),
                },
                { key: 'rollNumber', header: 'Roll number' },
                { key: 'year', header: 'Class', renderCell: (r) => `${r.year}, ${r.section}` },
                pending
                  ? { key: 'createdAt', header: 'Sent', renderCell: (r) => shortDate(r.createdAt.slice(0, 10)) }
                  : { key: 'rejectReason', header: 'Reason' },
                ...(pending
                  ? [
                      {
                        key: 'actions',
                        header: '',
                        align: 'end' as const,
                        width: { type: 'pixel' as const, value: 190 },
                        renderCell: (r: Registration) => (
                          <div className="row-end" style={{ flexWrap: 'nowrap' }}>
                            <Button label="Reject" variant="ghost" aria-label={`Reject ${r.fullName}`} onClick={() => setRejecting([r.id])} />
                            <Button label="Approve" variant="secondary" aria-label={`Approve ${r.fullName}`} clickAction={() => approve([r.id])} />
                          </div>
                        ),
                      },
                    ]
                  : []),
              ]}
            />
          )}
        </div>
      )}
      {rejecting && (
        <FormDialog
          title={rejecting.length === 1 ? 'Reject this registration?' : `Reject ${rejecting.length} registrations?`}
          subtitle="The student sees your reason and can register again."
          submitLabel="Reject"
          isDestructive
          onClose={() => setRejecting(null)}
          onSubmit={async () => {
            if (reason.trim().length < 3) throw new Error('Give a short reason so the student knows what to fix.');
            const r = await post<{ rejected: number }>('/hod/registrations/reject', { ids: rejecting, reason });
            toast({ body: `${plural(r.rejected, 'registration')} rejected` });
            setRejecting(null);
            setReason('');
            refresh();
          }}>
          <TextInput label="Reason" placeholder="For example: wrong section" size="lg" value={reason} onChange={setReason} hasAutoFocus />
        </FormDialog>
      )}
    </Page>
  );
}
