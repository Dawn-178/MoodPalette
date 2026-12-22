import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, getMoodColor } from '../model/MoodEntity';

class DetailParams {
  selectDate: string;
  constructor(selectDate: string) {
    this.selectDate = selectDate;
  }
}

class EditParams {
  dateStr: string;
  constructor(dateStr: string) {
    this.dateStr = dateStr;
  }
}

@Entry
@Component
struct CalendarPage {
  @State currentYear: number = new Date().getFullYear();
  @State currentMonth: number = new Date().getMonth() + 1;
  @State monthTitle: string = '';
  @State dayList: number[] = [];
  @State moodList: MoodRecord[] = [];

  onPageShow(): void {
    this.refreshMonth();
  }

  private pad(n: number): string {
    return n < 10 ? '0' + n : '' + n;
  }

  private formatDate(year: number, month: number, day: number): string {
    return `${year}-${this.pad(month)}-${this.pad(day)}`;
  }

  private async refreshMonth(): Promise<void> {
    this.monthTitle = `${this.currentYear}年${this.currentMonth}月`;
    const count = new Date(this.currentYear, this.currentMonth, 0).getDate();
    const arr: number[] = [];
    for (let i = 1; i <= count; i++) {
      arr.push(i);
    }
    this.dayList = arr;
    await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
    const start = this.formatDate(this.currentYear, this.currentMonth, 1);
    const end = this.formatDate(this.currentYear, this.currentMonth, count);
    this.moodList = await MoodService.getMonthMood(start, end);
  }

  private changeMonth(delta: number): void {
    let year = this.currentYear;
    let month = this.currentMonth + delta;
    if (month < 1) { month = 12; year -= 1; }
    if (month > 12) { month = 1; year += 1; }
    this.currentYear = year;
    this.currentMonth = month;
    this.refreshMonth();
  }

  private findRecord(day: number): MoodRecord | undefined {
    const dateStr = this.formatDate(this.currentYear, this.currentMonth, day);
    return this.moodList.find((item: MoodRecord) => item.dateStr === dateStr);
  }

  private cellColor(day: number): string {
    const record = this.findRecord(day);
    return record === undefined ? '#F2F3F5' : getMoodColor(record.moodType);
  }

  private goDetail(day: number): void {
    const dateStr = this.formatDate(this.currentYear, this.currentMonth, day);
    router.pushUrl({ url: 'pages/StatDetailPage', params: new DetailParams(dateStr) });
  }

  private goEditToday(): void {
    const today = new Date();
    const dateStr = this.formatDate(today.getFullYear(), today.getMonth() + 1, today.getDate());
    router.pushUrl({ url: 'pages/EditMoodPage', params: new EditParams(dateStr) });
  }

  build() {
    Column() {
      Row() {
        Button('<').onClick(() => { this.changeMonth(-1); })
        Text(this.monthTitle)
          .fontSize(20).fontWeight(FontWeight.Medium)
          .layoutWeight(1).textAlign(TextAlign.Center)
        Button('>').onClick(() => { this.changeMonth(1); })
      }
      .width('92%').margin({ top: 12, bottom: 8 })

      Grid() {
        ForEach(this.dayList, (day: number) => {
          GridItem() {
            Column() {
              Text(day.toString()).fontSize(15).fontColor('#333333')
              if (this.findRecord(day) !== undefined) {
                Circle({ width: 6, height: 6 }).fill('#FFFFFF').margin({ top: 3 })
              }
            }
            .width('100%').height(58)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.cellColor(day))
            .borderRadius(8)
            .onClick(() => { this.goDetail(day); })
          }
        })
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .columnsGap(4).rowsGap(4)
      .width('94%').layoutWeight(1)

      Button('＋ 新增今日手账')
        .width('80%').margin(16)
        .onClick(() => { this.goEditToday(); })
    }
    .width('100%').height('100%')
    .backgroundColor('#FFFFFF')
  }
}
