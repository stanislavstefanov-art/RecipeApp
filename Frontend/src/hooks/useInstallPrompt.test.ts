import { renderHook, act } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { useInstallPrompt } from './useInstallPrompt';

function makeInstallEvent(): Event & { prompt: () => Promise<void>; userChoice: Promise<{ outcome: string }> } {
  const event = new Event('beforeinstallprompt') as Event & {
    prompt: () => Promise<void>;
    userChoice: Promise<{ outcome: string }>;
  };
  event.prompt = vi.fn().mockResolvedValue(undefined);
  event.userChoice = Promise.resolve({ outcome: 'accepted' });
  return event;
}

describe('useInstallPrompt', () => {
  beforeEach(() => {
    localStorage.clear();
  });

  afterEach(() => {
    localStorage.clear();
  });

  it('is not ready before the beforeinstallprompt event fires', () => {
    const { result } = renderHook(() => useInstallPrompt());
    expect(result.current.isReady).toBe(false);
  });

  it('becomes ready when beforeinstallprompt fires', () => {
    const { result } = renderHook(() => useInstallPrompt());

    act(() => {
      window.dispatchEvent(makeInstallEvent());
    });

    expect(result.current.isReady).toBe(true);
  });

  it('stays not-ready if already dismissed', () => {
    localStorage.setItem('pwa-dismissed', 'true');
    const { result } = renderHook(() => useInstallPrompt());

    act(() => {
      window.dispatchEvent(makeInstallEvent());
    });

    expect(result.current.isReady).toBe(false);
  });

  it('dismiss() persists to localStorage and sets isReady to false', () => {
    const { result } = renderHook(() => useInstallPrompt());

    act(() => {
      window.dispatchEvent(makeInstallEvent());
    });

    expect(result.current.isReady).toBe(true);

    act(() => {
      result.current.dismiss();
    });

    expect(localStorage.getItem('pwa-dismissed')).toBe('true');
    expect(result.current.isReady).toBe(false);
  });
});
