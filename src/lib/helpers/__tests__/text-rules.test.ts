import { charCount, clampText, cleanText } from '@/lib/helpers/text-rules';

describe('cleanText', () => {
  it('trims whitespace, including non-breaking spaces', () => {
    expect(cleanText('  Lefty \u00a0')).toBe('Lefty');
  });

  it('removes control characters', () => {
    expect(cleanText('\tLe\u0000fty\n')).toBe('Lefty');
  });
});

describe('charCount', () => {
  it('counts an emoji as one character, like the database', () => {
    expect(charCount('🎨')).toBe(1);
    expect('🎨'.length).toBe(2);
  });
});

describe('clampText', () => {
  it('cuts to the limit and leaves no trailing space', () => {
    expect(clampText('Bartholomew Jones', 12)).toBe('Bartholomew');
  });

  it('never splits an emoji', () => {
    expect(clampText('🎨🎨🎨', 2)).toBe('🎨🎨');
  });
});
