import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { MoodService } from '../service/MoodService';
import {
  MoodRecord, MOOD_KEYS, getMoodLabel, getMoodColor, splitImages, joinImages
} from '../model/MoodEntity';
import { PermissionUtil } from '../utils/PermissionUtil';
import { StreakUtil } from '../utils/StreakUtil';

const MAX_IMAGES: number = 3;

class EditParams {
  dateStr: string;
  id: number;
  moodType: string;
  content: string;
  imageUri: string;

  constructor(dateStr: string, id: number = 0, moodType: string = '',
    content: string = '', imageUri: string = '') {
    this.dateStr = dateStr;
    this.id = id;
    this.moodType = moodType;
    this.content = content;
    this.imageUri = imageUri;
  }
}

@Entry
@Component
struct EditMoodPage {
  @State dateStr: string = '';
  @State recordId: number = 0;
  @State selectMood: string = 'happy';
  @State originalMood: string = 'happy';  // 编辑时锁定使用的原心情
  @State content: string = '';
  @State imageList: string[] = [];        // 已选图片，最多 MAX_IMAGES 张
  @State imageTick: number = 0;           // 图片列表每次变化自增，用于强制刷新缩略图

  aboutToAppear(): void {
    const raw = router.getParams() as EditParams;
    if (raw !== undefined && raw !== null) {
      if (raw.dateStr !== undefined && raw.dateStr.length > 0) {
        this.dateStr = raw.dateStr;
      }
      if (raw.id !== undefined && raw.id > 0) {
        this.recordId = raw.id;
        if (raw.moodType !== undefined && raw.moodType.length > 0) {
          this.selectMood = raw.moodType;
          this.originalMood = raw.moodType;
        }
        if (raw.content !== undefined) {
          this.content = raw.content;
        }
        if (raw.imageUri !== undefined) {
          this.imageList = splitImages(raw.imageUri);
          this.imageTick += 1;
        }
      }
    }
    if (this.dateStr.length === 0) {
      const today = new Date();
      const m = today.getMonth() + 1;
      const d = today.getDate();
      this.dateStr = `${today.getFullYear()}-${m < 10 ? '0' + m : m}-${d < 10 ? '0' + d : d}`;
    }
  }

  // 是否为今天：今天新增叫「新增」，往日新增叫「补记」
  private isTodayDate(): boolean {
    const today = new Date();
    const m = today.getMonth() + 1;
    const d = today.getDate();
    return this.dateStr === `${today.getFullYear()}-${m < 10 ? '0' + m : m}-${d < 10 ? '0' + d : d}`;
  }

  private pageTitle(): string {
    if (this.recordId > 0) {
      return '编辑手账';
    }
    return this.isTodayDate() ? '记录今日心情' : '补记手账';
  }

