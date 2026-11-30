import { EMPTY_PROFILE, GodotMessage, formatCoins, isGodotMessage, profileFrom } from '../src/bridge';
import {
  PATTERN_CASCADE,
  PATTERN_SPECIAL,
  PATTERN_WIN,
  createHapticGate,
  hapticPatternFor,
} from '../src/haptics';

describe('bridge helpers', () => {
  test('formatCoins', () => {
    expect(formatCoins(0)).toBe('0');
    expect(formatCoins(9999)).toBe('9999');
    expect(formatCoins(12_345)).toBe('12.3K');
    expect(formatCoins(2_500_000)).toBe('2.50M');
    expect(formatCoins(3_000_000_000)).toBe('3.00B');
  });

  test('isGodotMessage accepts only objects with a string type', () => {
    expect(isGodotMessage({ type: 'state', coins: 1 })).toBe(true);
    expect(isGodotMessage({ type: 'level_end', level: 3, won: true, stars: 2, score: 900, coins: 40 })).toBe(true);
    expect(isGodotMessage({ type: 7 })).toBe(false);
    expect(isGodotMessage({ coins: 1 })).toBe(false);
    expect(isGodotMessage(null)).toBe(false);
    expect(isGodotMessage(undefined)).toBe(false);
    expect(isGodotMessage('state')).toBe(false);
  });

  test('profileFrom reads a full profile', () => {
    const p = profileFrom({
      type: 'state',
      coins: 250,
      level: 12,
      max_level: 11,
      total_stars: 30,
      streak: 2,
      boosters: { hammer: 1, rake: 2, pitchfork: 3, shuffle: 4, rocket: 5, bomb: 6, rainbow: 7 },
      zone: { index: 1, name: 'Ягодная роща' },
      levels_count: 60,
    });
    expect(p).toEqual({
      coins: 250,
      level: 12,
      max_level: 11,
      total_stars: 30,
      streak: 2,
      boosters: { hammer: 1, rake: 2, pitchfork: 3, shuffle: 4, rocket: 5, bomb: 6, rainbow: 7 },
      zone: { index: 1, name: 'Ягодная роща' },
      levels_count: 60,
    });
  });

  test('profileFrom falls back to defaults for missing or broken fields', () => {
    expect(profileFrom(null)).toEqual(EMPTY_PROFILE);
    const p = profileFrom({ coins: 'lots', boosters: { hammer: 2 }, zone: 'x' });
    expect(p.coins).toBe(0);
    expect(p.level).toBe(1);
    expect(p.boosters.hammer).toBe(2);
    expect(p.boosters.rainbow).toBe(0);
    expect(p.zone).toEqual({ index: 0, name: '' });
  });
});

describe('haptics', () => {
  const cascade = (level: number): GodotMessage => ({ type: 'cascade', level });
  const special = (kind: string): GodotMessage => ({ type: 'special', kind });

  test('cascade vibrates only from level 3', () => {
    expect(hapticPatternFor(cascade(0))).toBeNull();
    expect(hapticPatternFor(cascade(2))).toBeNull();
    expect(hapticPatternFor(cascade(3))).toBe(PATTERN_CASCADE);
    expect(hapticPatternFor(cascade(6))).toBe(PATTERN_CASCADE);
  });

  test('only strong specials vibrate', () => {
    for (const kind of ['bomb', 'big_bomb', 'rainbow', 'mega']) {
      expect(hapticPatternFor(special(kind))).toBe(PATTERN_SPECIAL);
    }
    for (const kind of ['rocket_h', 'rocket_v', 'propeller', 'cross']) {
      expect(hapticPatternFor(special(kind))).toBeNull();
    }
  });

  test('level_end: celebratory pattern on win, nothing on loss', () => {
    const end = (won: boolean): GodotMessage => ({ type: 'level_end', level: 5, won, stars: won ? 3 : 0, score: 1000, coins: 10 });
    expect(hapticPatternFor(end(true))).toBe(PATTERN_WIN);
    expect(hapticPatternFor(end(false))).toBeNull();
    expect(PATTERN_WIN.length).toBeGreaterThan(PATTERN_SPECIAL.length);
  });

  test('other messages are silent', () => {
    expect(hapticPatternFor({ type: 'level_start', level: 1 })).toBeNull();
    expect(hapticPatternFor({ type: 'booster', id: 'hammer' })).toBeNull();
    expect(hapticPatternFor({ type: 'reward', kind: 'coins', amount: 50 })).toBeNull();
    expect(hapticPatternFor({ type: 'state', ...EMPTY_PROFILE })).toBeNull();
  });

  test('gate throttles regular pulses but always lets the win through', () => {
    const gate = createHapticGate(300);
    expect(gate(PATTERN_CASCADE, 1000)).toBe(true);
    expect(gate(PATTERN_SPECIAL, 1100)).toBe(false);
    expect(gate(PATTERN_CASCADE, 1299)).toBe(false);
    expect(gate(PATTERN_CASCADE, 1300)).toBe(true);
    expect(gate(PATTERN_WIN, 1310)).toBe(true);
    expect(gate(PATTERN_CASCADE, 1400)).toBe(false);
    expect(gate(PATTERN_CASCADE, 1610)).toBe(true);
  });
});
