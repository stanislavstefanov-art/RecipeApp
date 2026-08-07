import { ChangeDetectionStrategy, Component } from '@angular/core';
import { TranslateModule } from '@ngx-translate/core';

import { isReady, install, dismiss } from '../../../core/install-prompt.store';

@Component({
  selector: 'app-install-banner',
  standalone: true,
  imports: [TranslateModule],
  templateUrl: './install-banner.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class InstallBanner {
  protected readonly isReady = isReady;

  protected onInstall(): void {
    void install();
  }

  protected onDismiss(): void {
    dismiss();
  }
}
