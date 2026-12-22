import * as AppleAuthentication from 'expo-apple-authentication';
import { useEffect, useState } from 'react';
import { KeyboardAvoidingView, Platform, ScrollView, StyleSheet, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { ThemedText } from '@/components/themed-text';
import { ThemedView } from '@/components/themed-view';
import { Button } from '@/components/ui/button';
import { TextField } from '@/components/ui/text-field';
import { MaxContentWidth, Spacing } from '@/constants/theme';
import { useColorScheme } from '@/hooks/use-color-scheme';
import { TEXT_LIMITS } from '@/lib/rules';
import { supabase } from '@/lib/supabase';

type Busy = 'apple' | 'google' | 'send' | 'verify' | null;

/** Saves the name Apple shares on the very first sign-in, if the profile has none yet. */
async function saveAppleName(fullName: AppleAuthentication.AppleAuthenticationFullName | null) {
  // Capped to the database limit, so a very long name is shortened instead of rejected.
  const full = fullName ? AppleAuthentication.formatFullName(fullName).trim() : '';
  const name = full.slice(0, TEXT_LIMITS.realName.max).trim();
  const { data } = await supabase.auth.getUser();
  if (!name || !data.user) return;
  const { error } = await supabase
    .from('profiles')
    .update({ real_name: name })
    .eq('id', data.user.id)
    .eq('real_name', '');
  // Not fatal: sign-in worked, and the person can add their name on the next screen.
  if (error) console.warn('Could not save the name Apple shared', error.message);
}

export default function SignInScreen() {
  const scheme = useColorScheme();
  const [appleAvailable, setAppleAvailable] = useState(false);
  const [busy, setBusy] = useState<Busy>(null);
  const [error, setError] = useState<string | null>(null);
  const [email, setEmail] = useState('');
  const [codeSentTo, setCodeSentTo] = useState<string | null>(null);
  const [code, setCode] = useState('');

  useEffect(() => {
    if (Platform.OS === 'ios') AppleAuthentication.isAvailableAsync().then(setAppleAvailable);
  }, []);

  async function run(kind: Exclude<Busy, null>, action: () => Promise<void>) {
    setBusy(kind);
    setError(null);
    try {
      await action();
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Something went sideways. Try again.');
    } finally {
      setBusy(null);
    }
  }

  const signInWithApple = () =>
    run('apple', async () => {
      try {
        const credential = await AppleAuthentication.signInAsync({
          requestedScopes: [
            AppleAuthentication.AppleAuthenticationScope.FULL_NAME,
            AppleAuthentication.AppleAuthenticationScope.EMAIL,
          ],
        });
        if (!credential.identityToken) throw new Error('Apple didn\u2019t send a sign-in token.');
        const { error } = await supabase.auth.signInWithIdToken({
          provider: 'apple',
          token: credential.identityToken,
        });
        if (error) throw error;
        await saveAppleName(credential.fullName);
      } catch (e) {
        if ((e as { code?: string }).code === 'ERR_REQUEST_CANCELED') return;
        throw e;
      }
    });

  const signInWithGoogle = () =>
    run('google', async () => {
      if (Platform.OS === 'web') {
        const { error } = await supabase.auth.signInWithOAuth({
          provider: 'google',
          options: { redirectTo: window.location.origin },
        });
        if (error) throw error;
        return;
      }
      // Loaded lazily: the native module only exists in a development or store build.
      const { GoogleSignin, isSuccessResponse } = await import('@react-native-google-signin/google-signin');
      GoogleSignin.configure({
        webClientId: process.env.EXPO_PUBLIC_GOOGLE_WEB_CLIENT_ID,
        iosClientId: process.env.EXPO_PUBLIC_GOOGLE_IOS_CLIENT_ID,
      });
      await GoogleSignin.hasPlayServices();
      const response = await GoogleSignin.signIn();
      if (!isSuccessResponse(response)) return; // Cancelled.
      const token = response.data.idToken;
      if (!token) throw new Error('Google didn\u2019t send a sign-in token.');
      const { error } = await supabase.auth.signInWithIdToken({ provider: 'google', token });
      if (error) throw error;
    });

  const sendCode = () =>
    run('send', async () => {
      const address = email.trim().toLowerCase();
      if (!/^\S+@\S+\.\S+$/.test(address)) throw new Error('That email looks off. Check it and try again.');
      const { error } = await supabase.auth.signInWithOtp({ email: address });
      if (error) throw error;
      setCodeSentTo(address);
      setCode('');
    });

  const verifyCode = () =>
    run('verify', async () => {
      if (!codeSentTo) return;
      const { error } = await supabase.auth.verifyOtp({
        email: codeSentTo,
        token: code.trim(),
        type: 'email',
      });
      if (error) throw new Error('That code didn\u2019t match. Check the latest email and try again.');
    });

  return (
    <ThemedView style={styles.fill}>
      <SafeAreaView style={styles.fill}>
        <KeyboardAvoidingView behavior={Platform.OS === 'ios' ? 'padding' : undefined} style={styles.fill}>
          <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
            <View style={styles.header}>
              <ThemedText type="subtitle">Canvas18</ThemedText>
              <ThemedText themeColor="textSecondary">
                Every round is a painting. The course is your canvas, every shot is a stroke.
              </ThemedText>
            </View>

            {codeSentTo ? (
              <View style={styles.section}>
                <ThemedText>We sent a 6-digit code to {codeSentTo}.</ThemedText>
                <TextField
                  value={code}
                  onChangeText={setCode}
                  placeholder="123456"
                  keyboardType="number-pad"
                  textContentType="oneTimeCode"
                  autoComplete="one-time-code"
                  maxLength={6}
                  autoFocus
                />
                <Button
                  label="Sign in"
                  onPress={verifyCode}
                  busy={busy === 'verify'}
                  disabled={code.trim().length < 6}
                />
                <Button
                  label="Use a different email"
                  variant="secondary"
                  onPress={() => {
                    setCodeSentTo(null);
                    setError(null);
                  }}
                />
              </View>
            ) : (
              <View style={styles.section}>
                {appleAvailable && (
                  <AppleAuthentication.AppleAuthenticationButton
                    buttonType={AppleAuthentication.AppleAuthenticationButtonType.SIGN_IN}
                    buttonStyle={
                      scheme === 'dark'
                        ? AppleAuthentication.AppleAuthenticationButtonStyle.WHITE
                        : AppleAuthentication.AppleAuthenticationButtonStyle.BLACK
                    }
                    cornerRadius={14}
                    style={styles.appleButton}
                    onPress={signInWithApple}
                  />
                )}
                <Button
                  label="Continue with Google"
                  variant="secondary"
                  onPress={signInWithGoogle}
                  busy={busy === 'google'}
                />

                <ThemedText type="small" themeColor="textSecondary" style={styles.or}>
                  or get a code by email
                </ThemedText>
                <TextField
                  value={email}
                  onChangeText={setEmail}
                  placeholder="you@example.com"
                  keyboardType="email-address"
                  textContentType="emailAddress"
                  autoComplete="email"
                  autoCapitalize="none"
                  autoCorrect={false}
                  onSubmitEditing={sendCode}
                />
                <Button
                  label="Email me a code"
                  onPress={sendCode}
                  busy={busy === 'send'}
                  disabled={!email.trim()}
                />
              </View>
            )}

            {error && (
              <ThemedText type="small" style={styles.error} accessibilityRole="alert">
                {error}
              </ThemedText>
            )}
          </ScrollView>
        </KeyboardAvoidingView>
      </SafeAreaView>
    </ThemedView>
  );
}

const styles = StyleSheet.create({
  fill: { flex: 1 },
  content: {
    flexGrow: 1,
    justifyContent: 'center',
    gap: Spacing.five,
    padding: Spacing.four,
    width: '100%',
    maxWidth: MaxContentWidth / 2,
    alignSelf: 'center',
  },
  header: { gap: Spacing.two },
  section: { gap: Spacing.three },
  appleButton: { height: 50 },
  or: { textAlign: 'center', marginTop: Spacing.two },
  error: { color: '#C2412D' },
});
