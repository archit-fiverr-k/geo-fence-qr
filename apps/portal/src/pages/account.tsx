import { FormEvent, ReactNode, useEffect, useState } from 'react';
import { useNavigate } from 'react-router';
import { Banner, Button, Heading, Link, Selector, Text, TextInput } from '@astryxdesign/core';
import { messageOf, post, User } from '../api';
import { useSession } from '../session';
import { LoadError, useLoad } from '../ui';

function AuthPage({ title, intro, isWide, children }: { title: string; intro?: ReactNode; isWide?: boolean; children: ReactNode }) {
  useEffect(() => {
    document.title = `${title} · Attendence`;
  }, [title]);
  return (
    <main className="auth">
      <Text weight="semibold">Attendence</Text>
      <div className={isWide ? 'auth-panel wide' : 'auth-panel'}>
        <div className="tight">
          <Heading level={1}>{title}</Heading>
          {intro && <Text color="secondary">{intro}</Text>}
        </div>
        {children}
      </div>
    </main>
  );
}

/** Runs a form's request, showing its error above the fields. */
function useSubmit(action: () => Promise<void>) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const onSubmit = async (e: FormEvent) => {
    e.preventDefault();
    if (busy) return;
    setBusy(true);
    setError(null);
    try {
      await action();
    } catch (err) {
      setError(messageOf(err));
    } finally {
      setBusy(false);
    }
  };
  return { busy, error, onSubmit };
}

const need = (ok: unknown, message: string) => {
  if (!ok) throw new Error(message);
};

export function SignIn() {
  const { setUser } = useSession();
  const [identifier, setIdentifier] = useState('');
  const [password, setPassword] = useState('');
  const { busy, error, onSubmit } = useSubmit(async () => {
    need(identifier.trim() && password, 'Enter your email or ID and your password.');
    setUser((await post<{ user: User }>('/auth/web/login', { identifier, password })).user);
  });
  return (
    <AuthPage title="Sign in">
      <form className="stack" onSubmit={onSubmit} noValidate>
        {error && <Banner status="error" title={error} />}
        <TextInput label="Email, employee ID or roll number" value={identifier} onChange={setIdentifier} autoComplete="username" size="lg" hasAutoFocus />
        <TextInput label="Password" type="password" value={password} onChange={setPassword} autoComplete="current-password" size="lg" />
        <Button label="Sign in" type="submit" variant="primary" size="lg" isLoading={busy} width="100%" />
      </form>
      <Text color="secondary">
        New student? <Link href="/register">Register here</Link>
      </Text>
      <Text type="supporting" color="secondary">
        Forgot your password? Ask your head of department to reset it.
      </Text>
    </AuthPage>
  );
}

type Options = { departments: Array<{ id: string; name: string }>; years: string[] };

