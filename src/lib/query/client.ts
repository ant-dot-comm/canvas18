import { focusManager, QueryClient } from '@tanstack/react-query';
import { AppState, Platform, type AppStateStatus } from 'react-native';

/** One query client for the app. Features read and write server data through hooks built on it. */
export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      // Scores and rounds change while people play: treat data as fresh for 30 seconds.
      staleTime: 30_000,
      retry: 1,
    },
  },
});

// Refetch stale queries when the app comes back to the foreground (the browser does this on web).
if (Platform.OS !== 'web') {
  AppState.addEventListener('change', (status: AppStateStatus) => {
    focusManager.setFocused(status === 'active');
  });
}
