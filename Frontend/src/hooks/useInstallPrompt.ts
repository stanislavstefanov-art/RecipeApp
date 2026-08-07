import { useCallback, useEffect, useRef, useState } from 'react';

interface BeforeInstallPromptEvent extends Event {
  prompt(): Promise<void>;
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>;
}

const DISMISSED_KEY = 'pwa-dismissed';

export function useInstallPrompt() {
  const promptEventRef = useRef<BeforeInstallPromptEvent | null>(null);
  const [isReady, setIsReady] = useState(false);

  useEffect(() => {
    const handler = (event: Event) => {
      promptEventRef.current = event as BeforeInstallPromptEvent;
      if (localStorage.getItem(DISMISSED_KEY) !== 'true') {
        setIsReady(true);
      }
    };

    window.addEventListener('beforeinstallprompt', handler);
    return () => {
      window.removeEventListener('beforeinstallprompt', handler);
    };
  }, []);

  const install = useCallback(async () => {
    const event = promptEventRef.current;
    if (!event) return;
    await event.prompt();
    await event.userChoice;
  }, []);

  const dismiss = useCallback(() => {
    localStorage.setItem(DISMISSED_KEY, 'true');
    setIsReady(false);
  }, []);

  return { isReady, install, dismiss };
}
