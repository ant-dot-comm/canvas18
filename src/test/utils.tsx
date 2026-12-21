import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { render, renderHook, type RenderOptions } from '@testing-library/react-native';
import type { ReactElement, ReactNode } from 'react';

/** A fresh query client per test: no retries, no shared cache between tests. */
export function createTestQueryClient() {
  return new QueryClient({
    defaultOptions: { queries: { retry: false, gcTime: Infinity }, mutations: { retry: false } },
  });
}

function wrapperFor(client: QueryClient) {
  return function Wrapper({ children }: { children: ReactNode }) {
    return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  };
}

/** Renders a component inside the app's providers. Await it: rendering is async in Testing Library 14. */
export async function renderWithProviders(ui: ReactElement, options?: Omit<RenderOptions, 'wrapper'>) {
  const client = createTestQueryClient();
  const result = await render(ui, { wrapper: wrapperFor(client), ...options });
  return { client, ...result };
}

/** Renders a hook (such as a TanStack Query data hook) inside the app's providers. Await it. */
export async function renderHookWithProviders<Result>(hook: () => Result) {
  const client = createTestQueryClient();
  const result = await renderHook(hook, { wrapper: wrapperFor(client) });
  return { client, ...result };
}
