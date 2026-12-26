import { useEffect, useMemo, useRef, useState } from 'react';
import { useNavigate, useParams } from 'react-router';
import qrcode from 'qrcode-generator';
import { AlertDialog, Badge, Banner, Button, Heading, ProgressBar, Text, useToast } from '@astryxdesign/core';
import { ApiError, get, messageOf, post } from '../api';
import { clock, LoadError, RowsSkeleton } from '../ui';

type Token = { qr_data: string; sequence_number: number; expires_in_ms: number; ttl_seconds: number };
type LiveData = {
  session: { id: string; lectureId: string; status: string; courseName: string; courseCode: string; classroom: string | null; audience: string; geofenceRadiusM: number | null };
  currentToken: Token | null;
  presentStudents: Array<{ id: string; full_name: string; roll_number: string; marked_at: string }>;
  presentCount: number;
  eligibleCount: number;
};

function Qr({ value }: { value: string }) {
  const { path, size } = useMemo(() => {
    const qr = qrcode(0, 'M');
    qr.addData(value);
    qr.make();
    const n = qr.getModuleCount();
    let d = '';
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (qr.isDark(y, x)) d += `M${x} ${y}h1v1h-1z`;
    return { path: d, size: n };
  }, [value]);
  return (
    <div className="qr">
      <svg viewBox={`0 0 ${size} ${size}`} shapeRendering="crispEdges" role="img" aria-label="Attendance QR code">
        <path d={path} fill="#000" />
      </svg>
    </div>
  );
}

