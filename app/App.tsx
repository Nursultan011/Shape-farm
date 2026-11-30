/**
 * Shape Farm: Match Party — match-3 по уровням на Godot внутри React Native.
 * Вся игра и весь UI живут в ../godot, здесь — тонкая оболочка (заставка, хаптика).
 */

import React from 'react';
import { StatusBar } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { GodotProvider } from 'react-native-godot';
import { GameScreen } from './src/GameScreen';

function App() {
  return (
    <GodotProvider>
      <SafeAreaProvider>
        <StatusBar barStyle="light-content" translucent backgroundColor="transparent" />
        <GameScreen />
      </SafeAreaProvider>
    </GodotProvider>
  );
}

export default App;
