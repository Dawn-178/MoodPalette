import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, getMoodColor } from '../model/MoodEntity';

const WEEK_TITLES: string[] = ['日', '一', '二', '三', '四', '五', '六'];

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

// 日历格子：day=0 表示月初/月末的空白占位格
class CalendarCell {
  day: number;
  dateStr: string;
  isToday: boolean;

  constructor(day: number, dateStr: string, isToday: boolean) {
    this.day = day;
    this.dateStr = dateStr;
    this.isToday = isToday;
  }
}

@Entry
@Component
struct CalendarPage {
  @State currentYear: number = new Date().getFullYear();
  @State currentMonth: number = new Date().getMonth() + 1;
  @State monthTitle: string = '';
  @State cellList: CalendarCell[] = [];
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

  // 按真实日历生成格子：月初按星期几补空位，月末补到整周
  private buildCells(): void {
    const year = this.currentYear;
    const month = this.currentMonth;
    const firstWeekday = new Date(year, month - 1, 1).getDay(); // 0=周日
    const dayCount = new Date(year, month, 0).getDate();         // 当月真实天数（含闰年）
    const today = new Date();
    const todayStr = this.formatDate(today.getFullYear(), today.getMonth() + 1, today.getDate());
    const cells: CalendarCell[] = [];
    for (let i = 0; i < firstWeekday; i++) {
      cells.push(new CalendarCell(0, 'blank-' + cells.length, false));
    }
    for (let d = 1; d <= dayCount; d++) {
      const dateStr = this.formatDate(year, month, d);
      cells.push(new CalendarCell(d, dateStr, dateStr === todayStr));
    }
    while (cells.length % 7 !== 0) {
      cells.push(new CalendarCell(0, 'blank-' + cells.length, false));
    }
    this.cellList = cells;
  }

  private async refreshMonth(): Promise<void> {
    this.monthTitle = `${this.currentYear}年${this.currentMonth}月`;
    this.buildCells();
    await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
    const count = new Date(this.currentYear, this.currentMonth, 0).getDate();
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

  private goToday(): void {
    const today = new Date();
    this.currentYear = today.getFullYear();
    this.currentMonth = today.getMonth() + 1;
    this.refreshMonth();
  }

  private findRecord(dateStr: string): MoodRecord | undefined {
    return this.moodList.find((item: MoodRecord) => item.dateStr === dateStr);
  }

  private cellColor(cell: CalendarCell): string {
    const record = this.findRecord(cell.dateStr);
    return record === undefined ? '#F2F3F5' : getMoodColor(record.moodType);
  }

  private goDetail(dateStr: string): void {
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
      .width('92%').margin({ top: 12, bottom: 6 })

      Row() {
        Button('回到今天')
          .fontSize(13).height(30)
          .backgroundColor('#EEF3F8')
          .fontColor('#1E88E5')
          .onClick(() => { this.goToday(); })
      }
      .width('92%').justifyContent(FlexAlign.End).margin({ bottom: 6 })

      Row() {
        ForEach(WEEK_TITLES, (title: string) => {
          Text(title)
            .fontSize(13).fontColor('#888888')
            .textAlign(TextAlign.Center).layoutWeight(1)
        })
      }
      .width('94%').margin({ bottom: 4 })

      Grid() {
        ForEach(this.cellList, (cell: CalendarCell) => {
          GridItem() {
            Column() {
              if (cell.day > 0) {
                Text(cell.day.toString())
                  .fontSize(15)
                  .fontWeight(cell.isToday ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(cell.isToday ? '#1E88E5' : '#333333')
                if (this.findRecord(cell.dateStr) !== undefined) {
                  Circle({ width: 6, height: 6 }).fill('#FFFFFF').margin({ top: 3 })
                }
              }
            }
            .width('100%').height(56)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(cell.day > 0 ? this.cellColor(cell) : '#00000000')
            .borderRadius(8)
            .border({ width: cell.isToday ? 2 : 0, color: '#1E88E5' })
            .onClick(() => {
              if (cell.day > 0) {
                this.goDetail(cell.dateStr);
              }
            })
          }
        }, (cell: CalendarCell) => cell.dateStr)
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
