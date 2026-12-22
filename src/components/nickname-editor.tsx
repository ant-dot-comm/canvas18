import { Pressable, StyleSheet, View } from 'react-native';

import { ThemedText } from '@/components/themed-text';
import { Button } from '@/components/ui/button';
import { TextField } from '@/components/ui/text-field';
import { Spacing } from '@/constants/theme';
import { useTheme } from '@/hooks/use-theme';
import { LIMITS } from '@/lib/helpers/text-rules';
import { NICKNAME_PICKS, randomNickname } from '@/lib/nicknames';

type Props = {
  value: string;
  onChange: (nickname: string) => void;
};

/** Pick a ready-made nickname, shuffle for a random one, or type your own. */
export function NicknameEditor({ value, onChange }: Props) {
  const theme = useTheme();
  return (
    <View style={styles.wrap}>
      <TextField
        value={value}
        onChangeText={onChange}
        placeholder="Type your own"
        maxLength={LIMITS.nickname.max}
        autoCapitalize="words"
        accessibilityLabel="Nickname"
      />
      <Button label="Shuffle a random one" variant="secondary" onPress={() => onChange(randomNickname())} />
      <ThemedText type="small" themeColor="textSecondary">
        Or pick one
      </ThemedText>
      <View style={styles.chips}>
        {NICKNAME_PICKS.map((name) => {
          const selected = value === name;
          return (
            <Pressable
              key={name}
              accessibilityRole="button"
              accessibilityState={{ selected }}
              onPress={() => onChange(name)}
              style={[styles.chip, { backgroundColor: selected ? theme.text : theme.backgroundElement }]}
            >
              <ThemedText type="small" style={{ color: selected ? theme.background : theme.text }}>
                {name}
              </ThemedText>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { gap: Spacing.three },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: Spacing.two },
  chip: { paddingVertical: Spacing.two, paddingHorizontal: Spacing.three, borderRadius: 999 },
});
