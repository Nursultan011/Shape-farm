/**
 * Хаптика оболочки: чистое отображение сообщений Godot -> паттерн вибрации
 * (формат react-native `Vibration.vibrate(pattern)`: [пауза, вибрация, пауза, вибрация, ...] в мс)
 * и простой ограничитель частоты, чтобы каскады не превращали телефон в миксер.
 */
import type { GodotMessage } from './bridge';

export type HapticPattern = number[];

export const PATTERN_CASCADE: HapticPattern = [0, 18];
export const PATTERN_SPECIAL: HapticPattern = [0, 30, 40, 22];
export const PATTERN_WIN: HapticPattern = [0, 40, 70, 40, 70, 90];

/** Спец-эффекты, достойные отдачи в руку. */
const STRONG_SPECIALS: ReadonlySet<string> = new Set(['bomb', 'big_bomb', 'rainbow', 'mega']);

/** Минимальный уровень каскада, с которого вибрируем. */
export const CASCADE_MIN_LEVEL = 3;

/** Паттерн для сообщения или null, если вибрировать не нужно. */
export function hapticPatternFor(msg: GodotMessage): HapticPattern | null {
  switch (msg.type) {
    case 'cascade':
      return msg.level >= CASCADE_MIN_LEVEL ? PATTERN_CASCADE : null;
    case 'special':
      return STRONG_SPECIALS.has(msg.kind) ? PATTERN_SPECIAL : null;
    case 'level_end':
      return msg.won ? PATTERN_WIN : null;
    default:
      return null;
  }
}

/** Важность паттерна: победа пробивает ограничитель всегда. */
function isPriority(pattern: HapticPattern): boolean {
  return pattern === PATTERN_WIN;
}

/**
 * Ограничитель: не чаще одного обычного импульса за `minIntervalMs`.
 * Победный паттерн проходит всегда. Время передаётся снаружи — для тестов.
 */
export function createHapticGate(minIntervalMs = 350) {
  let last = -Infinity;
  return (pattern: HapticPattern, now: number): boolean => {
    if (!isPriority(pattern) && now - last < minIntervalMs) return false;
    last = now;
    return true;
  };
}