export function Register() {
  const options = useLoad<Options>('/registrations/options');
  const navigate = useNavigate();
  const [f, setF] = useState({ fullName: '', rollNumber: '', email: '', departmentId: '', year: '', section: '', password: '', again: '' });
  const [sent, setSent] = useState(false);
  const set = (key: keyof typeof f) => (value: string) => setF((old) => ({ ...old, [key]: value }));
  const departments = options.data?.departments ?? [];
  const departmentId = f.departmentId || (departments.length === 1 ? departments[0].id : '');

  const { busy, error, onSubmit } = useSubmit(async () => {
    need(f.fullName.trim() && f.rollNumber.trim() && f.email.trim() && departmentId && f.year && f.section.trim(), 'Fill in every field.');
    need(f.password.length >= 8, 'Use at least 8 characters for your password.');
    need(f.password === f.again, "The two passwords don't match.");
    const { again: _again, ...body } = f;
    await post('/registrations', { ...body, departmentId });
    setSent(true);
  });

  if (sent) {
    return (
      <AuthPage title="Waiting for approval" intro="Your head of department will check your details.">
        <Text as="p">Once you're approved, sign in to the Attendence app with your roll number and the password you just chose.</Text>
        <Text as="p" color="secondary">
          To see where your request stands, try signing in here.
        </Text>
        <Button label="Go to sign in" variant="primary" size="lg" onClick={() => navigate('/')} />
      </AuthPage>
    );
  }
  if (options.data && departments.length === 0) {
    return (
      <AuthPage title="Registration isn't open yet" intro="No department is accepting registrations at the moment. Please check with your department office.">
        <Button label="Back to sign in" variant="secondary" size="lg" onClick={() => navigate('/')} />
      </AuthPage>
    );
  }
  return (
    <AuthPage title="Student registration" intro="Your head of department approves each registration before you can sign in." isWide>
      {options.error && <LoadError message={options.error} onRetry={options.reload} />}
      <form className="stack" onSubmit={onSubmit} noValidate>
        {error && <Banner status="error" title={error} />}
        <TextInput label="Full name" description="As it appears on your college ID" value={f.fullName} onChange={set('fullName')} autoComplete="name" size="lg" />
        <div className="two">
          <TextInput label="Roll number" value={f.rollNumber} onChange={set('rollNumber')} autoComplete="off" size="lg" />
          <TextInput label="Email" type="email" value={f.email} onChange={set('email')} autoComplete="email" size="lg" />
        </div>
        <Selector
          label="Department"
          options={departments.map((d) => ({ value: d.id, label: d.name }))}
          value={departmentId}
          onChange={set('departmentId')}
          placeholder="Choose your department"
          isLoading={!options.data && !options.error}
          size="lg"
        />
        <div className="two">
          <Selector label="Year" options={options.data?.years ?? []} value={f.year} onChange={set('year')} placeholder="Choose your year" size="lg" />
          <TextInput label="Section" placeholder="For example A" value={f.section} onChange={set('section')} autoComplete="off" size="lg" />
        </div>
        <div className="two">
          <TextInput label="Password" type="password" description="At least 8 characters" value={f.password} onChange={set('password')} autoComplete="new-password" size="lg" />
          <TextInput label="Password again" type="password" description="To catch typing mistakes" value={f.again} onChange={set('again')} autoComplete="new-password" size="lg" />
        </div>
        <Button label="Send registration" type="submit" variant="primary" size="lg" isLoading={busy} width="100%" />
      </form>
      <Text color="secondary">
        Already registered? <Link href="/">Sign in</Link>
      </Text>
    </AuthPage>
  );
}

export function ChangePassword({ isForced }: { isForced?: boolean }) {
  const { reload, signOut } = useSession();
  const navigate = useNavigate();
  const [current, setCurrent] = useState('');
  const [next, setNext] = useState('');
  const [again, setAgain] = useState('');
  const [done, setDone] = useState(false);
  const { busy, error, onSubmit } = useSubmit(async () => {
    need(current, isForced ? 'Enter the temporary password.' : 'Enter your current password.');
    need(next.length >= 8, 'Use at least 8 characters for the new password.');
    need(next === again, "The two new passwords don't match.");
    await post('/auth/change-password', { currentPassword: current, newPassword: next });
    if (isForced) {
      navigate('/');
      await reload();
    } else setDone(true);
  });
  if (done) {
    return (
      <AuthPage title="Password changed" intro="Your phone has been signed out. Sign in there with the new password.">
        <Button label="Done" variant="primary" size="lg" onClick={() => navigate('/')} />
      </AuthPage>
    );
  }
  return (
    <AuthPage title={isForced ? 'Choose your password' : 'Change password'} intro={isForced ? 'You signed in with a temporary password.' : undefined}>
      <form className="stack" onSubmit={onSubmit} noValidate>
        {error && <Banner status="error" title={error} />}
        <TextInput label={isForced ? 'Temporary password' : 'Current password'} type="password" value={current} onChange={setCurrent} autoComplete="current-password" size="lg" />
        <TextInput label="New password" type="password" description="At least 8 characters" value={next} onChange={setNext} autoComplete="new-password" size="lg" />
        <TextInput label="New password again" type="password" value={again} onChange={setAgain} autoComplete="new-password" size="lg" />
        <Button label="Save new password" type="submit" variant="primary" size="lg" isLoading={busy} width="100%" />
      </form>
      {isForced ? (
        <Button label="Sign out" variant="ghost" size="lg" clickAction={signOut} />
      ) : (
        <Button label="Cancel" variant="ghost" size="lg" onClick={() => navigate('/')} />
      )}
    </AuthPage>
  );
}

export function StudentHome() {
  const { user, signOut } = useSession();
  const navigate = useNavigate();
  return (
    <AuthPage title="You're approved" intro={`Signed in as ${user!.fullName}`}>
      <Text as="p">Marking and viewing attendance happens in the Attendence app on your phone. Sign in there with the same details.</Text>
      <div className="row">
        <Button label="Change password" variant="secondary" size="lg" onClick={() => navigate('/password')} />
        <Button label="Sign out" variant="ghost" size="lg" clickAction={signOut} />
      </div>
    </AuthPage>
  );
}
