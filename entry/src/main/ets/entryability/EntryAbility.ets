import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { MoodService } from '../service/MoodService';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    MoodService.initDatabase(this.context).catch((err: Error) => {
      console.error('init database failed: ' + JSON.stringify(err));
    });
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/CalendarPage', (err: BusinessError) => {
      if (err.code) {
        console.error('loadContent failed: ' + JSON.stringify(err));
      }
    });
  }
}
