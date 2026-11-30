import React, { useEffect, useMemo, useRef, useState } from 'react';
import { Animated, Easing, StyleSheet, Text, View } from 'react-native';
import { colors, pieceColors } from '../theme';

interface SplashProps {
  /** Когда true — заставка плавно исчезает и размонтируется. */
  hidden: boolean;
  onHidden?: () => void;
}

const BANDS = 14;
const FADE_MS = 450;

function hexToRgb(hex: string): [number, number, number] {
  const v = parseInt(hex.replace('#', ''), 16);
  return [(v >> 16) & 255, (v >> 8) & 255, v & 255];
}

function lerpColor(a: string, b: string, t: number): string {
  const [ar, ag, ab] = hexToRgb(a);
  const [br, bg, bb] = hexToRgb(b);
  const mix = (x: number, y: number) => Math.round(x + (y - x) * t);
  return `rgb(${mix(ar, br)},${mix(ag, bg)},${mix(ab, bb)})`;
}

interface Bubble {
  key: string;
  color: string;
  size: number;
  left: `${number}%`;
  top: `${number}%`;
  delay: number;
  round: boolean;
}

const BUBBLES: Bubble[] = [
  { key: 'a', color: pieceColors[0], size: 54, left: '10%', top: '14%', delay: 0, round: true },
  { key: 'b', color: pieceColors[1], size: 44, left: '76%', top: '11%', delay: 260, round: false },
  { key: 'c', color: pieceColors[3], size: 38, left: '82%', top: '34%', delay: 520, round: true },
  { key: 'd', color: pieceColors[4], size: 48, left: '6%', top: '40%', delay: 780, round: false },
  { key: 'e', color: pieceColors[2], size: 42, left: '18%', top: '70%', delay: 390, round: true },
  { key: 'f', color: pieceColors[5], size: 50, left: '72%', top: '66%', delay: 650, round: false },
];

function FloatingPiece({ bubble }: { bubble: Bubble }) {
  const t = useRef(new Animated.Value(0)).current;

  useEffect(() => {
    const loop = Animated.loop(
      Animated.sequence([
        Animated.delay(bubble.delay),
        Animated.timing(t, { toValue: 1, duration: 900, easing: Easing.inOut(Easing.sin), useNativeDriver: true }),
        Animated.timing(t, { toValue: 0, duration: 900, easing: Easing.inOut(Easing.sin), useNativeDriver: true }),
      ]),
    );
    loop.start();
    return () => loop.stop();
  }, [t, bubble.delay]);

  const translateY = t.interpolate({ inputRange: [0, 1], outputRange: [0, -14] });
  const rotate = t.interpolate({ inputRange: [0, 1], outputRange: ['-8deg', '8deg'] });
  const radius = bubble.round ? bubble.size / 2 : bubble.size * 0.28;

  return (
    <Animated.View
      style={[
        styles.piece,
        {
          left: bubble.left,
          top: bubble.top,
          width: bubble.size,
          height: bubble.size,
          borderRadius: radius,
          backgroundColor: bubble.color,
          transform: [{ translateY }, { rotate }],
        },
      ]}
    >
      <View
        style={[
          styles.pieceShine,
          { width: bubble.size * 0.42, height: bubble.size * 0.22, borderRadius: bubble.size * 0.12 },
        ]}
      />
    </Animated.View>
  );
}

function LoadingDots() {
  const t = useRef(new Animated.Value(0)).current;

  useEffect(() => {
    const loop = Animated.loop(
      Animated.timing(t, { toValue: 3, duration: 1200, easing: Easing.linear, useNativeDriver: true }),
    );
    loop.start();
    return () => loop.stop();
  }, [t]);

  const dotColors = [colors.pink, colors.yellow, colors.green];
  return (
    <View style={styles.dots}>
      {dotColors.map((c, i) => {
        const scale = t.interpolate({
          inputRange: [-1, i, i + 0.5, i + 1, 4],
          outputRange: [1, 1, 1.5, 1, 1],
          extrapolate: 'clamp',
        });
        return <Animated.View key={c} style={[styles.dot, { backgroundColor: c, transform: [{ scale }] }]} />;
      })}
    </View>
  );
}

/**
 * Яркая заставка поверх GodotView, пока Godot не прислал "ready".
 * Небо-«градиент» собрано из горизонтальных полос, солнце, холм луга и прыгающие фигурки.
 */
