import React, { useCallback, useEffect, useRef, useState } from 'react';
import { AppState, Linking, StyleSheet, Vibration, View } from 'react-native';
import { GodotView, GodotViewRef } from 'react-native-godot';
import { GodotMessage, Profile, EMPTY_PROFILE, RnMessage, isAllowedUrl, isGodotMessage, profileFrom } from './bridge';
import { createHapticGate, hapticPatternFor } from './haptics';
import { Splash } from './components/Splash';
import { colors } from './theme';

// .pck собирается из ../godot скриптом `npm run pck` (scripts/gen-pck.sh).
const GAME_PCK = require('../assets/game.pck');
const MAIN_SCENE = 'res://scenes/main.tscn';

/** Если "ready" так и не пришёл (старый .pck, сбой моста) — не держим заставку вечно. */
const SPLASH_FAILSAFE_MS = 15_000;

/**
 * Экран игры: Godot рисует всё (карту, уровни, поле, попапы) на весь экран.
 * React Native — тонкая оболочка: заставка до "ready", хаптика по событиям, AppState.
 */
export function GameScreen() {
  const godot = useRef<GodotViewRef>(null);
  const [ready, setReady] = useState(false);
  const [splashDone, setSplashDone] = useState(false);
  const profile = useRef<Profile>(EMPTY_PROFILE);
  const hapticGate = useRef(createHapticGate()).current;

  const send = useCallback((msg: RnMessage) => {
    godot.current?.emitMessage(msg);
  }, []);

  const onMessage = useCallback(
    (_instance: unknown, raw: unknown) => {
      if (!isGodotMessage(raw)) return;
      const msg: GodotMessage = raw;

      if (msg.type === 'ready' || msg.type === 'state') {
        profile.current = profileFrom(msg);
        // "state" в ответ на get_state тоже значит, что игра живая ("ready" мог уйти раньше подписки).
        setReady(true);
        return;
      }

      if (msg.type === 'open_url') {
        if (isAllowedUrl(msg.url)) Linking.openURL(msg.url).catch(() => {});
        return;
      }

      const pattern = hapticPatternFor(msg);
      if (pattern && hapticGate(pattern, Date.now())) {
        Vibration.vibrate(pattern);
      }
    },
    [hapticGate],
  );

  useEffect(() => {
    GodotView.startDrawing();
    return () => {
      Vibration.cancel();
      GodotView.stopDrawing();
    };
  }, []);

  // Вернулись в приложение — просим свежий профиль (ежедневная награда и т.п. считаются в Godot).
  useEffect(() => {
    const sub = AppState.addEventListener('change', next => {
      if (next === 'active') send({ type: 'get_state' });
      else Vibration.cancel();
    });
    return () => sub.remove();
  }, [send]);

  useEffect(() => {
    if (ready) return;
    const timer = setTimeout(() => setReady(true), SPLASH_FAILSAFE_MS);
    return () => clearTimeout(timer);
  }, [ready]);

  const onSplashHidden = useCallback(() => setSplashDone(true), []);

  return (
    <View style={styles.root}>
      <GodotView
        ref={godot}
        style={styles.godot}
        source={GAME_PCK}
        scene={MAIN_SCENE}
        onMessage={onMessage}
        onReady={() => send({ type: 'get_state' })}
      />
      {!splashDone && <Splash hidden={ready} onHidden={onSplashHidden} />}
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: colors.bg },
  godot: { flex: 1 },
});
