import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x9527, 'ZhiYu', '%{public}s', 'EntryAbility onCreate');
  }

  onDestroy(): void {
    hilog.info(0x9527, 'ZhiYu', '%{public}s', 'EntryAbility onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(0x9527, 'ZhiYu', 'loadContent failed: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(0x9527, 'ZhiYu', '%{public}s', 'UI 加载完成');
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(0x9527, 'ZhiYu', '%{public}s', 'EntryAbility onWindowStageDestroy');
  }

  onForeground(): void {
  }

  onBackground(): void {
  }
}