export function Splash({ hidden, onHidden }: SplashProps) {
  const [mounted, setMounted] = useState(true);
  const opacity = useRef(new Animated.Value(1)).current;
  const intro = useRef(new Animated.Value(0)).current;
  const pulse = useRef(new Animated.Value(0)).current;

  const bands = useMemo(
    () => Array.from({ length: BANDS }, (_, i) => lerpColor(colors.sky, colors.meadow, i / (BANDS - 1))),
    [],
  );

  useEffect(() => {
    Animated.spring(intro, { toValue: 1, friction: 5, tension: 60, useNativeDriver: true }).start();
    const loop = Animated.loop(
      Animated.sequence([
        Animated.timing(pulse, { toValue: 1, duration: 700, easing: Easing.inOut(Easing.quad), useNativeDriver: true }),
        Animated.timing(pulse, { toValue: 0, duration: 700, easing: Easing.inOut(Easing.quad), useNativeDriver: true }),
      ]),
    );
    loop.start();
    return () => loop.stop();
  }, [intro, pulse]);

  useEffect(() => {
    if (!hidden) return;
    const anim = Animated.timing(opacity, {
      toValue: 0,
      duration: FADE_MS,
      easing: Easing.out(Easing.quad),
      useNativeDriver: true,
    });
    anim.start(({ finished }) => {
      if (finished) {
        setMounted(false);
        onHidden?.();
      }
    });
    return () => anim.stop();
  }, [hidden, opacity, onHidden]);

  if (!mounted) return null;

  const titleScale = Animated.multiply(
    intro.interpolate({ inputRange: [0, 1], outputRange: [0.4, 1] }),
    pulse.interpolate({ inputRange: [0, 1], outputRange: [1, 1.04] }),
  );
  const subtitleY = intro.interpolate({ inputRange: [0, 1], outputRange: [40, 0] });

  return (
    <Animated.View pointerEvents={hidden ? 'none' : 'auto'} style={[StyleSheet.absoluteFill, { opacity }]}>
      <View style={styles.sky}>
        {bands.map((c, i) => (
          <View key={i} style={[styles.band, { backgroundColor: c }]} />
        ))}
      </View>

      <View style={styles.sunGlow} />
      <View style={styles.sun} />
      <View style={styles.hillBack} />
      <View style={styles.hillFront} />

      {BUBBLES.map(b => (
        <FloatingPiece key={b.key} bubble={b} />
      ))}

      <View style={styles.center} pointerEvents="none">
        <Animated.View style={{ transform: [{ scale: titleScale }] }}>
          <Text style={styles.titleShadow}>Shape Farm</Text>
          <Text style={styles.title}>Shape Farm</Text>
        </Animated.View>
        <Animated.View style={[styles.pill, { opacity: intro, transform: [{ translateY: subtitleY }] }]}>
          <Text style={styles.subtitle}>Match Party</Text>
        </Animated.View>
        <LoadingDots />
      </View>
    </Animated.View>
  );
}

const styles = StyleSheet.create({
  sky: { ...StyleSheet.absoluteFillObject, flexDirection: 'column' },
  band: { flex: 1 },
  sunGlow: {
    position: 'absolute',
    top: '6%',
    right: '-12%',
    width: 260,
    height: 260,
    borderRadius: 130,
    backgroundColor: colors.yellow,
    opacity: 0.35,
  },
  sun: {
    position: 'absolute',
    top: '11%',
    right: '-2%',
    width: 150,
    height: 150,
    borderRadius: 75,
    backgroundColor: colors.yellow,
    borderWidth: 6,
    borderColor: '#fff09a',
  },
  hillBack: {
    position: 'absolute',
    bottom: '-30%',
    left: '-40%',
    width: '120%',
    aspectRatio: 1,
    borderRadius: 9999,
    backgroundColor: '#7fe06a',
  },
  hillFront: {
    position: 'absolute',
    bottom: '-38%',
    right: '-45%',
    width: '130%',
    aspectRatio: 1,
    borderRadius: 9999,
    backgroundColor: colors.green,
  },
  piece: {
    position: 'absolute',
    borderWidth: 3,
    borderColor: 'rgba(255,255,255,0.85)',
    shadowColor: colors.outline,
    shadowOpacity: 0.3,
    shadowRadius: 6,
    shadowOffset: { width: 0, height: 4 },
    elevation: 4,
  },
  pieceShine: {
    position: 'absolute',
    top: '14%',
    left: '18%',
    backgroundColor: 'rgba(255,255,255,0.6)',
  },
  center: { ...StyleSheet.absoluteFillObject, alignItems: 'center', justifyContent: 'center' },
  title: {
    fontSize: 54,
    fontWeight: '900',
    color: colors.white,
    textAlign: 'center',
    textShadowColor: colors.pinkDark,
    textShadowRadius: 2,
    textShadowOffset: { width: 0, height: 0 },
  },
  titleShadow: {
    position: 'absolute',
    top: 5,
    left: 0,
    right: 0,
    fontSize: 54,
    fontWeight: '900',
    color: colors.outline,
    textAlign: 'center',
    opacity: 0.55,
  },
  pill: {
    marginTop: 10,
    paddingHorizontal: 22,
    paddingVertical: 8,
    borderRadius: 999,
    backgroundColor: colors.pink,
    borderWidth: 3,
    borderColor: colors.white,
    shadowColor: colors.pinkDark,
    shadowOpacity: 0.5,
    shadowRadius: 0,
    shadowOffset: { width: 0, height: 4 },
    elevation: 5,
  },
  subtitle: { fontSize: 24, fontWeight: '900', color: colors.white, letterSpacing: 1 },
  dots: { flexDirection: 'row', gap: 10, marginTop: 34 },
  dot: { width: 14, height: 14, borderRadius: 7, borderWidth: 2, borderColor: colors.white },
});
