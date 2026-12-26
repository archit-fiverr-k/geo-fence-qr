import { StrictMode, ReactNode } from 'react';
import { createRoot } from 'react-dom/client';
import { BrowserRouter, Link as RouterLink, Navigate, Outlet, Route, Routes, useLocation, useNavigate } from 'react-router';
import { AppShell, Badge, Button, SideNav, SideNavItem, SideNavSection, Text } from '@astryxdesign/core';
import { ToastViewport } from '@astryxdesign/core/Toast';
import { Theme } from '@astryxdesign/core/theme';
import { LinkProvider } from '@astryxdesign/core/Link';
import { neutralTheme } from '@astryxdesign/theme-neutral/built';
import './styles.css';
import { User } from './api';
import { SessionProvider, useSession } from './session';
import { LoadError, RowsSkeleton, useLoad } from './ui';
import { ChangePassword, Register, SignIn, StudentHome } from './pages/account';
import { Classes } from './pages/Classes';
import { AttendanceList } from './pages/AttendanceList';
import { Live } from './pages/Live';
import { Approvals } from './pages/Approvals';
import { Students } from './pages/Students';
import { Professors } from './pages/Professors';
import { Reports } from './pages/Reports';

/** Astryx links use `href`; the router's use `to`. */
const AppLink = ({ href, ...rest }: { href?: string; children?: ReactNode }) => <RouterLink {...rest} to={href ?? '#'} />;

function Shell({ user }: { user: User }) {
  const { pathname } = useLocation();
  const navigate = useNavigate();
  const { signOut } = useSession();
  const summary = useLoad<{ pendingRegistrations: number }>(user.isHod ? '/hod/summary' : null);
  const item = (href: string, label: string, end?: ReactNode) => (
    <SideNavItem as={AppLink} href={href} label={label} isSelected={pathname.startsWith(href)} endContent={end} size="lg" />
  );
  const pending = summary.data?.pendingRegistrations ?? 0;
  return (
    <AppShell
      height="auto"
      sideNav={
        <SideNav
          header={
            <div className="tight" style={{ padding: 8 }}>
              <Text weight="semibold">Attendence</Text>
              <Text type="supporting" color="secondary">
                {user.department_name ?? 'Professor'}
              </Text>
            </div>
          }
          footer={
            <div className="stack" style={{ padding: 8, gap: 8 }}>
              <Text type="supporting" color="secondary">
                {user.fullName}
              </Text>
              <Button label="Change password" variant="ghost" onClick={() => navigate('/password')} />
              <Button label="Sign out" variant="secondary" clickAction={signOut} />
            </div>
          }>
          <SideNavSection title="Teaching" isHeaderHidden={!user.isHod}>
            {item('/classes', 'Classes')}
          </SideNavSection>
          {user.isHod && (
            <SideNavSection title="Department">
              {item('/approvals', 'Approvals', pending > 0 ? <Badge variant="info" label={pending} /> : undefined)}
              {item('/students', 'Students')}
              {item('/professors', 'Professors')}
              {item('/reports', 'Reports')}
            </SideNavSection>
          )}
        </SideNav>
      }>
      <Outlet context={summary.reload} />
    </AppShell>
  );
}

function App() {
  const { user, loading, error, reload } = useSession();
  if (loading || error) {
    return <div className="page">{error ? <LoadError message={error} onRetry={reload} /> : <RowsSkeleton rows={3} />}</div>;
  }
  if (!user) {
    return (
      <Routes>
        <Route path="/register" element={<Register />} />
        <Route path="*" element={<SignIn />} />
      </Routes>
    );
  }
  if (user.mustChangePassword) return <ChangePassword isForced />;
  if (user.role === 'STUDENT') {
    return (
      <Routes>
        <Route path="/password" element={<ChangePassword />} />
        <Route path="*" element={<StudentHome />} />
      </Routes>
    );
  }
  return (
    <Routes>
      <Route path="/password" element={<ChangePassword />} />
      <Route path="/live/:sessionId" element={<Live />} />
      <Route element={<Shell user={user} />}>
        <Route path="/classes" element={<Classes />} />
        <Route path="/classes/:id" element={<AttendanceList />} />
        {user.isHod && (
          <>
            <Route path="/approvals" element={<Approvals />} />
            <Route path="/students" element={<Students />} />
            <Route path="/professors" element={<Professors />} />
            <Route path="/reports" element={<Reports />} />
          </>
        )}
        <Route path="*" element={<Navigate to="/classes" replace />} />
      </Route>
    </Routes>
  );
}

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <Theme theme={neutralTheme} mode="light">
      <LinkProvider component={AppLink}>
        <ToastViewport>
          <BrowserRouter>
            <SessionProvider>
              <App />
            </SessionProvider>
          </BrowserRouter>
        </ToastViewport>
      </LinkProvider>
    </Theme>
  </StrictMode>,
);
