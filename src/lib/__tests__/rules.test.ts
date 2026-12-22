import { scoreProblem, textProblem } from '@/lib/rules';

describe('textProblem', () => {
  it('allows an empty optional field', () => {
    expect(textProblem('realName', '   ', 'Your real name')).toBeNull();
  });

  it('rejects a blank required field', () => {
    expect(textProblem('groupName', '  ', 'Group name')).toBe('Group name can\u2019t be blank.');
  });

  it('trims, then checks the maximum', () => {
    expect(textProblem('realName', ` ${'x'.repeat(80)} `, 'Your real name')).toBeNull();
    expect(textProblem('realName', 'x'.repeat(81), 'Your real name')).toBe(
      'Keep your real name to 80 characters or fewer.',
    );
  });
});

describe('scoreProblem', () => {
  it('accepts a normal score', () => {
    expect(scoreProblem(4, 2)).toBeNull();
    expect(scoreProblem(1, null)).toBeNull();
  });

  it('rejects strokes out of range or not whole', () => {
    expect(scoreProblem(0)).toBe('Strokes go from 1 to 15.');
    expect(scoreProblem(16)).toBe('Strokes go from 1 to 15.');
    expect(scoreProblem(3.5)).toBe('Strokes go from 1 to 15.');
  });

  it('rejects more putts than strokes', () => {
    expect(scoreProblem(3, 4)).toBe('You can\u2019t putt more times than you swing.');
  });
});
