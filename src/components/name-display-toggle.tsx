import { Pressable, StyleSheet, View } from 'react-native';

import { ThemedText } from '@/components/themed-text';
import { Spacing } from '@/constants/theme';
import { useTheme } from '@/hooks/use-theme';

type Props = {
  value: 'nickname' | 'real';
  onChange: (value: 'nickname' | 'real') => void;
};

const OPTIONS = [
  { value: 'nickname', label: 'Nickname' },
  { value: 'real', label: 'Real name' },
] as const;

/** Chooses which name shows everywhere this player appears. */
export function NameDisplayToggle({ value, onChange }: Props) {
  const theme = useTheme();
  return (
    <View accessibilityRole="radiogroup" style={[styles.row, { backgroundColor: theme.backgroundElement }]}>
      {OPTIONS.map((option) => {
        const selected = value === option.value;
        return (
          <Pressable
            key={option.value}
            accessibilityRole="radio"
            accessibilityState={{ checked: selected }}
            onPress={() => onChange(option.value)}
            style={[styles.option, selected && { backgroundColor: theme.background }]}
          >
            <ThemedText type="small" themeColor={selected ? 'text' : 'textSecondary'}>
              {option.label}
            </ThemedText>
          </Pressable>
        );
      })}
    </View>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', borderRadius: 14, padding: Spacing.one },
  option: { flex: 1, alignItems: 'center', paddingVertical: Spacing.two, borderRadius: 10 },
});
