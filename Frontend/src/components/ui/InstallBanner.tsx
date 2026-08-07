import { useTranslation } from 'react-i18next';
import { useInstallPrompt } from '../../hooks/useInstallPrompt';

export function InstallBanner() {
  const { isReady, install, dismiss } = useInstallPrompt();
  const { t } = useTranslation();

  if (!isReady) return null;

  return (
    <div className="fixed bottom-0 left-0 right-0 bg-blue-600 text-white px-4 py-3 flex items-center justify-between shadow-lg z-50">
      <span className="text-sm">{t('common.installBanner.message')}</span>
      <div className="flex gap-2">
        <button
          type="button"
          onClick={install}
          className="rounded bg-white px-3 py-1 text-sm font-medium text-blue-600 hover:bg-blue-50"
        >
          {t('common.installBanner.install')}
        </button>
        <button
          type="button"
          onClick={dismiss}
          className="rounded border border-white px-3 py-1 text-sm font-medium text-white hover:bg-blue-700"
        >
          {t('common.installBanner.dismiss')}
        </button>
      </div>
    </div>
  );
}
