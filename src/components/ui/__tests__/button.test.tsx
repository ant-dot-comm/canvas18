import { screen, userEvent } from '@testing-library/react-native';

import { Button } from '@/components/ui/button';
import { renderWithProviders } from '@/test/utils';

describe('Button', () => {
  it('shows its label and calls onPress', async () => {
    const user = userEvent.setup();
    const onPress = jest.fn();
    await renderWithProviders(<Button label="Tee off" onPress={onPress} />);
    await user.press(screen.getByRole('button', { name: 'Tee off' }));
    expect(onPress).toHaveBeenCalledTimes(1);
  });

  it('ignores presses while disabled', async () => {
    const user = userEvent.setup();
    const onPress = jest.fn();
    await renderWithProviders(<Button label="Tee off" onPress={onPress} disabled />);
    await user.press(screen.getByRole('button'));
    expect(onPress).not.toHaveBeenCalled();
  });

  it('marks itself busy and blocks presses while busy', async () => {
    const user = userEvent.setup();
    const onPress = jest.fn();
    await renderWithProviders(<Button label="Tee off" onPress={onPress} busy />);
    const button = screen.getByRole('button');
    expect(button).toBeBusy();
    expect(button).toBeDisabled();
    await user.press(button);
    expect(onPress).not.toHaveBeenCalled();
  });
});
