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
  @State monthCounts: number[] = [0, 0, 0, 0];  // 各情绪天数（按日去重）
  @State recordCounts: number[] = [0, 0, 0, 0]; // 各情绪手账条数
  @State totalDays: number = 0;
  @State totalRecords: number = 0;
  @State dominantMood: string = '';
  @State dominantPercent: number = 0;
  @State tipText: string = '';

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

    // 各情绪手账条数
    const counts: number[] = [0, 0, 0, 0];
    monthList.forEach((item: MoodRecord) => {
      const idx = MOOD_KEYS.indexOf(item.moodType);
      if (idx >= 0) {
        counts[idx] += 1;
      }
    });
    this.recordCounts = counts;

    // 有记录的天数（按日期去重）
    const dates: string[] = [];
    monthList.forEach((item: MoodRecord) => {
      if (dates.indexOf(item.dateStr) < 0) {
        dates.push(item.dateStr);
      }
    });
    this.totalDays = dates.length;

    // 判断主要情绪并给出激励语
    this.calcDominant(counts, monthList.length);
  }

  private calcDominant(counts: number[], total: number): void {
    if (total <= 0) {
      this.dominantMood = '';
      this.dominantPercent = 0;
      this.tipText = '';
      return;
    }
    let maxIdx = 0;
    for (let i = 1; i < counts.length; i++) {
      if (counts[i] > counts[maxIdx]) {
        maxIdx = i;
      }
    }
    const mood = MOOD_KEYS[maxIdx];
    this.dominantMood = mood;
    this.dominantPercent = Math.round(counts[maxIdx] / total * 100);
    this.tipText = this.getTip(mood);
  }

  private getTip(mood: string): string {
    switch (mood) {
      case 'happy':
        return '这个月你的主旋律是开心！把这份好心情延续下去，多和身边的人分享快乐。';
      case 'calm':
        return '这个月你的主旋律是平静。内心安稳是难得的力量，保持节奏，踏实走好每一步。';
      case 'anxious':
        return '这个月焦虑出现得有点多，辛苦啦。试着把担心的事写下来、拆小再一步步解决，你已经很努力了，一切都会慢慢变好的。';
      case 'tired':
        return '这个月你有点累了。记得给自己留点休息时间，好好睡一觉、放松一下，休息好了才能走得更远。';
      default:
        return '';
    }
  }

  private percent(index: number): number {
    if (this.totalRecords <= 0) {
      return 0;
    }
    return Math.round(this.recordCounts[index] / this.totalRecords * 100);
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
          // 主要情绪 + 激励语卡片
          Column() {
            Text('本月主要情绪').fontSize(14).fontColor('#666666').width('100%')
            Row() {
              Circle({ width: 14, height: 14 }).fill(getMoodColor(this.dominantMood))
              Text(getMoodLabel(this.dominantMood))
                .fontSize(22).fontWeight(FontWeight.Bold).margin({ left: 8 })
              Text(`占 ${this.dominantPercent}%`)
                .fontSize(14).fontColor('#666666').margin({ left: 8 })
            }
            .width('100%').margin({ top: 8 })

            Text(this.tipText)
              .fontSize(14).fontColor('#444444').lineHeight(22)
              .width('100%').margin({ top: 10 })
          }
          .width('92%').padding(14).borderRadius(12)
          .backgroundColor('#FFFDF5')
          .border({ width: 1, color: '#F0E6C8' })
          .margin({ bottom: 14 })

          Text('各情绪占比（按手账条数，同一天同一种情绪天数去重）')
            .fontSize(13).fontColor('#666666')
            .width('92%').margin({ bottom: 6 })

          ForEach(MOOD_KEYS, (key: string, index: number) => {
            Column() {
              Row() {
                Circle({ width: 12, height: 12 }).fill(getMoodColor(key))
                Text(getMoodLabel(key)).fontSize(15).margin({ left: 8 })
                Text(`${this.percent(index)}%`)
                  .fontSize(15).fontWeight(FontWeight.Medium)
                  .layoutWeight(1).textAlign(TextAlign.End)
              }
              .width('100%')

              Row() {
                Row() {}
                .width(`${this.percent(index)}%`)
                .height(10)
                .backgroundColor(getMoodColor(key))
                .borderRadius(5)
              }
              .width('100%').height(10).borderRadius(5)
              .backgroundColor('#F2F3F5').margin({ top: 8 })

              Text(`${this.monthCounts[index]} 天 · ${this.recordCounts[index]} 条`)
                .fontSize(12).fontColor('#888888')
                .width('100%').margin({ top: 6 })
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