export function Live() {
  const { sessionId } = useParams();
  const navigate = useNavigate();
  const toast = useToast();
  const [data, setData] = useState<LiveData | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [fatal, setFatal] = useState(false);
  const [attempt, setAttempt] = useState(0);
  const [confirming, setConfirming] = useState(false);
  const [ending, setEnding] = useState(false);
  const expiresAt = useRef(0);
  const [now, setNow] = useState(() => performance.now());

  // Each request waits on the server until the code changes, so the screen follows every scan.
  useEffect(() => {
    const abort = new AbortController();
    (async () => {
      let since: number | null = null;
      let failures = 0;
      while (!abort.signal.aborted) {
        try {
          const query: string = since === null ? '' : `?since=${since}&wait=1`;
          const next = await get<LiveData>(`/attendance/session/${sessionId}/live${query}`, abort.signal);
          failures = 0;
          setError(null);
          setData(next);
          if (!next.currentToken) return;
          expiresAt.current = performance.now() + next.currentToken.expires_in_ms;
          since = next.currentToken.sequence_number;
        } catch (err) {
          if (abort.signal.aborted) return;
          setError(messageOf(err));
          if (err instanceof ApiError && [400, 401, 403, 404].includes(err.status)) {
            setFatal(true);
            return;
          }
          await new Promise((r) => setTimeout(r, Math.min(1000 * 2 ** failures++, 8000)));
        }
      }
    })();
    return () => abort.abort();
  }, [sessionId, attempt]);

  useEffect(() => {
    const t = setInterval(() => setNow(performance.now()), 500);
    return () => clearInterval(t);
  }, []);

  // Keep the projector awake while the code is showing.
  const isOpen = !!data?.currentToken;
  useEffect(() => {
    if (!isOpen) return;
    let lock: any;
    const acquire = () =>
      document.visibilityState === 'visible' &&
      (navigator as any).wakeLock?.request('screen').then((l: any) => (lock = l), () => {});
    acquire();
    document.addEventListener('visibilitychange', acquire);
    return () => {
      document.removeEventListener('visibilitychange', acquire);
      lock?.release?.();
    };
  }, [isOpen]);

  useEffect(() => {
    document.title = `${data?.session.courseName ?? 'Attendance'} · Attendence`;
  }, [data?.session.courseName]);

  const end = async () => {
    setEnding(true);
    try {
      await post('/attendance/session/end', { sessionId });
      if (document.fullscreenElement) await document.exitFullscreen();
      navigate(`/classes/${data!.session.lectureId}`, { replace: true });
    } catch (err) {
      toast({ body: messageOf(err), type: 'error' });
      setEnding(false);
      setConfirming(false);
    }
  };

  if (!data) {
    return (
      <div className="page">
        {error ? (
          <>
            <LoadError
              message={error}
              onRetry={() => {
                setError(null);
                setFatal(false);
                setAttempt((n) => n + 1);
              }}
            />
            {fatal && <Button label="Back to classes" variant="secondary" size="lg" onClick={() => navigate('/classes')} />}
          </>
        ) : (
          <RowsSkeleton />
        )}
      </div>
    );
  }

  const { session, currentToken: token, presentStudents, presentCount, eligibleCount } = data;
  const secondsLeft = Math.max(0, Math.ceil((expiresAt.current - now) / 1000));
  return (
    <div className="live">
      <header className="live-head">
        <div className="tight">
          <Heading level={1}>{session.courseName}</Heading>
          <Text color="secondary">{[session.courseCode, session.audience, session.classroom].filter(Boolean).join(' · ')}</Text>
        </div>
        <div className="row">
          <Button label="Back to classes" variant="ghost" size="lg" onClick={() => navigate('/classes')} />
          {token && (
            <>
              <Button
                label="Full screen"
                variant="secondary"
                size="lg"
                onClick={() => (document.fullscreenElement ? document.exitFullscreen() : document.documentElement.requestFullscreen()).catch(() => {})}
              />
              <Button label="End attendance" variant="destructive" size="lg" onClick={() => setConfirming(true)} />
            </>
          )}
        </div>
      </header>
      <main className="live-body">
        {token ? (
          <Qr value={token.qr_data} />
        ) : (
          <div className="stack">
            <Banner status="info" title="Attendance is closed" description={`${presentCount} of ${eligibleCount} students were marked present.`} />
            <div>
              <Button label="View attendance" variant="primary" size="lg" onClick={() => navigate(`/classes/${session.lectureId}`)} />
            </div>
          </div>
        )}
        <aside className="stack">
          {error && <Banner status="warning" title="Connection lost. Trying again…" description="The code on screen may be out of date." />}
          <div className="tight" aria-live="polite">
            <div className="live-count">{presentCount}</div>
            <Text color="secondary">of {eligibleCount} marked present</Text>
          </div>
          <ProgressBar label="Students marked present" isLabelHidden value={presentCount} max={Math.max(eligibleCount, 1)} />
          {token && (
            <Text as="p" color="secondary">
              Each code works for one student. New code in <Text hasTabularNumbers>{secondsLeft}</Text> s.
            </Text>
          )}
          {session.geofenceRadiusM === null && <Badge variant="neutral" label="No location check" />}
          <div className="box">
            {presentStudents.length === 0 ? (
              <div style={{ padding: 16 }}>
                <Text color="secondary">Names appear here as students scan.</Text>
              </div>
            ) : (
              <ul className="names">
                {presentStudents.map((s) => (
                  <li key={s.id}>
                    <span className="tight">
                      <Text weight="medium">{s.full_name}</Text>
                      <Text type="supporting" color="secondary">
                        {s.roll_number}
                      </Text>
                    </span>
                    <Text type="supporting" color="secondary" hasTabularNumbers>
                      {clock(s.marked_at)}
                    </Text>
                  </li>
                ))}
              </ul>
            )}
          </div>
        </aside>
      </main>
      {confirming && (
        <AlertDialog
          isOpen
          onOpenChange={(o) => !o && !ending && setConfirming(false)}
          title="End attendance?"
          description={`${presentCount} of ${eligibleCount} students are marked present. The other ${Math.max(eligibleCount - presentCount, 0)} will be recorded as absent. The QR code stops working immediately.`}
          cancelLabel="Keep open"
          actionLabel="End attendance"
          actionVariant="destructive"
          isActionLoading={ending}
          onAction={end}
        />
      )}
    </div>
  );
}
