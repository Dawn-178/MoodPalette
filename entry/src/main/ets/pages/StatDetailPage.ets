import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, MOOD_KEYS, getMoodColor, getMoodLabel } from '../model/MoodEntity';

class DetailParams {
  selectDate: string;
  constructor(selectDate: string) {
    this.selectDate = selectDate;
  }
}

@Entry
@Component
struct StatDetailPage {
  @State selectDate: string = '';
  @State dayRecords: MoodRecord[] = [];
  @State monthCounts: number[] = [0, 0, 0, 0];
  @State monthLabel: string = '';

  aboutToAppear(): void {
    const raw = router.getParams() as DetailParams;
    if (raw !== undefined && raw !== null) {
      if (raw.selectDate !== undefined && raw.selectDate.length > 0) {
        this.selectDate = raw.selectDate;
      }
    }
    this.loadData();
  }

  private async loadData(): Promise<void> {
    if (this.selectDate.length === 0) {
      return;
    }
    await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
    this.dayRecords = await MoodService.getDailyMood(this.selectDate);
    const parts = this.selectDate.split('-');
    const year = Number(parts[0]);
    const month = Number(parts[1]);
    const count = new Date(year, month, 0).getDate();
    const m = month < 10 ? '0' + month : '' + month;
    const d = count < 10 ? '0' + count : '' + count;
    this.monthLabel = `${year}年${month}月`;
    const monthList = await MoodService.getMonthMood(`${year}-${m}-01`, `${year}-${m}-${d}`);
    this.monthCounts = MoodService.calcMoodCount(monthList);
  }

  private async deleteItem(id: number): Promise<void> {
    await MoodService.removeRecord(id);
    promptAction.showToast({ message: '删除成功' });
    await this.loadData();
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

        Text('当日记录')
          .fontSize(16).fontWeight(FontWeight.Medium)
          .width('92%').margin({ top: 8 })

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
              Button('删除本条记录').fontSize(12)
                .backgroundColor('#E57373')
                .onClick(() => { this.deleteItem(item.id); })
            }
            .width('92%').padding(12).borderRadius(10).margin({ bottom: 10 })
            .backgroundColor(getMoodColor(item.moodType))
          }, (item: MoodRecord) => item.id.toString())
        }

        Divider().margin(16)

        Text(`本月情绪统计（${this.monthLabel}）`)
          .fontSize(18).fontWeight(FontWeight.Medium)
          .width('92%')
        ForEach(MOOD_KEYS, (key: string, index: number) => {
          Row() {
            Text(getMoodLabel(key)).width(90)
            Text(`${this.monthCounts[index]} 天`)
          }
          .width('92%').height(32)
        })
      }
      .width('100%').padding({ bottom: 20 })
    }
    .width('100%').height('100%')
    .backgroundColor('#FFFFFF')
  }
}
