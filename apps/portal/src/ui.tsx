import { FormEvent, ReactNode, useCallback, useEffect, useState } from 'react';
import { Banner, Button, Dialog, DialogHeader, Heading, Skeleton, Text } from '@astryxdesign/core';
import { get, messageOf } from './api';

/** Loads `path` and reloads on demand. Keeps showing the old data while refreshing. */
export function useLoad<T>(path: string | null) {
  const [state, setState] = useState<{ path: string | null; data: T | null; error: string | null }>({ path: null, data: null, error: null });
  const [tick, setTick] = useState(0);
  useEffect(() => {
    if (!path) return;
    const abort = new AbortController();
    get<T>(path, abort.signal).then(
      (data) => setState({ path, data, error: null }),
      (err) => {
        if (!abort.signal.aborted) setState((s) => ({ path, data: s.path === path ? s.data : null, error: messageOf(err) }));
      },
    );
    return () => abort.abort();
  }, [path, tick]);
  const reload = useCallback(() => setTick((n) => n + 1), []);
  return { data: state.data, error: state.error, stale: state.path !== path, reload };
}

export function Page({ title, meta, actions, children }: { title: string; meta?: ReactNode; actions?: ReactNode; children: ReactNode }) {
  useEffect(() => {
    document.title = `${title} · Attendence`;
  }, [title]);
  return (
    <div className="page">
      <div className="page-head">
        <div className="tight">
          <Heading level={1}>{title}</Heading>
          {meta && <Text color="secondary">{meta}</Text>}
        </div>
        {actions && <div className="row">{actions}</div>}
      </div>
      {children}
    </div>
  );
}

export function LoadError({ message, onRetry }: { message: string; onRetry: () => void }) {
  return <Banner status="error" title={message} endContent={<Button label="Try again" variant="secondary" size="sm" onClick={onRetry} />} />;
}

export function RowsSkeleton({ rows = 5 }: { rows?: number }) {
  return (
    <div className="stack" aria-busy="true" aria-label="Loading">
      {Array.from({ length: rows }, (_, i) => (
        <Skeleton key={i} index={i} height={56} />
      ))}
    </div>
  );
}

/** A dialog holding one form. `onSubmit` throws to show an error and stay open. */
export function FormDialog(props: {
  title: string;
  subtitle?: string;
  submitLabel: string;
  isDestructive?: boolean;
  onClose: () => void;
  onSubmit: () => Promise<void>;
  children: ReactNode;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (busy) return;
    setBusy(true);
    setError(null);
    try {
      await props.onSubmit();
    } catch (err) {
      setError(messageOf(err));
      setBusy(false);
    }
  };
  return (
    <Dialog isOpen purpose="form" width={520} onOpenChange={(open) => !open && !busy && props.onClose()} aria-label={props.title}>
      <form onSubmit={submit} className="stack" noValidate>
        <DialogHeader title={props.title} subtitle={props.subtitle} onOpenChange={(open) => !open && !busy && props.onClose()} />
        {error && <Banner status="error" title={error} />}
        {props.children}
        <div className="row-end">
          <Button label="Cancel" variant="secondary" size="lg" onClick={props.onClose} isDisabled={busy} />
          <Button label={props.submitLabel} type="submit" size="lg" variant={props.isDestructive ? 'destructive' : 'primary'} isLoading={busy} />
        </div>
      </form>
    </Dialog>
  );
}

/** Shows a temporary password once; it cannot be looked up again. */
export function PasswordDialog({ name, signIn, password, onClose }: { name: string; signIn: string; password: string; onClose: () => void }) {
  const [copied, setCopied] = useState(false);
  return (
    <Dialog isOpen purpose="required" width={460} onOpenChange={() => {}} aria-label="Temporary password">
      <div className="stack">
        <DialogHeader title={`Temporary password for ${name}`} />
        <Text as="p">Give this to them now. It won't be shown again. They sign in on this website with {signIn} and choose their own password.</Text>
        <div className="secret">{password}</div>
        <div className="row-end">
          <Button
            label={copied ? 'Copied' : 'Copy password'}
            variant="secondary"
            size="lg"
            onClick={() => navigator.clipboard.writeText(password).then(() => setCopied(true), () => {})}
          />
          <Button label="I've saved it" variant="primary" size="lg" onClick={onClose} />
        </div>
      </div>
    </Dialog>
  );
}

export const time12 = (t: string) => {
  const [h, m] = t.split(':').map(Number);
  return `${h % 12 || 12}:${String(m).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`;
};
// Dates arrive as plain YYYY-MM-DD, so they are read as UTC to stop them shifting by a day.
export const longDate = (d: string) =>
  new Date(`${d}T00:00:00Z`).toLocaleDateString('en-IN', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'UTC' });
export const shortDate = (d: string) =>
  new Date(`${d}T00:00:00Z`).toLocaleDateString('en-IN', { day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' });
export const clock = (iso: string) => new Date(iso).toLocaleTimeString('en-IN', { hour: 'numeric', minute: '2-digit' });
export const percentText = (p: number | null) => (p === null ? '–' : `${p}%`);

export const YEARS = ['1st Year', '2nd Year', '3rd Year', '4th Year'];

export function downloadCsv(name: string, rows: Array<Array<string | number | null>>) {
  const cell = (v: string | number | null) => {
    let s = v === null ? '' : String(v);
    // Names come from students: stop Excel from running one that starts like a formula.
    if (typeof v === 'string' && /^[=+\-@\t\r]/.test(s)) s = `'${s}`;
    return /[",\r\n]/.test(s) ? `"${s.replaceAll('"', '""')}"` : s;
  };
  // The leading mark makes Excel read names in other scripts correctly.
  const blob = new Blob(['\ufeff' + rows.map((r) => r.map(cell).join(',')).join('\r\n')], { type: 'text/csv;charset=utf-8' });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}
