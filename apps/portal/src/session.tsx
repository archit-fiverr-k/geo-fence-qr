import { createContext, ReactNode, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import { get, messageOf, post, setSignedOutHandler, User } from './api';

type Session = {
  user: User | null;
  loading: boolean;
  error: string | null;
  setUser: (u: User | null) => void;
  reload: () => Promise<void>;
  signOut: () => Promise<void>;
};

const Context = createContext<Session | null>(null);

export function useSession(): Session {
  const s = useContext(Context);
  if (!s) throw new Error('useSession outside SessionProvider');
  return s;
}

export function SessionProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const reload = useCallback(async () => {
    setError(null);
    try {
      setUser((await get<{ user: User }>('/auth/me')).user);
    } catch (err: any) {
      if (err.status === 401) setUser(null);
      else setError(messageOf(err));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    setSignedOutHandler(() => setUser(null));
    void reload();
  }, [reload]);

  const signOut = useCallback(async () => {
    await post('/auth/logout');
    setUser(null);
  }, []);

  const value = useMemo(() => ({ user, loading, error, setUser, reload, signOut }), [user, loading, error, reload, signOut]);
  return <Context.Provider value={value}>{children}</Context.Provider>;
}
