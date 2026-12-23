/**
 * Контракт сообщений между React Native и Godot (SPEC.md, раздел 5).
 * Godot-сторона: godot/scripts/bridge.gd (autoload Bridge поверх singleton "ReactNative"
 * из react-native-godot). Весь игровой UI рисует Godot; RN — только оболочка.
 */

export type BoosterId = 'hammer' | 'rake' | 'pitchfork' | 'shuffle' | 'rocket' | 'bomb' | 'rainbow';

export const BOOSTER_IDS: readonly BoosterId[] = [
  'hammer',
  'rake',
  'pitchfork',
  'shuffle',
  'rocket',
  'bomb',
  'rainbow',
];

/** Вид спец-эффекта (совпадает с effects[].kind в MatchLogic). */
export type SpecialKind =
  | 'rocket_h'
  | 'rocket_v'
  | 'bomb'
  | 'rainbow'
  | 'propeller'
  | 'cross'
  | 'big_bomb'
  | 'mega';

export type Boosters = Record<BoosterId, number>;

export interface Zone {
  index: number;
  name: string;
}

/** Профиль игрока (сообщения "ready" / "state"). */
export interface Profile {
  coins: number;
  /** Следующий непройденный уровень (с 1). */
  level: number;
  max_level: number;
  total_stars: number;
  streak: number;
  boosters: Boosters;
  zone: Zone;
  levels_count: number;
}

/** Godot -> React Native */
export type GodotMessage =
  | ({ type: 'ready' } & Profile)
  | ({ type: 'state' } & Profile)
  | { type: 'level_start'; level: number }
  | { type: 'level_end'; level: number; won: boolean; stars: number; score: number; coins: number }
  | { type: 'cascade'; level: number }
  | { type: 'special'; kind: SpecialKind | string }
  | { type: 'booster'; id: BoosterId | string }
  | { type: 'reward'; kind: string; amount: number }
  | { type: 'open_url'; url: string };

export type GodotMessageType = GodotMessage['type'];

/** React Native -> Godot */
export type RnMessage =
  | { type: 'get_state' }
  /** Оставлено для совместимости: по умолчанию весь UI рисует Godot, RN его не скрывает. */
  | { type: 'set_hud'; visible: boolean }
  | { type: 'reset' }
  | { type: 'toast'; text: string }
  | { type: 'open_level'; level: number };

export const EMPTY_BOOSTERS: Boosters = {
  hammer: 0,
  rake: 0,
  pitchfork: 0,
  shuffle: 0,
  rocket: 0,
  bomb: 0,
  rainbow: 0,
};

export const EMPTY_PROFILE: Profile = {
  coins: 0,
  level: 1,
  max_level: 0,
  total_stars: 0,
  streak: 0,
  boosters: EMPTY_BOOSTERS,
  zone: { index: 0, name: '' },
  levels_count: 0,
};

export function isGodotMessage(value: unknown): value is GodotMessage {
  return (
    typeof value === 'object' &&
    value !== null &&
    typeof (value as { type?: unknown }).type === 'string'
  );
}

/** Из игры открываем только страницы нашего сайта. */
export function isAllowedUrl(url: unknown): url is string {
  return typeof url === 'string' && url.startsWith('https://dezn.group/');
}

function num(value: unknown, fallback: number): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
}

/**
 * Достаёт профиль из сообщения "ready"/"state", подставляя значения по умолчанию
 * для отсутствующих/битых полей (Godot может прислать числа как float).
 */
export function profileFrom(raw: unknown): Profile {
  const src = (typeof raw === 'object' && raw !== null ? raw : {}) as Record<string, unknown>;
  const b = (typeof src.boosters === 'object' && src.boosters !== null ? src.boosters : {}) as Record<
    string,
    unknown
  >;
  const z = (typeof src.zone === 'object' && src.zone !== null ? src.zone : {}) as Record<string, unknown>;
  const boosters = { ...EMPTY_BOOSTERS };
  for (const id of BOOSTER_IDS) boosters[id] = num(b[id], 0);
  return {
    coins: num(src.coins, EMPTY_PROFILE.coins),
    level: num(src.level, EMPTY_PROFILE.level),
    max_level: num(src.max_level, EMPTY_PROFILE.max_level),
    total_stars: num(src.total_stars, EMPTY_PROFILE.total_stars),
    streak: num(src.streak, EMPTY_PROFILE.streak),
    boosters,
    zone: { index: num(z.index, 0), name: typeof z.name === 'string' ? z.name : '' },
    levels_count: num(src.levels_count, EMPTY_PROFILE.levels_count),
  };
}

export function formatCoins(n: number): string {
  if (n >= 1_000_000_000) return `${(n / 1_000_000_000).toFixed(2)}B`;
  if (n >= 1_000_000) return `${(n / 1_000_000).toFixed(2)}M`;
  if (n >= 10_000) return `${(n / 1_000).toFixed(1)}K`;
  return String(n);
}
