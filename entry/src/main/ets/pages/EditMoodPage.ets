import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, MOOD_KEYS, getMoodLabel } from '../model/MoodEntity';
import { PermissionUtil } from '../utils/PermissionUtil';

class EditParams {
  dateStr: string;
  constructor(dateStr: string) {
    this.dateStr = dateStr;
  }
}

@Entry
@Component
struct EditMoodPage {
  @State dateStr: string = '';
  @State selectMood: string = 'happy';
  @State content: string = '';
  @State imageUri: string = '';

  aboutToAppear(): void {
    const raw = router.getParams() as EditParams;
    if (raw !== undefined && raw !== null) {
      if (raw.dateStr !== undefined && raw.dateStr.length > 0) {
        this.dateStr = raw.dateStr;
      }
    }
    if (this.dateStr.length === 0) {
      const today = new Date();
      const m = today.getMonth() + 1;
      const d = today.getDate();
      this.dateStr = `${today.getFullYear()}-${m < 10 ? '0' + m : m}-${d < 10 ? '0' + d : d}`;
    }
  }

  private async selectPhoto(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const granted = await PermissionUtil.requestPhotoPermission(context);
    if (!granted) {
      promptAction.showToast({ message: '相册权限被拒绝，无法选择图片' });
      return;
    }
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = 1;
      const result = await picker.select(options);
      if (result.photoUris.length > 0) {
        this.imageUri = result.photoUris[0];
      }
    } catch (err) {
      console.error('select photo failed: ' + JSON.stringify(err));
    }
  }

  private async saveRecord(): Promise<void> {
    if (this.content.trim().length === 0 && this.imageUri.length === 0) {
      promptAction.showToast({ message: '写点内容或选张图片再保存吧' });
      return;
    }
    await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
    const record = new MoodRecord(0, this.dateStr, this.selectMood,
      this.content, this.imageUri, new Date().getTime());
    await MoodService.saveMoodRecord(record);
    promptAction.showToast({ message: '保存成功' });
    router.back();
  }

  build() {
    Column() {
      Row() {
        Button('返回').onClick(() => { router.back(); })
        Text('记录今日心情')
          .fontSize(22).fontWeight(FontWeight.Medium)
          .layoutWeight(1).textAlign(TextAlign.Center)
      }
      .width('92%').margin(12)

      Text(`日期：${this.dateStr}`).fontSize(14).fontColor('#666666').width('92%')

      Text('选择情绪').width('92%').fontSize(16).margin({ top: 14, bottom: 6 })
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(MOOD_KEYS, (key: string) => {
          Button(getMoodLabel(key))
            .backgroundColor(this.selectMood === key ? '#42A5F5' : '#CCCCCC')
            .margin({ right: 8, bottom: 8 })
            .onClick(() => { this.selectMood = key; })
        })
      }
      .width('92%')

      TextArea({ text: this.content, placeholder: '写下今天的感受...' })
        .onChange((val: string) => { this.content = val; })
        .width('92%').height(120).margin(12)

      Button('从相册选择图片')
        .width('92%')
        .onClick(() => { this.selectPhoto(); })
      if (this.imageUri.length > 0) {
        Image(this.imageUri).width(120).height(120).objectFit(ImageFit.Cover).margin(10)
      }

      Button('保存手账')
        .width('80%').margin(20)
        .onClick(() => { this.saveRecord(); })
    }
    .width('100%').height('100%')
  }
}
