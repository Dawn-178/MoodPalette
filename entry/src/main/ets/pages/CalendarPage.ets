import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, MOOD_KEYS, getMoodLabel, getMoodColor } from '../model/MoodEntity';
import { StreakUtil } from '../utils/StreakUtil';
import { QuoteUtil } from '../utils/QuoteUtil';
import { QuoteService, QuoteItem } from '../utils/QuoteService';
import { EmptyGuide } from '../components/EmptyGuide';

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

class MonthStatParams {
  year: number;
  month: number;
  constructor(year: number, month: number) {
    this.year = year;
    this.month = month;
  }
}

class CalendarCell {
  day: number;
  dateStr: string;
  isToday: boolean;
  isSelected: boolean;
  isFuture: boolean;   // 晚于今天

  constructor(day: number, dateStr: string, isToday: boolean, isSelected: boolean,
    isFuture: boolean = false) {
    this.day = day;
    this.dateStr = dateStr;
    this.isToday = isToday;
    this.isSelected = isSelected;
    this.isFuture = isFuture;
  }
}

class Point {
  x: number;
  y: number;
  constructor(x: number, y: number) {
    this.x = x;
    this.y = y;
  }
}

// 日历格子背景：1 种整格、2 种左右各半、3 种等面积 Y 形、4 种四宫格、5 种上2下3、6 种六宫格
@Component
struct MoodCellBackground {
  @Prop moods: string[] = [];
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  private fillPolygon(points: Point[], color: string): void {
    if (points.length < 3) {
      return;
    }
    this.ctx.beginPath();
    this.ctx.moveTo(points[0].x, points[0].y);
    for (let i = 1; i < points.length; i++) {
      this.ctx.lineTo(points[i].x, points[i].y);
    }
    this.ctx.closePath();
    this.ctx.fillStyle = color;
    this.ctx.fill();
  }

