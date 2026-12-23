import { nicknameProblem, NICKNAME_PICKS, randomNickname } from '@/lib/nicknames';

describe('nicknameProblem', () => {
  it('accepts a normal nickname', () => {
    expect(nicknameProblem('Van Golf')).toBeNull();
  });

  it('trims before checking length', () => {
    expect(nicknameProblem('  A  ')).toBe('Nicknames need at least 2 characters.');
    expect(nicknameProblem('  Ab  ')).toBeNull();
  });

  it('rejects names over 30 characters', () => {
    expect(nicknameProblem('x'.repeat(31))).toBe('Keep it to 30 characters or fewer.');
    expect(nicknameProblem('x'.repeat(30))).toBeNull();
  });
});

describe('randomNickname', () => {
  it('returns two words that pass validation', () => {
    for (let i = 0; i < 20; i++) {
      const name = randomNickname();
      expect(name.split(' ').length).toBeGreaterThanOrEqual(2);
      expect(nicknameProblem(name)).toBeNull();
    }
  });
});

describe('NICKNAME_PICKS', () => {
  it('only contains valid nicknames', () => {
    for (const name of NICKNAME_PICKS) expect(nicknameProblem(name)).toBeNull();
  });
});
