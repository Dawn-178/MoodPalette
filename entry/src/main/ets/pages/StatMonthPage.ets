import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, MOOD_KEYS, getMoodColor, getMoodLabel } from '../model/MoodEntity';

class MonthStatParams {
  year: number;
  month: number;
  constructor(year: number, month: number) {
    this.year = year;
    this.month = month;
  }
}

@Entry
@Component
struct StatMonthPage {
  @State year: number = new Date().getFullYear();
  @State month: number = new Date().getMonth() + 1;
  @State monthCounts: number[] = [0, 0, 0, 0];
  @State totalDays: number = 0;
  @State totalRecords: number = 0;

  aboutToAppear(): void {
    const raw = router.getParams() as MonthStatParams;
    if (raw !== undefined && raw !== null) {
      if (raw.year !== undefined && raw.year > 0) {
        this.year = raw.year;
      }
      if (raw.month !== undefined && raw.month > 0) {
        this.month = raw.month;
      }
    }
    this.loadData();
  }

  private pad(n: number): string {
    return n < 10 ? '0' + n : '' + n;
  }

  private async loadData(): Promise<void> {
    await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
    const dayCount = new Date(this.year, this.month, 0).getDate();
    const start = `${this.year}-${this.pad(this.month)}-01`;
    const end = `${this.year}-${this.pad(this.month)}-${this.pad(dayCount)}`;
    const monthList = await MoodService.getMonthMood(start, end);
    this.totalRecords = monthList.length;
    this.monthCounts = MoodService.calcMoodCount(monthList);
    // 统计“有记录的天数”（按日期去重）
    const dates: string[] = [];
    monthList.forEach((item: MoodRecord) => {
      if (dates.indexOf(item.dateStr) < 0) {
        dates.push(item.dateStr);
      }
    });
    this.totalDays = dates.length;
  }

  private maxCount(): number {
    let max = 0;
    this.monthCounts.forEach((n: number) => {
      if (n > max) {
        max = n;
      }
    });
    return max;
  }

  private barWidth(index: number): number {
    const max = this.maxCount();
    if (max <= 0) {
      return 0;
    }
    return Math.round(this.monthCounts[index] / max * 100);
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Button('返回日历').onClick(() => { router.back(); })
          Text(`${this.year}年${this.month}月 情绪统计`)
            .fontSize(18).fontWeight(FontWeight.Medium)
            .layoutWeight(1).textAlign(TextAlign.Center).margin({ left: 8 })
        }
        .width('92%').margin({ top: 10, bottom: 12 })

        // 概览卡片
        Row() {
          Column() {
            Text(`${this.totalRecords}`)
              .fontSize(24).fontWeight(FontWeight.Bold).fontColor('#1E88E5')
            Text('条手账').fontSize(13).fontColor('#666666').margin({ top: 4 })
          }
          .layoutWeight(1)

          Divider().vertical(true).height(36).color('#E0E0E0')

          Column() {
            Text(`${this.totalDays}`)
              .fontSize(24).fontWeight(FontWeight.Bold).fontColor('#43A047')
            Text('天有记录').fontSize(13).fontColor('#666666').margin({ top: 4 })
          }
          .layoutWeight(1)
        }
        .width('92%').padding(14).borderRadius(12)
        .backgroundColor('#F7F9FC').margin({ bottom: 14 })

        if (this.totalRecords === 0) {
          Text('本月暂无手账记录').fontColor('#888888').margin(20)
        } else {
          Text('各情绪天数（同一天同一种情绪只计 1 天）')
            .fontSize(14).fontColor('#666666')
            .width('92%').margin({ bottom: 6 })

          ForEach(MOOD_KEYS, (key: string, index: number) => {
            Column() {
              Row() {
                Circle({ width: 12, height: 12 }).fill(getMoodColor(key))
                Text(getMoodLabel(key)).fontSize(15).margin({ left: 8 })
                Text(`${this.monthCounts[index]} 天`)
                  .fontSize(15).fontWeight(FontWeight.Medium)
                  .layoutWeight(1).textAlign(TextAlign.End)
              }
              .width('100%')

              Row() {
                Row() {}
                .width(`${this.barWidth(index)}%`)
                .height(10)
                .backgroundColor(getMoodColor(key))
                .borderRadius(5)
              }
              .width('100%').height(10).borderRadius(5)
              .backgroundColor('#F2F3F5').margin({ top: 8 })
            }
            .width('92%').padding(12).borderRadius(10)
            .backgroundColor('#FFFFFF').margin({ bottom: 10 })
            .border({ width: 1, color: '#EEEEEE' })
          })
        }
      }
      .width('100%').padding({ bottom: 20 })
    }
    .width('100%').height('100%')
    .backgroundColor('#F5F6F8')
  }
}