  private draw(): void {
    const w = this.ctx.width;
    const h = this.ctx.height;
    this.ctx.clearRect(0, 0, w, h);
    const count = this.moods.length;
    if (count === 0) {
      // 无情绪时不填充，保持透明：空格底色由外层 Stack 的 $r('app.color.track_bg') 提供，
      // 这样深浅模式切换时背景会自动跟随，不会出现深色下浅底浅字看不清的问题
      return;
    }
    if (count === 1) {
      this.ctx.fillStyle = getMoodColor(this.moods[0]);
      this.ctx.fillRect(0, 0, w, h);
      return;
    }
    if (count === 2) {
      this.ctx.fillStyle = getMoodColor(this.moods[0]);
      this.ctx.fillRect(0, 0, w / 2, h);
      this.ctx.fillStyle = getMoodColor(this.moods[1]);
      this.ctx.fillRect(w / 2, 0, w / 2, h);
      return;
    }
    if (count === 3) {
      // Y 形斜切等面积：交点位于高度 2/3 处，上/左下/右下各占 1/3
      const mx = w / 2;
      const jy = h * 2 / 3;
      // 上方三角
      this.fillPolygon([
        new Point(0, 0), new Point(w, 0), new Point(mx, jy)
      ], getMoodColor(this.moods[0]));
      // 左下区域
      this.fillPolygon([
        new Point(0, 0), new Point(mx, jy), new Point(mx, h), new Point(0, h)
      ], getMoodColor(this.moods[1]));
      // 右下区域
      this.fillPolygon([
        new Point(w, 0), new Point(mx, jy), new Point(mx, h), new Point(w, h)
      ], getMoodColor(this.moods[2]));
      return;
    }
    if (count === 4) {
      // 2×2 四宫格，固定位置：左上/右上/左下/右下
      const halfW = w / 2;
      const halfH = h / 2;
      this.ctx.fillStyle = getMoodColor(this.moods[0]);
      this.ctx.fillRect(0, 0, halfW, halfH);
      this.ctx.fillStyle = getMoodColor(this.moods[1]);
      this.ctx.fillRect(halfW, 0, halfW, halfH);
      this.ctx.fillStyle = getMoodColor(this.moods[2]);
      this.ctx.fillRect(0, halfH, halfW, halfH);
      this.ctx.fillStyle = getMoodColor(this.moods[3]);
      this.ctx.fillRect(halfW, halfH, halfW, halfH);
      return;
    }
    if (count === 5) {
      // 上排 2 块（高 0.4h）+ 下排 3 块（高 0.6h），每块面积均为 1/5
      const topH = h * 0.4;
      const topW = w / 2;
      const botH = h * 0.6;
      const botW = w / 3;
      this.ctx.fillStyle = getMoodColor(this.moods[0]);
      this.ctx.fillRect(0, 0, topW, topH);
      this.ctx.fillStyle = getMoodColor(this.moods[1]);
      this.ctx.fillRect(topW, 0, topW, topH);
      this.ctx.fillStyle = getMoodColor(this.moods[2]);
      this.ctx.fillRect(0, topH, botW, botH);
      this.ctx.fillStyle = getMoodColor(this.moods[3]);
      this.ctx.fillRect(botW, topH, botW, botH);
      this.ctx.fillStyle = getMoodColor(this.moods[4]);
      this.ctx.fillRect(botW * 2, topH, botW, botH);
      return;
    }
    // 6 种：2 行 × 3 列六宫格，每块 1/6，先上排左→右再下排左→右
    const colW = w / 3;
    const rowH = h / 2;
    for (let i = 0; i < 6; i++) {
      this.ctx.fillStyle = getMoodColor(this.moods[i]);
      this.ctx.fillRect((i % 3) * colW, Math.floor(i / 3) * rowH, colW, rowH);
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%').height('100%')
      .onReady(() => {
        this.draw();
      })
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
  @State selectedDateStr: string = '';
  @State streakDays: number = 0;
  @State longestStreak: number = 0;
  @State totalCheckDays: number = 0;
  @State totalRecords: number = 0;        // 全部历史记录条数，用于判断是否为新用户（空状态）
  @State loaded: boolean = false;         // 首帧数据加载完成前不显示空状态，避免闪现
  @State badgeEmoji: string = '💤';
  @State badgeName: string = '等待第一次打卡';
  @State nextTip: string = '';
  @State quoteText: string = QuoteUtil.getDailyQuote(StreakUtil.formatDate(new Date()));
  @State quoteSource: string = '';        // 远程语录出处，本地语录为空
  private quoteManual: boolean = false;   // 用户在本页点过「换一句」后，不再被远程结果覆盖

  onPageShow(): void {
    // 先展示本地那句保证秒开，再异步尝试远程每日一句，最后刷新日历数据
    const today = this.todayStr();
    this.quoteManual = false;
    this.quoteText = QuoteUtil.getDailyQuote(today);
    this.quoteSource = '';
    this.loadRemoteQuote();
    this.refreshMonth();
  }

  private async loadRemoteQuote(): Promise<void> {
    const dateStr = this.todayStr();
    const item: QuoteItem = await QuoteService.getDaily(dateStr);
    // 请求返回时用户可能已手动换句或跨天，此时不再覆盖当前展示
    if (this.quoteManual || dateStr !== this.todayStr()) {
      return;
    }
    this.quoteText = item.text;
    this.quoteSource = item.from.length > 0 ? '—— ' + item.from : '';
  }

  private pad(n: number): string {
    return n < 10 ? '0' + n : '' + n;
  }

  private formatDate(year: number, month: number, day: number): string {
    return `${year}-${this.pad(month)}-${this.pad(day)}`;
  }

  private todayStr(): string {
    const today = new Date();
    return this.formatDate(today.getFullYear(), today.getMonth() + 1, today.getDate());
  }

  private changeQuote(): void {
    this.quoteManual = true;
    this.quoteSource = '';
    if (QuoteUtil.count() <= 1) {
      this.quoteText = QuoteUtil.getRandomQuote();
      return;
    }
    let next = QuoteUtil.getRandomQuote();
    let guard = 0;
    while (next === this.quoteText && guard < 5) {
      next = QuoteUtil.getRandomQuote();
      guard += 1;
    }
    this.quoteText = next;
  }

  private buildCells(): void {
    const year = this.currentYear;
    const month = this.currentMonth;
    const firstWeekday = new Date(year, month - 1, 1).getDay();
    const dayCount = new Date(year, month, 0).getDate();
    const today = new Date();
    const todayStr = this.formatDate(today.getFullYear(), today.getMonth() + 1, today.getDate());
    const cells: CalendarCell[] = [];
    for (let i = 0; i < firstWeekday; i++) {
      cells.push(new CalendarCell(0, 'blank-' + cells.length, false, false));
    }
    for (let d = 1; d <= dayCount; d++) {
      const dateStr = this.formatDate(year, month, d);
      // YYYY-MM-DD 按字典序比较即可判断是否晚于今天
      cells.push(new CalendarCell(d, dateStr, dateStr === todayStr,
        dateStr === this.selectedDateStr, dateStr > todayStr));
    }
    while (cells.length % 7 !== 0) {
      cells.push(new CalendarCell(0, 'blank-' + cells.length, false, false));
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
    await this.refreshStreak();
  }

  private async refreshStreak(): Promise<void> {
    const allRecords = await MoodService.getAllMoodRecords();
    this.totalRecords = allRecords.length;
    const dates: string[] = [];
    allRecords.forEach((item: MoodRecord) => {
      dates.push(item.dateStr);
    });
    const info = StreakUtil.calc(dates);
    this.streakDays = info.currentStreak;
    this.longestStreak = info.longestStreak;
    this.totalCheckDays = info.totalDays;
    const badge = StreakUtil.getBadge(info.currentStreak);
    this.badgeEmoji = badge.emoji;
    this.badgeName = badge.name;
    const next = StreakUtil.getNextBadge(info.currentStreak);
    if (next === null) {
      this.nextTip = `已解锁全部徽章 · 累计 ${info.totalDays} 天 · 最长连续 ${info.longestStreak} 天`;
    } else {
      const need = next.threshold - info.currentStreak;
      this.nextTip = `距离「${next.name}」还差 ${need} 天 · 累计 ${info.totalDays} 天 · 最长连续 ${info.longestStreak} 天`;
    }
    this.loaded = true;
  }

  private changeMonth(delta: number): void {
    let year = this.currentYear;
    let month = this.currentMonth + delta;
    if (month < 1) { month = 12; year -= 1; }
    if (month > 12) { month = 1; year += 1; }
    this.currentYear = year;
    this.currentMonth = month;
    this.selectedDateStr = '';
    this.refreshMonth();
  }

  private goToday(): void {
    const today = new Date();
    this.currentYear = today.getFullYear();
    this.currentMonth = today.getMonth() + 1;
    this.selectedDateStr = '';
    this.refreshMonth();
  }

  private showDatePicker(): void {
    DatePickerDialog.show({
      start: new Date(2000, 0, 1),
      end: new Date(2100, 11, 31),
      selected: new Date(this.currentYear, this.currentMonth - 1, 1),
      onDateAccept: (value: Date) => {
        const dateStr = this.formatDate(value.getFullYear(), value.getMonth() + 1, value.getDate());
        this.selectedDateStr = dateStr;
        this.currentYear = value.getFullYear();
        this.currentMonth = value.getMonth() + 1;
        this.refreshMonth();
      }
    });
  }

  // 当天出现过的情绪类型（去重，按 MOOD_KEYS 固定顺序）
  private getDayMoods(dateStr: string): string[] {
    const result: string[] = [];
    MOOD_KEYS.forEach((mood: string) => {
      const exists = this.moodList.some((item: MoodRecord) =>
      item.dateStr === dateStr && item.moodType === mood);
      if (exists) {
        result.push(mood);
      }
    });
    return result;
  }

  // 日期数字颜色：有情绪色块的格子底色始终是浅色情绪色，文字固定用深色保证对比度
  private dateTextColor(cell: CalendarCell): ResourceColor {
    const hasMood = this.getDayMoods(cell.dateStr).length > 0;
    if (hasMood) {
      return $r('app.color.on_mood');
    }
    // 未来的日子用浅色弱化，提示还不能记手账
    if (cell.isFuture) {
      return $r('app.color.text_faint');
    }
    if (cell.isToday) {
      return $r('app.color.primary');
    }
    if (cell.isSelected) {
      return $r('app.color.orange_accent');
    }
    return $r('app.color.text_primary');
  }

  // 读屏文案：日期 + 是否今天 + 当天记录的情绪，供无障碍服务朗读
  private cellAccessibility(cell: CalendarCell): string {
    let text = `${this.currentYear}年${this.currentMonth}月${cell.day}日`;
    if (cell.isToday) {
      text += '，今天';
    }
    if (cell.isFuture) {
      text += '，未来日期，暂不能记手账';
    }
    const moods = this.getDayMoods(cell.dateStr);
    if (moods.length > 0) {
      const labels: string[] = [];
      moods.forEach((m: string) => {
        labels.push(getMoodLabel(m));
      });
      text += '，已记录：' + labels.join('、');
    } else {
      text += '，暂无记录';
    }
    return text;
  }

  private goDetail(dateStr: string): void {
    router.pushUrl({ url: 'pages/StatDetailPage', params: new DetailParams(dateStr) });
  }

  private goEditToday(): void {
    const today = new Date();
    const dateStr = this.formatDate(today.getFullYear(), today.getMonth() + 1, today.getDate());
    router.pushUrl({ url: 'pages/EditMoodPage', params: new EditParams(dateStr) });
  }

  private goMonthStat(): void {
    router.pushUrl({
      url: 'pages/StatMonthPage',
      params: new MonthStatParams(this.currentYear, this.currentMonth)
    });
  }

  private goDataPage(): void {
    router.pushUrl({ url: 'pages/DataPage' });
  }

  build() {
    Column() {
      Row() {
        Button('<')
          .width(44).height(44)
          .accessibilityText('上个月')
          .onClick(() => { this.changeMonth(-1); })
        Text(`${this.monthTitle} ▾`)
          .fontSize(20).fontWeight(FontWeight.Medium)
          .layoutWeight(1).textAlign(TextAlign.Center)
          .accessibilityText(`${this.monthTitle}，点击选择年月`)
          .onClick(() => { this.showDatePicker(); })
        Button('>')
          .width(44).height(44)
          .accessibilityText('下个月')
          .onClick(() => { this.changeMonth(1); })
      }
      .width('92%').margin({ top: 12, bottom: 6 })

      Row() {
        Button('本月统计')
          .fontSize(13).height(30)
          .backgroundColor($r('app.color.primary_soft_bg'))
          .fontColor($r('app.color.primary'))
          .onClick(() => { this.goMonthStat(); })
        Button('回到今天')
          .fontSize(13).height(30)
          .backgroundColor($r('app.color.primary_soft_bg'))
          .fontColor($r('app.color.primary'))
          .onClick(() => { this.goToday(); })
        Button('导出备份')
          .fontSize(13).height(30)
          .backgroundColor($r('app.color.primary_soft_bg'))
          .fontColor($r('app.color.primary'))
          .onClick(() => { this.goDataPage(); })
      }
      .width('92%').justifyContent(FlexAlign.SpaceBetween).margin({ bottom: 6 })

      // 新用户空状态引导：一条手账都没有时，用引导卡片替代连续打卡卡片，一键去记第一笔
      if (this.loaded && this.totalRecords === 0) {
        EmptyGuide({
          title: '还没有手账',
          desc: '点这里记一笔，写下今天的心情吧',
          actionText: '＋ 记一笔',
          onAction: () => { this.goEditToday(); }
        })
      } else {
        // 连续打卡卡片
        Column() {
          Row() {
            Text('🔥').fontSize(18)
            Text(`连续打卡 ${this.streakDays} 天`)
              .fontSize(15).fontWeight(FontWeight.Bold).fontColor($r('app.color.orange_accent'))
              .margin({ left: 6 })
            Text(`${this.badgeEmoji} ${this.badgeName}`)
              .fontSize(13).fontColor($r('app.color.streak_badge'))
              .layoutWeight(1).textAlign(TextAlign.End)
          }
          .width('100%')

          Text(this.nextTip)
            .fontSize(12).fontColor($r('app.color.streak_tip'))
            .width('100%').margin({ top: 4 })
        }
        .width('92%').padding(10).borderRadius(12)
        .backgroundColor($r('app.color.streak_bg'))
        .border({ width: 1, color: $r('app.color.streak_border') })
        .margin({ bottom: 8 })
      }

      // 每日一句卡片：远程语录带出处，本地语录不显示出处
      Column() {
        Row() {
          Text('🍀 每日一句')
            .fontSize(13).fontWeight(FontWeight.Medium).fontColor($r('app.color.quote_accent'))
          Blank()
          Button('换一句')
            .fontSize(12).height(26)
            .backgroundColor($r('app.color.quote_btn_bg')).fontColor($r('app.color.quote_accent'))
            .onClick(() => { this.changeQuote(); })
        }
        .width('100%')

        Text(this.quoteText)
          .fontSize(14).fontColor($r('app.color.quote_text')).lineHeight(21)
          .width('100%').margin({ top: 6 })

        if (this.quoteSource.length > 0) {
          Text(this.quoteSource)
            .fontSize(12).fontColor($r('app.color.quote_accent'))
            .width('100%').textAlign(TextAlign.End).margin({ top: 4 })
        }
      }
      .width('92%').padding(10).borderRadius(12)
      .backgroundColor($r('app.color.quote_bg'))
      .border({ width: 1, color: $r('app.color.quote_border') })
      .margin({ bottom: 8 })

      Row() {
        ForEach(WEEK_TITLES, (title: string) => {
          Text(title)
            .fontSize(13).fontColor($r('app.color.text_hint'))
            .textAlign(TextAlign.Center).layoutWeight(1)
        })
      }
      .width('94%').margin({ bottom: 4 })

      Grid() {
        ForEach(this.cellList, (cell: CalendarCell) => {
          GridItem() {
            Stack() {
              // 背景层：Canvas 按当天情绪种类绘制；无情绪时透明，露出 Stack 的 track_bg 底色
              if (cell.day > 0) {
                MoodCellBackground({ moods: this.getDayMoods(cell.dateStr) })
              }
              // 前景层：只保留日期数字（去掉记录小白点）
              if (cell.day > 0) {
                Column() {
                  Text(cell.day.toString())
                    .fontSize(15)
                    .fontWeight((cell.isToday || cell.isSelected) ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(this.dateTextColor(cell))
                }
                .justifyContent(FlexAlign.Center)
              }
            }
            .width('100%').height(56)
            .constraintSize({ minWidth: 44, minHeight: 44 })
            .backgroundColor($r('app.color.track_bg'))
            .borderRadius(8)
            .clip(true)
            .accessibilityGroup(true)
            .accessibilityText(this.cellAccessibility(cell))
            .border({
              width: (cell.isToday || cell.isSelected) ? 2 : 0,
              color: cell.isToday ? $r('app.color.primary') : $r('app.color.orange_text')
            })
            .onClick(() => {
              if (cell.day <= 0) {
                return;
              }
              // 今天之后的日子还没有到，不进入详情页，也不允许添加手账
              if (cell.isFuture) {
                promptAction.showToast({ message: '这一天还没到，暂时不能记手账' });
                return;
              }
              this.goDetail(cell.dateStr);
            })
          }
        }, (cell: CalendarCell) => cell.dateStr + '|' + this.getDayMoods(cell.dateStr).join(','))
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .columnsGap(4).rowsGap(4)
      .width('94%').layoutWeight(1)

      Button('＋ 新增今日手账')
        .width('80%').margin(16)
        .onClick(() => { this.goEditToday(); })
    }
    .width('100%').height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
