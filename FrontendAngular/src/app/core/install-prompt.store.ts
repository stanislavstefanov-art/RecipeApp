import { signal } from '@angular/core';

interface BeforeInstallPromptEvent extends Event {
  prompt(): Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>;
}

let _promptEvent: BeforeInstallPromptEvent | null = null;
let _listener: ((e: Event) => void) | null = null;

const _isReady = signal(false);
export const isReady = _isReady.asReadonly();

export function initInstallPrompt(): void {
  if (_listener) {
    window.removeEventListener('beforeinstallprompt', _listener);
  }
  _listener = (e: Event) => {
    _promptEvent = e as BeforeInstallPromptEvent;
    if (localStorage.getItem('pwa-dismissed') !== 'true') {
      _isReady.set(true);
    }
  };
  window.addEventListener('beforeinstallprompt', _listener);
}

export async function install(): Promise<void> {
  await _promptEvent?.prompt();
  await _promptEvent?.userChoice;
}

export function dismiss(): void {
  localStorage.setItem('pwa-dismissed', 'true');
  _isReady.set(false);
}

/** @internal — only for use in unit tests */
export function resetForTesting(): void {
  _promptEvent = null;
  if (_listener) {
    window.removeEventListener('beforeinstallprompt', _listener);
    _listener = null;
  }
  _isReady.set(false);
}
