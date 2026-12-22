import { nicknameProblem, NICKNAME_PICKS, randomNickname, realNameProblem } from '@/lib/nicknames';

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

describe('nickname length', () => {
  it('counts emoji as one character each', () => {
    expect(nicknameProblem('🎨')).toBe('Nicknames need at least 2 characters.');
    expect(nicknameProblem('🎨🏌')).toBeNull();
    expect(nicknameProblem('🎨'.repeat(30))).toBeNull();
  });
});

describe('realNameProblem', () => {
  it('allows an empty name or up to 60 characters', () => {
    expect(realNameProblem('')).toBeNull();
    expect(realNameProblem('x'.repeat(60))).toBeNull();
    expect(realNameProblem('x'.repeat(61))).toBe('Keep your name to 60 characters or fewer.');
  });
});
