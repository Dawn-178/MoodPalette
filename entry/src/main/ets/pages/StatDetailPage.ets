import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, getMoodColor, getMoodLabel } from '../model/MoodEntity';

class DetailParams {
  selectDate: string;
  constructor(selectDate: string) {
    this.selectDate = selectDate;
  }
}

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
struct StatDetailPage {
  @State selectDate: string = '';
  @State dayRecords: MoodRecord[] = [];

  aboutToAppear(): void {
    const raw = router.getParams() as DetailParams;
    if (raw !== undefined && raw !== null) {
      if (raw.selectDate !== undefined && raw.selectDate.length > 0) {
        this.selectDate = raw.selectDate;
      }
    }
  }

  // 每次回到本页都重新加载，编辑/补记后能看到最新内容
  onPageShow(): void {
    this.loadData();
  }

  private todayStr(): string {
    const today = new Date();
    const m = today.getMonth() + 1;
    const d = today.getDate();
    return `${today.getFullYear()}-${m < 10 ? '0' + m : m}-${d < 10 ? '0' + d : d}`;
  }

  private isToday(): boolean {
    return this.selectDate === this.todayStr();
  }

  private async loadData(): Promise<void> {
    if (this.selectDate.length === 0) {
      return;
    }
    await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
    this.dayRecords = await MoodService.getDailyMood(this.selectDate);
  }

  private async deleteItem(id: number): Promise<void> {
    await MoodService.removeRecord(id);
    promptAction.showToast({ message: '删除成功' });
    await this.loadData();
  }

  private goEdit(item: MoodRecord): void {
    router.pushUrl({
      url: 'pages/EditMoodPage',
      params: new EditParams(item.dateStr, item.id, item.moodType, item.content, item.imageUri)
    });
  }

  // 补记：仅今天可操作，进入新增模式的编辑页
  private goAddToday(): void {
    router.pushUrl({
      url: 'pages/EditMoodPage',
      params: new EditParams(this.selectDate)
    });
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Button('返回日历').onClick(() => { router.back(); })
          Text(`【${this.selectDate}】手账详情`)
            .fontSize(18).fontWeight(FontWeight.Medium)
            .layoutWeight(1).margin({ left: 8 })
        }
        .width('92%').margin(10)

        // 只有今天才显示补记按钮
        if (this.isToday()) {
          Button('＋ 补记今日手账')
            .width('92%').margin({ bottom: 8 })
            .onClick(() => { this.goAddToday(); })
        }

        Text('当日记录')
          .fontSize(16).fontWeight(FontWeight.Medium)
          .width('92%').margin({ top: 8, bottom: 6 })

        if (this.dayRecords.length === 0) {
          Text('当日暂无手账记录').fontColor('#888888').margin(16)
        } else {
          ForEach(this.dayRecords, (item: MoodRecord) => {
            Column() {
              Text(getMoodLabel(item.moodType)).fontSize(18)
              if (item.content.length > 0) {
                Text(item.content).fontSize(14).margin(6)
              }
              if (item.imageUri.length > 0) {
                Image(item.imageUri).width(140).height(140)
                  .objectFit(ImageFit.Cover).borderRadius(8).margin(6)
              }
              Row() {
                Button('编辑').fontSize(12)
                  .backgroundColor('#FFFFFF').fontColor('#1E88E5')
                  .margin({ right: 8 })
                  .onClick(() => { this.goEdit(item); })
                Button('删除').fontSize(12)
                  .backgroundColor('#E57373')
                  .onClick(() => { this.deleteItem(item.id); })
              }
            }
            .width('92%').padding(12).borderRadius(10).margin({ bottom: 10 })
            .backgroundColor(getMoodColor(item.moodType))
          }, (item: MoodRecord) => item.id.toString())
        }
      }
      .width('100%').padding({ bottom: 20 })
    }
    .width('100%').height('100%')
    .backgroundColor('#FFFFFF')
  }
}
