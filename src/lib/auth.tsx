import type { Session } from '@supabase/supabase-js';
import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react';

import { queryClient } from '@/lib/query';
import { supabase } from '@/lib/supabase';

export type Profile = {
  id: string;
  real_name: string;
  nickname: string;
  name_display: 'nickname' | 'real';
  avatar_url: string | null;
};

type AuthState = {
  /** True until the stored session (and its profile) has been read. */
  loading: boolean;
  session: Session | null;
  profile: Profile | null;
  /** A profile is complete once the player has picked a nickname. */
  profileComplete: boolean;
  refreshProfile: () => Promise<void>;
  updateProfile: (changes: Partial<Omit<Profile, 'id'>>) => Promise<void>;
  signOut: () => Promise<void>;
};

const AuthContext = createContext<AuthState | null>(null);

async function fetchProfile(userId: string): Promise<Profile | null> {
  // Retry a few times: right after a token refresh a single fetch can fail, and a
  // returning player must never be sent back through setup because of a hiccup.
  for (let attempt = 0; attempt < 3; attempt++) {
    const { data, error } = await supabase
      .from('profiles')
      .select('id, real_name, nickname, name_display, avatar_url')
      .eq('id', userId)
      .maybeSingle();
    if (!error) return data as Profile | null;
    await new Promise((resolve) => setTimeout(resolve, 400 * (attempt + 1)));
  }
  throw new Error('Could not load your profile.');
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [loading, setLoading] = useState(true);
  const [session, setSession] = useState<Session | null>(null);
  const [profile, setProfile] = useState<Profile | null>(null);

  const loadProfile = useCallback(async (next: Session | null) => {
    if (!next) {
      setProfile(null);
      return;
    }
    try {
      setProfile(await fetchProfile(next.user.id));
    } catch {
      // Keep whatever we had rather than treating the player as brand new.
    }
  }, []);

  useEffect(() => {
    let active = true;
    supabase.auth.getSession().then(async ({ data }) => {
      if (!active) return;
      setSession(data.session);
      await loadProfile(data.session);
      if (active) setLoading(false);
    });
    const { data: sub } = supabase.auth.onAuthStateChange((event, next) => {
      setSession(next);
      // Cached server data belongs to the account that fetched it: drop it when that account leaves.
      if (event === 'SIGNED_OUT') queryClient.clear();
      if (event === 'SIGNED_IN' || event === 'SIGNED_OUT' || event === 'USER_UPDATED') {
        loadProfile(next);
      }
    });
    return () => {
      active = false;
      sub.subscription.unsubscribe();
    };
  }, [loadProfile]);

  const refreshProfile = useCallback(() => loadProfile(session), [loadProfile, session]);

  const updateProfile = useCallback(
    async (changes: Partial<Omit<Profile, 'id'>>) => {
      if (!session) throw new Error('Not signed in.');
      const { data, error } = await supabase
        .from('profiles')
        .update(changes)
        .eq('id', session.user.id)
        .select('id, real_name, nickname, name_display, avatar_url')
        .single();
      if (error) throw error;
      setProfile(data as Profile);
    },
    [session],
  );

  const signOut = useCallback(async () => {
    await supabase.auth.signOut();
  }, []);

  return (
    <AuthContext.Provider
      value={{
        loading,
        session,
        profile,
        profileComplete: !!profile?.nickname,
        refreshProfile,
        updateProfile,
        signOut,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const value = useContext(AuthContext);
  if (!value) throw new Error('useAuth must be used inside <AuthProvider>.');
  return value;
}
