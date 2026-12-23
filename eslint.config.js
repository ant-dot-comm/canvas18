// https://docs.expo.dev/guides/using-eslint/
const { defineConfig } = require('eslint/config');
const expoConfig = require('eslint-config-expo/flat');
const prettierConfig = require('eslint-config-prettier');

// Layer rules: code may only import from layers below it. See docs/architecture.md.
const noAppCode = {
  group: ['@/features', '@/features/*', '@/app', '@/app/*', '**/features/**', '**/app/**'],
  message: 'The design system (src/ui) and helpers must not depend on app or feature code.',
};
const noDataLayer = {
  group: [
    '@/lib/supabase',
    '@/lib/supabase/*',
    '**/lib/supabase',
    '**/lib/supabase/*',
    '@supabase/*',
    '@tanstack/react-query',
    '@/lib/query',
    '@/lib/auth',
  ],
  message: 'Data access belongs in src/features/<area>/api.ts and hooks, not here.',
};
// Routes may use the auth context and mount the query provider, but never call Supabase directly.
const noDirectData = {
  group: [
    '@/lib/supabase',
    '@/lib/supabase/*',
    '**/lib/supabase',
    '**/lib/supabase/*',
    '@supabase/*',
    '@tanstack/react-query',
  ],
  message: 'Routes stay thin: call feature hooks from src/features/<area> instead of Supabase.',
};
const noRouter = {
  group: ['expo-router'],
  message: 'Components take callbacks; navigation happens in features and routes.',
};

module.exports = defineConfig([
  expoConfig,
  prettierConfig,
  {
    ignores: ['dist/*', 'ios/*', 'android/*', '.expo/*'],
  },
  {
    // src/components/ui is the starter design system; it moves into src/ui in the restructure.
    files: ['src/ui/**/*.{ts,tsx}', 'src/components/ui/**/*.{ts,tsx}'],
    rules: {
      'no-restricted-imports': ['error', { patterns: [noAppCode, noDataLayer, noRouter] }],
    },
  },
  {
    // src/lib/nicknames.ts is a helper that moves into src/lib/helpers in the restructure.
    files: ['src/lib/helpers/**/*.{ts,tsx}', 'src/lib/nicknames.ts'],
    rules: {
      'no-restricted-imports': [
        'error',
        {
          patterns: [
            noAppCode,
            noDataLayer,
            noRouter,
            { group: ['react', 'react-native'], message: 'Helpers are plain functions.' },
          ],
        },
      ],
    },
  },
  {
    // Routes stay thin. Warn for now; becomes an error once existing screens move into src/features.
    files: ['src/app/**/*.{ts,tsx}'],
    rules: {
      'no-restricted-imports': ['warn', { patterns: [noDirectData] }],
    },
  },
]);
