import { beforeEach, describe, expect, it, vi } from 'vitest';
import { dismiss, initInstallPrompt, isReady, resetForTesting } from './install-prompt.store';

function fireBeforeInstallPrompt(): void {
  window.dispatchEvent(
    Object.assign(new Event('beforeinstallprompt'), {
      prompt: vi.fn(),
      userChoice: Promise.resolve({ outcome: 'accepted' }),
    })
  );
}

describe('install-prompt store', () => {
  beforeEach(() => {
    localStorage.clear();
    resetForTesting();
  });

  it('isReady is false on init', () => {
    expect(isReady()).toBe(false);
  });

  it('isReady becomes true when beforeinstallprompt fires and not dismissed', () => {
    initInstallPrompt();
    fireBeforeInstallPrompt();
    expect(isReady()).toBe(true);
  });

  it('isReady stays false if localStorage has pwa-dismissed=true when event fires', () => {
    localStorage.setItem('pwa-dismissed', 'true');
    initInstallPrompt();
    fireBeforeInstallPrompt();
    expect(isReady()).toBe(false);
  });

  it('dismiss() sets localStorage[pwa-dismissed] to true and sets isReady to false', () => {
    initInstallPrompt();
    fireBeforeInstallPrompt();
    expect(isReady()).toBe(true);
    dismiss();
    expect(localStorage.getItem('pwa-dismissed')).toBe('true');
    expect(isReady()).toBe(false);
  });
});