  // 统一更新图片列表并触发界面刷新
  private applyImageList(next: string[]): void {
    this.imageList = next;
    this.imageTick += 1;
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
      // 最多可选总数固定为 MAX_IMAGES（已选图片占用名额）
      options.maxSelectNumber = MAX_IMAGES;
      // 将已存在的图片作为预选传入：相册中这些照片右上角圆框默认已勾选
      if (this.imageList.length > 0) {
        options.preselectedUris = this.imageList.slice();
      }
      const result = await picker.select(options);
      if (result.photoUris !== undefined && result.photoUris.length > 0) {
        // photoUris 为包含预选图片在内的最终选中列表：取消勾选的旧图会被移除
        const next: string[] = [];
        result.photoUris.forEach((u: string) => {
          if (next.indexOf(u) < 0 && next.length < MAX_IMAGES) {
            next.push(u);
          }
        });
        this.applyImageList(next);
      }
    } catch (err) {
      console.error('select photo failed: ' + JSON.stringify(err));
    }
  }

  private removeImage(index: number): void {
    if (index < 0 || index >= this.imageList.length) {
      return;
    }
    const next: string[] = this.imageList.slice();
    next.splice(index, 1);
    this.applyImageList(next);
  }

  private async saveRecord(): Promise<void> {
    if (this.content.trim().length === 0 && this.imageList.length === 0) {
      promptAction.showToast({ message: '写点内容或选张图片再保存吧' });
      return;
    }
    await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);

    // 编辑已有记录：只更新文字与图片，心情固定为原心情
    if (this.recordId > 0) {
      const record = new MoodRecord(this.recordId, this.dateStr, this.originalMood,
        this.content, joinImages(this.imageList), 0);
      await MoodService.updateMoodRecord(record);
      promptAction.showToast({ message: '修改成功' });
      router.back();
      return;
    }

    // 新增：先看这一天是否已有记录，用于判断是不是“当天首次打卡”
    const existing = await MoodService.getDailyMood(this.dateStr);
    const record = new MoodRecord(0, this.dateStr, this.selectMood,
      this.content, joinImages(this.imageList), new Date().getTime());
    await MoodService.saveMoodRecord(record);

    const today = this.isTodayDate();
    if (existing.length === 0 && today) {
      // 今天首次打卡，给出连续打卡奖励提示
      const allRecords = await MoodService.getAllMoodRecords();
      const dates: string[] = [];
      allRecords.forEach((item: MoodRecord) => {
        dates.push(item.dateStr);
      });
      const info = StreakUtil.calc(dates);
      const badge = StreakUtil.getBadge(info.currentStreak);
      promptAction.showToast({
        message: `打卡成功！已连续 ${info.currentStreak} 天，解锁「${badge.emoji} ${badge.name}」`
      });
    } else if (today) {
      promptAction.showToast({ message: '保存成功' });
    } else {
      promptAction.showToast({ message: '补记成功' });
    }
    router.back();
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Button('返回').onClick(() => { router.back(); })
          Text(this.pageTitle())
            .fontSize(22).fontWeight(FontWeight.Medium)
            .layoutWeight(1).textAlign(TextAlign.Center)
        }
        .width('92%').margin(12)

        Text(`日期：${this.dateStr}`).fontSize(14).fontColor('#666666').width('92%')

        if (this.recordId > 0) {
          // 编辑模式：心情只读展示，不可更改
          Text('心情（编辑时不可修改）')
            .width('92%').fontSize(16).margin({ top: 14, bottom: 6 })

          Row() {
            Circle({ width: 14, height: 14 }).fill(getMoodColor(this.originalMood))
            Text(getMoodLabel(this.originalMood))
              .fontSize(18).fontWeight(FontWeight.Medium).margin({ left: 8 })
            Text('🔒 已锁定')
              .fontSize(12).fontColor('#999999')
              .layoutWeight(1).textAlign(TextAlign.End)
          }
          .width('92%').padding(12).borderRadius(10)
          .backgroundColor('#F5F6F8')
          .border({ width: 1, color: '#E5E7EB' })
        } else {
          // 新增模式：可选 6 种情绪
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
        }

        TextArea({ text: this.content, placeholder: '写下今天的感受...' })
          .onChange((val: string) => { this.content = val; })
          .width('92%').height(120).margin(12)

        Button(`从相册选择图片（${this.imageList.length}/${MAX_IMAGES}）`)
          .width('92%')
          .onClick(() => { this.selectPhoto(); })

        if (this.imageList.length > 0) {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
            ForEach(this.imageList, (uri: string, index: number) => {
              Stack({ alignContent: Alignment.TopEnd }) {
                Image(uri)
                  .width(96).height(96)
                  .objectFit(ImageFit.Cover)
                  .borderRadius(8)
                Button('×')
                  .fontSize(12).fontColor('#FFFFFF')
                  .width(22).height(22)
                  .padding(0).borderRadius(11)
                  .backgroundColor('#CC555555')
                  .margin({ right: 2, top: 2 })
                  .onClick(() => { this.removeImage(index); })
              }
              .width(96).height(96).margin({ right: 8, bottom: 8 })
            }, (uri: string, index: number) => this.imageTick + '_' + index + '_' + uri)
          }
          .width('92%').margin({ top: 12 })

          Text('点右上角 × 可删除该图片')
            .fontSize(12).fontColor('#999999').textAlign(TextAlign.Center)
            .width('92%').margin({ top: 2 })
        }

        Button(this.recordId > 0 ? '保存修改' : '保存手账')
          .width('80%').margin(20)
          .onClick(() => { this.saveRecord(); })
      }
      .width('100%').padding({ bottom: 20 })
    }
    .width('100%').height('100%')
    .backgroundColor('#FFFFFF')
  }
}
