import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';

export class PermissionUtil {
  static async requestPhotoPermission(context: common.UIAbilityContext): Promise<boolean> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permissions: Array<Permissions> = ['ohos.permission.READ_IMAGEVIDEO'];
      const result = await atManager.requestPermissionsFromUser(context, permissions);
      if (result.authResults.length === 0) {
        return false;
      }
      return result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (err) {
      console.error('requestPhotoPermission failed: ' + JSON.stringify(err));
      return false;
    }
  }
}
