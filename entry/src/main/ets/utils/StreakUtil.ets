// 连续打卡统计与打卡徽章奖励

export class BadgeInfo {
  threshold: number;
  name: string;
  emoji: string;

  constructor(threshold: number, name: string, emoji: string) {
    this.threshold = threshold;
    this.name = name;
    this.emoji = emoji;
  }
}

export class StreakInfo {
  currentStreak: number;  // 当前连续天数
  longestStreak: number;  // 历史最长连续天数
  totalDays: number;      // 累计记录天数

  constructor(currentStreak: number = 0, longestStreak: number = 0, totalDays: number = 0) {
    this.currentStreak = currentStreak;
    this.longestStreak = longestStreak;
    this.totalDays = totalDays;
  }
}

const BADGES: BadgeInfo[] = [
  new BadgeInfo(1, '初来乍到', '🌱'),
  new BadgeInfo(3, '小有坚持', '🌿'),
  new BadgeInfo(7, '一周达人', '⭐'),
  new BadgeInfo(15, '半月不辍', '🌙'),
  new BadgeInfo(30, '满月打卡', '🏆'),
  new BadgeInfo(60, '双月坚持', '💎'),
  new BadgeInfo(100, '百日之心', '👑')
];

export class StreakUtil {
  static pad(n: number): string {
    return n < 10 ? '0' + n : '' + n;
  }

  static formatDate(d: Date): string {
    return `${d.getFullYear()}-${StreakUtil.pad(d.getMonth() + 1)}-${StreakUtil.pad(d.getDate())}`;
  }

  // 计算两个 yyyy-MM-dd 日期相隔的天数
  private static dayDiff(a: string, b: string): number {
    const pa = a.split('-');
    const pb = b.split('-');
    const ta = new Date(Number(pa[0]), Number(pa[1]) - 1, Number(pa[2])).getTime();
    const tb = new Date(Number(pb[0]), Number(pb[1]) - 1, Number(pb[2])).getTime();
    return Math.round((tb - ta) / 86400000);
  }

  // dateList 可含重复日期，内部会先去重
  static calc(dateList: string[]): StreakInfo {
    const distinct: string[] = [];
    dateList.forEach((s: string) => {
      if (distinct.indexOf(s) < 0) {
        distinct.push(s);
      }
    });
    if (distinct.length === 0) {
      return new StreakInfo(0, 0, 0);
    }
    distinct.sort();

    // 历史最长连续
    let longest = 1;
    let run = 1;
    for (let i = 1; i < distinct.length; i++) {
      if (StreakUtil.dayDiff(distinct[i - 1], distinct[i]) === 1) {
        run += 1;
      } else {
        run = 1;
      }
      if (run > longest) {
        longest = run;
      }
    }

    // 当前连续：今天已打卡从今天倒推；今天没打卡但昨天有，则从昨天倒推
    const today = new Date();
    const cursor = new Date(today.getFullYear(), today.getMonth(), today.getDate());
    if (distinct.indexOf(StreakUtil.formatDate(cursor)) < 0) {
      cursor.setDate(cursor.getDate() - 1);
    }
    let current = 0;
    while (distinct.indexOf(StreakUtil.formatDate(cursor)) >= 0) {
      current += 1;
      cursor.setDate(cursor.getDate() - 1);
    }

    return new StreakInfo(current, longest, distinct.length);
  }

  // 当前已达成的最高徽章
  static getBadge(streak: number): BadgeInfo {
    if (streak <= 0) {
      return new BadgeInfo(0, '等待第一次打卡', '💤');
    }
    let result: BadgeInfo = BADGES[0];
    BADGES.forEach((b: BadgeInfo) => {
      if (streak >= b.threshold) {
        result = b;
      }
    });
    return result;
  }

  // 下一个待解锁徽章，全部解锁返回 null
  static getNextBadge(streak: number): BadgeInfo | null {
    for (let i = 0; i < BADGES.length; i++) {
      if (BADGES[i].threshold > streak) {
        return BADGES[i];
      }
    }
    return null;
  }
}
