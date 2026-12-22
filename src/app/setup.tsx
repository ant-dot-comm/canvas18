import { useState } from 'react';
import { KeyboardAvoidingView, Platform, ScrollView, StyleSheet, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { NameDisplayToggle } from '@/components/name-display-toggle';
import { NicknameEditor } from '@/components/nickname-editor';
import { ThemedText } from '@/components/themed-text';
import { ThemedView } from '@/components/themed-view';
import { Button } from '@/components/ui/button';
import { TextField } from '@/components/ui/text-field';
import { MaxContentWidth, Spacing } from '@/constants/theme';
import { useAuth } from '@/lib/auth';
import { TEXT_LIMITS, textProblem } from '@/lib/rules';
import { nicknameProblem, randomNickname } from '@/lib/nicknames';

/** First-run profile setup: real name, nickname, and which one to show. */
export default function SetupScreen() {
  const { profile, updateProfile, signOut } = useAuth();
  const [realName, setRealName] = useState(profile?.real_name ?? '');
  const [nickname, setNickname] = useState(() => randomNickname());
  const [display, setDisplay] = useState<'nickname' | 'real'>(profile?.name_display ?? 'nickname');
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function save() {
    const problem = nicknameProblem(nickname);
    if (problem) return setError(problem);
    const nameProblem = textProblem('realName', realName, 'Your real name');
    if (nameProblem) return setError(nameProblem);
    if (display === 'real' && !realName.trim()) return setError('Add your real name to show it.');
    setSaving(true);
    setError(null);
    try {
      await updateProfile({ real_name: realName.trim(), nickname: nickname.trim(), name_display: display });
    } catch {
      setError('Couldn\u2019t save your profile. Try again.');
    } finally {
      setSaving(false);
    }
  }

  return (
    <ThemedView style={styles.fill}>
      <SafeAreaView style={styles.fill}>
        <KeyboardAvoidingView behavior={Platform.OS === 'ios' ? 'padding' : undefined} style={styles.fill}>
          <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
            <View style={styles.header}>
              <ThemedText type="subtitle">Sign your work</ThemedText>
              <ThemedText themeColor="textSecondary">
                Every artist needs a name. You can change it anytime.
              </ThemedText>
            </View>

            <View style={styles.section}>
              <ThemedText type="smallBold">Your real name</ThemedText>
              <TextField
                value={realName}
                onChangeText={setRealName}
                maxLength={TEXT_LIMITS.realName.max}
                placeholder="First and last name"
                textContentType="name"
                autoComplete="name"
                autoCapitalize="words"
              />
            </View>

            <View style={styles.section}>
              <ThemedText type="smallBold">Your nickname</ThemedText>
              <NicknameEditor value={nickname} onChange={setNickname} />
            </View>

            <View style={styles.section}>
              <ThemedText type="smallBold">Show me as</ThemedText>
              <NameDisplayToggle value={display} onChange={setDisplay} />
            </View>

            {error && (
              <ThemedText type="small" style={styles.error} accessibilityRole="alert">
                {error}
              </ThemedText>
            )}

            <Button label="Start painting" onPress={save} busy={saving} />
            <Button label="Sign out" variant="secondary" onPress={signOut} />
          </ScrollView>
        </KeyboardAvoidingView>
      </SafeAreaView>
    </ThemedView>
  );
}

const styles = StyleSheet.create({
  fill: { flex: 1 },
  content: {
    gap: Spacing.four,
    padding: Spacing.four,
    width: '100%',
    maxWidth: MaxContentWidth / 2,
    alignSelf: 'center',
  },
  header: { gap: Spacing.two, marginTop: Spacing.four },
  section: { gap: Spacing.two },
  error: { color: '#C2412D' },
});
