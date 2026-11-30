/**
 * Палитра оболочки — в тон Godot-палитре (godot/scripts/ui/palette.gd): яркая, конфетная.
 */
export const colors = {
  pink: '#ff5c9a',
  pinkDark: '#c42a68',
  yellow: '#ffd23f',
  yellowDark: '#e08a00',
  sky: '#5fd3ff',
  skyDark: '#1f6fd1',
  meadow: '#b8f7a0',
  green: '#35d05c',
  orange: '#ff9f1c',
  white: '#ffffff',
  ink: '#3a1f5c',
  inkSoft: '#6b4f8f',
  outline: '#2b1450',
  panel: '#fff7e8',
  /** Фон под GodotView, пока движок не нарисовал первый кадр. */
  bg: '#5fd3ff',
} as const;

/** Цвета фигурок (Palette.PIECES[*][0]). */
export const pieceColors = ['#ff4d6d', '#3d8bff', '#3ddc5a', '#ffc928', '#a65bff', '#ff8a1f'] as const;
