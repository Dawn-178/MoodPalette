import { router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, MOOD_KEYS, getMoodColor, getMoodLabel } from '../model/MoodEntity';
import { StatsUtil, WeekBucket, TextStats, AllTimeStats } from '../utils/StatsUtil';
import { StreakUtil } from '../utils/StreakUtil';
import { EmptyGuide } from '../components/EmptyGuide';

const WEEKDAY_LABELS: string[] = ['一', '二', '三', '四', '五', '六', '日'];
const WEEKDAY_ORDER: number[] = [1, 2, 3, 4, 5, 6, 0]; // 展示顺序：周一~周日，对应 getDay()
const WEEKDAY_FULL: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

class MonthStatParams {
  year: number;
  month: number;
  constructor(year: number, month: number) {
    this.year = year;
    this.month = month;
  }
}

class AddParams {
  dateStr: string;
  constructor(dateStr: string) {
    this.dateStr = dateStr;
  }
}

@Entry
@Component
struct StatMonthPage {
  @State year: number = new Date().getFullYear();
  @State month: number = new Date().getMonth() + 1;
  @State monthCounts: number[] = [0, 0, 0, 0, 0, 0];   // 各情绪天数（按日去重）
  @State recordCounts: number[] = [0, 0, 0, 0, 0, 0];  // 各情绪手账条数
  @State totalDays: number = 0;
  @State totalRecords: number = 0;
  @State checkRate: number = 0;                  // 本月打卡率
  @State avgPerDay: string = '0.0';              // 日均条数（按记录日）
  @State moodKinds: number = 0;                  // 出现过的情绪种类数
  @State weekBuckets: WeekBucket[] = [];
  @State maxWeekCount: number = 0;
  @State weekdayCounts: number[] = [0, 0, 0, 0, 0, 0, 0];
  @State maxWeekdayCount: number = 0;
  @State busiestWeekday: string = '-';
  @State textStats: TextStats = new TextStats();
  @State longestTip: string = '';
  @State allTime: AllTimeStats = new AllTimeStats();
  @State currentStreak: number = 0;
  @State longestStreak: number = 0;
  @State dominantMoods: string[] = [];     // 本月并列最高的全部情绪
  @State dominantMood: string = '';        // 本月主要情绪（并列时取第一位，用于激励语）
  @State dominantPercent: number = 0;
  @State tipText: string = '';
  @State loaded: boolean = false;          // 数据加载完成标记，避免空状态卡片闪现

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
  }

  // 每次回到本页都重新加载（从编辑页保存返回后能看到最新统计）
  onPageShow(): void {
    this.loadData();
  }

  private pad(n: number): string {
    return n < 10 ? '0' + n : '' + n;
  }

  private todayStr(): string {
    const today = new Date();
    return `${today.getFullYear()}-${this.pad(today.getMonth() + 1)}-${this.pad(today.getDate())}`;
  }

  // 一键去记今天的心情（新用户空状态引导）
  private goAddToday(): void {
    router.pushUrl({ url: 'pages/EditMoodPage', params: new AddParams(this.todayStr()) });
  }

  private async loadData(): Promise<void> {
    await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
    const dayCount = new Date(this.year, this.month, 0).getDate();
    const start = `${this.year}-${this.pad(this.month)}-01`;
    const end = `${this.year}-${this.pad(this.month)}-${this.pad(dayCount)}`;
    const monthList = await MoodService.getMonthMood(start, end);
    const allList = await MoodService.getAllMoodRecords();

    // 月度基础指标
    this.totalRecords = monthList.length;
    this.monthCounts = MoodService.calcMoodCount(monthList);
    this.recordCounts = StatsUtil.countByMood(monthList);
    this.totalDays = StatsUtil.distinctDates(monthList).length;
    this.checkRate = StatsUtil.calcCheckRate(this.totalDays, this.year, this.month);
    this.avgPerDay = this.totalDays > 0 ? (this.totalRecords / this.totalDays).toFixed(1) : '0.0';
    this.moodKinds = StatsUtil.moodKinds(this.recordCounts);

    // 按周趋势
    this.weekBuckets = StatsUtil.calcWeekBuckets(monthList, this.year, this.month);
    let maxWeek = 0;
    this.weekBuckets.forEach((b: WeekBucket) => {
      if (b.count > maxWeek) {
        maxWeek = b.count;
      }
    });
    this.maxWeekCount = maxWeek;

    // 星期分布
    this.weekdayCounts = StatsUtil.calcWeekdayCounts(monthList);
    let maxWdIdx = 0;
    for (let i = 1; i < 7; i++) {
      if (this.weekdayCounts[i] > this.weekdayCounts[maxWdIdx]) {
        maxWdIdx = i;
      }
    }
    this.maxWeekdayCount = this.weekdayCounts[maxWdIdx];
    this.busiestWeekday = this.totalRecords > 0 ? WEEKDAY_FULL[maxWdIdx] : '-';

    // 字数 / 带图
    this.textStats = StatsUtil.calcTextStats(monthList);
    if (this.textStats.maxChars > 0 && this.textStats.longestDate !== '') {
      this.longestTip = ` · 最长一条 ${this.textStats.maxChars} 字（${this.textStats.longestDate}）`;
    } else if (this.totalRecords > 0) {
      this.longestTip = ' · 还没有写下文字内容';
    } else {
      this.longestTip = '';
    }

    // 累计总览 + 连续打卡
    this.allTime = StatsUtil.calcAllTime(allList);
    const dates: string[] = [];
    allList.forEach((item: MoodRecord) => {
      dates.push(item.dateStr);
    });
    const info = StreakUtil.calc(dates);
    this.currentStreak = info.currentStreak;
    this.longestStreak = info.longestStreak;

    this.calcDominant(this.recordCounts.length > 0 ? this.recordCounts : [0, 0, 0, 0, 0, 0], monthList.length);
    this.loaded = true;
  }

  private calcDominant(counts: number[], total: number): void {
    if (total <= 0) {
      this.dominantMoods = [];
      this.dominantMood = '';
      this.dominantPercent = 0;
      this.tipText = '';
      return;
    }
    // 并列最高的全部情绪都展示（与周趋势口径一致），激励语取并列第一位
    const topMoods: string[] = StatsUtil.topMoodKeys(counts);
    this.dominantMoods = topMoods;
    if (topMoods.length === 0) {
      this.dominantMood = '';
      this.dominantPercent = 0;
      this.tipText = '';
      return;
    }
    const first = topMoods[0];
    this.dominantMood = first;
    this.dominantPercent = Math.round(counts[MOOD_KEYS.indexOf(first)] / total * 100);
    this.tipText = this.getTip(first);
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
      case 'angry':
        return '这个月生气的时刻有点多，别憋着也别硬扛。把火气写下来、走一走、深呼吸，照顾好自己的情绪，事情会慢慢顺起来的。';
      case 'sad':
        return '这个月有过一些难过的时刻，抱抱你。难过是被允许的，写下来、哭一场都没关系，记得找信任的人说说话，你不是一个人。';
      default:
        return '';
    }
  }

  // 把多个情绪 key 拼成「😄开心/😴疲惫」形式
  private moodJoin(moods: string[]): string {
    const labels: string[] = [];
    moods.forEach((m: string) => {
      labels.push(getMoodLabel(m));
    });
    return labels.join('/');
  }

  private dominantText(): string {
    return this.dominantMoods.length > 0 ? this.moodJoin(this.dominantMoods) : '-';
  }

  private allTimeDominantText(): string {
    return this.allTime.topMoods.length > 0 ? this.moodJoin(this.allTime.topMoods) : '-';
  }

  private percent(index: number): number {
    if (this.totalRecords <= 0) {
      return 0;
    }
    return Math.round(this.recordCounts[index] / this.totalRecords * 100);
  }

  private weekPercent(count: number): number {
    if (this.maxWeekCount <= 0 || count <= 0) {
      return 0;
    }
    return Math.round(count / this.maxWeekCount * 100);
  }

  // 周色条里某情绪段的宽度百分比
  private weekMoodWidth(b: WeekBucket, index: number): string {
    if (b.count <= 0 || b.counts[index] <= 0) {
      return '0%';
    }
    return (b.counts[index] / b.count * 100).toFixed(1) + '%';
  }

  // 该周最高情绪文案：并列时用「/」全部列出，不再只显示排在最前的开心
  private weekDominantText(b: WeekBucket): string {
    if (b.count <= 0 || b.topMoods.length === 0) {
      return '—';
    }
    return this.moodJoin(b.topMoods);
  }

  private weekdayBarHeight(dayIdx: number): number {
    const c = this.weekdayCounts[dayIdx];
    if (this.maxWeekdayCount <= 0 || c <= 0) {
      return 2;
    }
    const h = Math.round(c / this.maxWeekdayCount * 62);
    return h < 4 ? 4 : h;
  }

  build() {
    Scroll() {
      Column() {
        // 顶部栏
        Row() {
          Button('返回日历').onClick(() => { router.back(); })
          Text(`${this.year}年${this.month}月 情绪统计`)
            .fontSize(18).fontWeight(FontWeight.Medium)
            .layoutWeight(1).textAlign(TextAlign.Center).margin({ left: 8 })
        }
        .width('92%').margin({ top: 10, bottom: 12 })

        // 概览四格：直接绑定 @State，避免 @Builder 按值传参导致初始 0 不刷新
        Row() {
          Column() {
            Text(`${this.totalRecords}`)
              .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.primary')).maxLines(1)
            Text('条手账')
              .fontSize(11).fontColor($r('app.color.text_tertiary')).margin({ top: 4 }).maxLines(1)
          }
          .layoutWeight(1)

          Divider().vertical(true).height(34).color($r('app.color.divider_strong'))

          Column() {
            Text(`${this.totalDays}`)
              .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.green_text')).maxLines(1)
            Text('天有记录')
              .fontSize(11).fontColor($r('app.color.text_tertiary')).margin({ top: 4 }).maxLines(1)
          }
          .layoutWeight(1)

          Divider().vertical(true).height(34).color($r('app.color.divider_strong'))

          Column() {
            Text(`${this.checkRate}%`)
              .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.orange_text')).maxLines(1)
            Text('本月打卡率')
              .fontSize(11).fontColor($r('app.color.text_tertiary')).margin({ top: 4 }).maxLines(1)
          }
          .layoutWeight(1)

          Divider().vertical(true).height(34).color($r('app.color.divider_strong'))

          Column() {
            Text(this.avgPerDay)
              .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.purple_text')).maxLines(1)
            Text('条/记录日')
              .fontSize(11).fontColor($r('app.color.text_tertiary')).margin({ top: 4 }).maxLines(1)
          }
          .layoutWeight(1)
        }
        .width('92%').padding({ top: 14, bottom: 14 }).borderRadius(12)
        .backgroundColor($r('app.color.surface_soft')).margin({ bottom: 14 })

        // 新用户空状态引导：没有任何历史手账时显示，一键去写第一篇
        if (this.loaded && this.allTime.totalRecords === 0) {
          EmptyGuide({
            title: '还没有手账',
            desc: '点这里记一笔，写下今天的心情吧',
            actionText: '＋ 记一笔',
            onAction: () => { this.goAddToday(); }
          })
        } else if (this.totalRecords === 0) {
          Text('本月暂无手账记录')
            .fontColor($r('app.color.text_hint')).margin(20)
        } else {
          // 主要情绪 + 激励语：并列最高时全部列出，如「😄开心/😴疲惫」
          Column() {
            Text('本月主要情绪')
              .fontSize(14).fontColor($r('app.color.text_tertiary')).width('100%')
            Row() {
              ForEach(this.dominantMoods, (m: string) => {
                Circle({ width: 14, height: 14 }).fill(getMoodColor(m)).margin({ left: 2 })
              }, (m: string) => m)
              Text(this.dominantText())
                .fontSize(this.dominantMoods.length > 1 ? 18 : 22)
                .fontWeight(FontWeight.Bold).margin({ left: 8 })
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
              Text(`占 ${this.dominantPercent}%`)
                .fontSize(14).fontColor($r('app.color.text_tertiary')).margin({ left: 8 })
            }
            .width('100%').margin({ top: 8 })

            Text(this.tipText)
              .fontSize(14).fontColor($r('app.color.text_secondary')).lineHeight(22)
              .width('100%').margin({ top: 10 })
          }
          .width('92%').padding(14).borderRadius(12)
          .backgroundColor($r('app.color.highlight_bg'))
          .border({ width: 1, color: $r('app.color.highlight_border') })
          .margin({ bottom: 14 })

          // 各情绪占比
          Text('各情绪占比（占比按手账条数，天数按日去重）')
            .fontSize(13).fontColor($r('app.color.text_tertiary'))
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
              .backgroundColor($r('app.color.track_bg')).margin({ top: 8 })

              Text(`${this.monthCounts[index]} 天 · ${this.recordCounts[index]} 条`)
                .fontSize(12).fontColor($r('app.color.text_hint'))
                .width('100%').margin({ top: 6 })
            }
            .width('92%').padding(12).borderRadius(10)
            .backgroundColor($r('app.color.card_bg')).margin({ bottom: 10 })
            .border({ width: 1, color: $r('app.color.card_border') })
          })

          // 情绪画像
          Column() {
            Text('本月情绪画像')
              .fontSize(14).fontColor($r('app.color.text_tertiary')).width('100%')

            Row() {
              Text('出现过的情绪')
                .fontSize(13).fontColor($r('app.color.text_secondary'))
              Text(`${this.moodKinds} / 6 种`).fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.primary')).layoutWeight(1).textAlign(TextAlign.End)
            }
            .width('100%').margin({ top: 10 })

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(MOOD_KEYS, (key: string, index: number) => {
                Row() {
                  Circle({ width: 10, height: 10 })
                    .fill(this.recordCounts[index] > 0
                      ? getMoodColor(key) : $r('app.color.disabled_dot'))
                  Text(getMoodLabel(key)).fontSize(12)
                    .fontColor(this.recordCounts[index] > 0
                      ? $r('app.color.text_secondary') : $r('app.color.text_disabled'))
                    .margin({ left: 4 })
                }
                .width('33%').margin({ top: 6 })
              })
            }
            .width('100%').margin({ top: 4 })

            Divider().color($r('app.color.divider')).margin({ top: 10, bottom: 10 })

            Row() {
              Text('最常记录的星期')
                .fontSize(13).fontColor($r('app.color.text_secondary'))
              Text(this.busiestWeekday).fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.orange_text')).layoutWeight(1).textAlign(TextAlign.End)
            }
            .width('100%')

            Divider().color($r('app.color.divider')).margin({ top: 10, bottom: 10 })

            Row() {
              Text('手账字数')
                .fontSize(13).fontColor($r('app.color.text_secondary'))
              Text(`共 ${this.textStats.totalChars} 字`)
                .fontSize(13).fontColor($r('app.color.text_primary'))
                .layoutWeight(1).textAlign(TextAlign.End)
            }
            .width('100%')

            Text(`平均每条 ${this.textStats.avgChars} 字${this.longestTip}`)
              .fontSize(12).fontColor($r('app.color.text_hint')).width('100%').margin({ top: 4 })

            Divider().color($r('app.color.divider')).margin({ top: 10, bottom: 10 })

            Row() {
              Text('带图手账')
                .fontSize(13).fontColor($r('app.color.text_secondary'))
              Text(`${this.textStats.imageCount} 条`)
                .fontSize(13).fontColor($r('app.color.text_primary'))
                .layoutWeight(1).textAlign(TextAlign.End)
            }
            .width('100%')
          }
          .width('92%').padding(14).borderRadius(12)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.card_border') })
          .margin({ bottom: 14 })

          // 按周趋势
          Column() {
            Text('按周趋势（每 7 天一周 · 色条为该周情绪构成，右侧为该周最高情绪）')
              .fontSize(13).fontColor($r('app.color.text_tertiary')).width('100%').lineHeight(18)

            ForEach(this.weekBuckets, (b: WeekBucket) => {
              Row() {
                Text(`${b.label}`)
                  .fontSize(12).fontColor($r('app.color.text_tertiary')).width(42)

                // 色条：按该周各情绪条数占比分段着色，无记录时为底色
                Row() {
                  ForEach(MOOD_KEYS, (key: string, index: number) => {
                    if (b.counts[index] > 0) {
                      Row() {}
                      .width(this.weekMoodWidth(b, index))
                      .height(8)
                      .backgroundColor(getMoodColor(key))
                    }
                  }, (key: string, index: number) =>
                  key + '|' + b.counts[index] + '|' + b.count)
                }
                .layoutWeight(1).height(8).borderRadius(4)
                .backgroundColor($r('app.color.track_bg'))
                .clip(true)

                Text(`${b.count}条`).fontSize(12).fontColor($r('app.color.text_tertiary'))
                  .width(34).textAlign(TextAlign.End)
                Text(this.weekDominantText(b))
                  .fontSize(11).fontColor($r('app.color.text_hint')).width(92)
                  .textAlign(TextAlign.End).maxLines(1)
              }
              .width('100%').margin({ top: 10 })
            }, (b: WeekBucket) =>
            b.label + '|' + b.count + '|' + b.counts.join(',') + '|' + b.topMoods.join(','))
          }
          .width('92%').padding(14).borderRadius(12)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.card_border') })
          .margin({ bottom: 14 })

          // 星期分布
          Column() {
            Text('星期分布（一周各天的手账条数）')
              .fontSize(13).fontColor($r('app.color.text_tertiary')).width('100%')

            Row() {
              ForEach(WEEKDAY_LABELS, (label: string, index: number) => {
                Column() {
                  Text(`${this.weekdayCounts[WEEKDAY_ORDER[index]]}`)
                    .fontSize(11).fontColor($r('app.color.text_faint')).height(16)
                  Column() {
                    Row() {}
                    .width(16)
                    .height(this.weekdayBarHeight(WEEKDAY_ORDER[index]))
                    .backgroundColor($r('app.color.bar_blue'))
                    .borderRadius(4)
                  }
                  .height(64).justifyContent(FlexAlign.End)
                  Text(label).fontSize(12).fontColor($r('app.color.text_tertiary'))
                    .margin({ top: 5 })
                }
                .layoutWeight(1)
              }, (label: string, index: number) =>
              label + '|' + this.weekdayCounts[WEEKDAY_ORDER[index]])
            }
            .width('100%').margin({ top: 10 }).alignItems(VerticalAlign.Bottom)
          }
          .width('92%').padding(14).borderRadius(12)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.card_border') })
          .margin({ bottom: 14 })
        }

        // 累计总览（历史全部记录）：同样直接绑定状态，避免 @Builder 缓存旧值
        if (this.allTime.totalRecords > 0) {
          Column() {
            Text('累计总览（全部历史记录）')
              .fontSize(14).fontColor($r('app.color.text_tertiary')).width('100%')
            Row() {
              Column() {
                Text(`${this.allTime.totalDays}`)
                  .fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
                Text('累计天数')
                  .fontSize(11).fontColor($r('app.color.text_hint')).margin({ top: 2 })
              }
              .layoutWeight(1)

              Column() {
                Text(`${this.allTime.totalRecords}`)
                  .fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
                Text('累计手账')
                  .fontSize(11).fontColor($r('app.color.text_hint')).margin({ top: 2 })
              }
              .layoutWeight(1)

              Column() {
                Text(`${this.currentStreak}`)
                  .fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
                Text('当前连续')
                  .fontSize(11).fontColor($r('app.color.text_hint')).margin({ top: 2 })
              }
              .layoutWeight(1)

              Column() {
                Text(`${this.longestStreak}`)
                  .fontSize(16).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
                Text('最长连续')
                  .fontSize(11).fontColor($r('app.color.text_hint')).margin({ top: 2 })
              }
              .layoutWeight(1)
            }
            .width('100%').margin({ top: 12 })

            Divider().color($r('app.color.divider')).margin({ top: 12, bottom: 10 })

            Row() {
              Text('最常记录的情绪')
                .fontSize(13).fontColor($r('app.color.text_secondary'))
              Row() {
                ForEach(this.allTime.topMoods, (m: string) => {
                  Circle({ width: 10, height: 10 }).fill(getMoodColor(m)).margin({ left: 4 })
                }, (m: string) => m)
              }
              Text(`${this.allTimeDominantText()}（占 ${this.allTime.dominantPercent}%）`)
                .fontSize(13).fontColor($r('app.color.text_primary')).margin({ left: 6 })
                .layoutWeight(1).textAlign(TextAlign.End)
                .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
          }
          .width('92%').padding(14).borderRadius(12)
          .backgroundColor($r('app.color.card_bg'))
          .border({ width: 1, color: $r('app.color.card_border') })
          .margin({ bottom: 14 })
        }
      }
      .width('100%').padding({ bottom: 20 })
    }
    .width('100%').height('100%')
    .backgroundColor($r('app.color.page_bg_alt'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
