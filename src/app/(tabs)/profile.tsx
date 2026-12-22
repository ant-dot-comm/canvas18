import { useState } from 'react';
import { KeyboardAvoidingView, Platform, ScrollView, StyleSheet, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

import { NameDisplayToggle } from '@/components/name-display-toggle';
import { NicknameEditor } from '@/components/nickname-editor';
import { ThemedText } from '@/components/themed-text';
import { ThemedView } from '@/components/themed-view';
import { Button } from '@/components/ui/button';
import { TextField } from '@/components/ui/text-field';
import { BottomTabInset, MaxContentWidth, Spacing } from '@/constants/theme';
import { useAuth } from '@/lib/auth';
import { TEXT_LIMITS, textProblem } from '@/lib/rules';
import { nicknameProblem } from '@/lib/nicknames';

export default function ProfileScreen() {
  const { profile, session, updateProfile, signOut } = useAuth();
  const [realName, setRealName] = useState(profile?.real_name ?? '');
  const [nickname, setNickname] = useState(profile?.nickname ?? '');
  const [display, setDisplay] = useState<'nickname' | 'real'>(profile?.name_display ?? 'nickname');
  const [saving, setSaving] = useState(false);
  const [message, setMessage] = useState<{ text: string; error?: boolean } | null>(null);

  const changed =
    realName.trim() !== (profile?.real_name ?? '') ||
    nickname.trim() !== (profile?.nickname ?? '') ||
    display !== profile?.name_display;

  async function save() {
    const problem = nicknameProblem(nickname);
    if (problem) return setMessage({ text: problem, error: true });
    const nameProblem = textProblem('realName', realName, 'Your real name');
    if (nameProblem) return setMessage({ text: nameProblem, error: true });
    if (display === 'real' && !realName.trim())
      return setMessage({ text: 'Add your real name to show it.', error: true });
    setSaving(true);
    setMessage(null);
    try {
      await updateProfile({ real_name: realName.trim(), nickname: nickname.trim(), name_display: display });
      setMessage({ text: 'Saved. Fresh coat of paint.' });
    } catch {
      setMessage({ text: 'Couldn\u2019t save. Try again.', error: true });
    } finally {
      setSaving(false);
    }
  }

  const shownAs = display === 'real' && realName.trim() ? realName.trim() : nickname.trim();

  return (
    <ThemedView style={styles.fill}>
      <SafeAreaView style={styles.fill} edges={['top']}>
        <KeyboardAvoidingView behavior={Platform.OS === 'ios' ? 'padding' : undefined} style={styles.fill}>
          <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
            <View style={styles.header}>
              <ThemedText type="subtitle">{shownAs || 'Your profile'}</ThemedText>
              <ThemedText type="small" themeColor="textSecondary">
                {session?.user.email}
              </ThemedText>
            </View>

            <View style={styles.section}>
              <ThemedText type="smallBold">Real name</ThemedText>
              <TextField
                value={realName}
                onChangeText={setRealName}
                maxLength={TEXT_LIMITS.realName.max}
                autoCapitalize="words"
                textContentType="name"
              />
            </View>

            <View style={styles.section}>
              <ThemedText type="smallBold">Nickname</ThemedText>
              <NicknameEditor value={nickname} onChange={setNickname} />
            </View>

            <View style={styles.section}>
              <ThemedText type="smallBold">Show me as</ThemedText>
              <NameDisplayToggle value={display} onChange={setDisplay} />
              <ThemedText type="small" themeColor="textSecondary">
                This is the name on scorecards, leaderboards and duels.
              </ThemedText>
            </View>

            {message && (
              <ThemedText
                type="small"
                style={message.error ? styles.error : undefined}
                accessibilityRole="alert"
              >
                {message.text}
              </ThemedText>
            )}

            <Button label="Save changes" onPress={save} busy={saving} disabled={!changed} />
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
    paddingBottom: BottomTabInset + Spacing.four,
    width: '100%',
    maxWidth: MaxContentWidth / 2,
    alignSelf: 'center',
  },
  header: { gap: Spacing.one },
  section: { gap: Spacing.two },
  error: { color: '#C2412D' },
});
