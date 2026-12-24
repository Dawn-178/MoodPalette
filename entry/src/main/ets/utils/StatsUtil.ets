import { MoodRecord, MOOD_KEYS } from '../model/MoodEntity';

export class WeekBucket {
  label: string;      // 第1周
  rangeText: string;  // 1-7日
  count: number;      // 该周手账条数
  dominant: string;   // 该周主要情绪（并列时取 MOOD_KEYS 中靠前的），无记录为 ''
  topMoods: string[]; // 该周条数并列最高的全部情绪，无记录为空
  counts: number[];   // 该周 6 种情绪各自条数，顺序同 MOOD_KEYS

  constructor(label: string, rangeText: string, count: number, dominant: string,
    topMoods: string[] = [], counts: number[] = [0, 0, 0, 0, 0, 0]) {
    this.label = label;
    this.rangeText = rangeText;
    this.count = count;
    this.dominant = dominant;
    this.topMoods = topMoods;
    this.counts = counts;
  }
}

export class TextStats {
  totalChars: number;
  avgChars: number;
  maxChars: number;
  longestDate: string;
  imageCount: number;

  constructor(totalChars: number = 0, avgChars: number = 0, maxChars: number = 0,
    longestDate: string = '', imageCount: number = 0) {
    this.totalChars = totalChars;
    this.avgChars = avgChars;
    this.maxChars = maxChars;
    this.longestDate = longestDate;
    this.imageCount = imageCount;
  }
}

export class AllTimeStats {
  totalRecords: number;
  totalDays: number;
  dominantMood: string;
  dominantPercent: number;
  topMoods: string[];   // 累计条数并列最高的全部情绪

  constructor(totalRecords: number = 0, totalDays: number = 0,
    dominantMood: string = '', dominantPercent: number = 0, topMoods: string[] = []) {
    this.totalRecords = totalRecords;
    this.totalDays = totalDays;
    this.dominantMood = dominantMood;
    this.dominantPercent = dominantPercent;
    this.topMoods = topMoods;
  }
}

export class StatsUtil {
  // 所有记录中出现过的日期（去重）
  static distinctDates(list: MoodRecord[]): string[] {
    const dates: string[] = [];
    list.forEach((item: MoodRecord) => {
      if (item.dateStr !== undefined && dates.indexOf(item.dateStr) < 0) {
        dates.push(item.dateStr);
      }
    });
    return dates;
  }

  // 各情绪手账条数
  static countByMood(list: MoodRecord[]): number[] {
    const counts: number[] = [0, 0, 0, 0, 0, 0];
    list.forEach((item: MoodRecord) => {
      const idx = MOOD_KEYS.indexOf(item.moodType);
      if (idx >= 0) {
        counts[idx] += 1;
      }
    });
    return counts;
  }

  // 出现过的情绪种类数（0~6）
  static moodKinds(counts: number[]): number {
    let kinds = 0;
    counts.forEach((c: number) => {
      if (c > 0) {
        kinds += 1;
      }
    });
    return kinds;
  }

  static indexOfMax(counts: number[]): number {
    let maxIdx = 0;
    for (let i = 1; i < counts.length; i++) {
      if (counts[i] > counts[maxIdx]) {
        maxIdx = i;
      }
    }
    return maxIdx;
  }

  // 并列最高的全部情绪 key，按 MOOD_KEYS 顺序返回；所有计数都为 0 时返回空数组
  static topMoodKeys(counts: number[]): string[] {
    let max = 0;
    counts.forEach((c: number) => {
      if (c > max) {
        max = c;
      }
    });
    const keys: string[] = [];
    if (max <= 0) {
      return keys;
    }
    for (let i = 0; i < MOOD_KEYS.length; i++) {
      if (counts[i] === max) {
        keys.push(MOOD_KEYS[i]);
      }
    }
    return keys;
  }

  // 本月打卡率 = 有记录天数 / 应打卡天数（当月只算到今天）
  static calcCheckRate(activeDays: number, year: number, month: number): number {
    const today = new Date();
    const dayCount = new Date(year, month, 0).getDate();
    let denom = dayCount;
    if (year === today.getFullYear() && month === today.getMonth() + 1) {
      denom = today.getDate();
    }
    if (denom <= 0) {
      return 0;
    }
    let rate = Math.round(activeDays / denom * 100);
    if (rate > 100) {
      rate = 100;
    }
    return rate;
  }

  // 按周分桶（每 7 天一周，最后一周可能不足 7 天）
  static calcWeekBuckets(list: MoodRecord[], year: number, month: number): WeekBucket[] {
    const dayCount = new Date(year, month, 0).getDate();
    const mStr = month < 10 ? '0' + month : '' + month;
    const buckets: WeekBucket[] = [];
    let startDay = 1;
    let weekNo = 1;
    while (startDay <= dayCount) {
      let endDay = startDay + 6;
      if (endDay > dayCount) {
        endDay = dayCount;
      }
      const sStr = startDay < 10 ? '0' + startDay : '' + startDay;
      const eStr = endDay < 10 ? '0' + endDay : '' + endDay;
      const startStr = `${year}-${mStr}-${sStr}`;
      const endStr = `${year}-${mStr}-${eStr}`;
      const part: MoodRecord[] = [];
      list.forEach((item: MoodRecord) => {
        if (item.dateStr >= startStr && item.dateStr <= endStr) {
          part.push(item);
        }
      });

      // 统计该周各情绪条数，并找出所有并列最高的情绪
      const moodCounts = StatsUtil.countByMood(part);
      const topMoods: string[] = part.length > 0 ? StatsUtil.topMoodKeys(moodCounts) : [];
      const dominant = topMoods.length > 0 ? topMoods[0] : '';

      buckets.push(new WeekBucket('第' + weekNo + '周', `${startDay}-${endDay}日`,
        part.length, dominant, topMoods, moodCounts));
      startDay = endDay + 1;
      weekNo += 1;
    }
    return buckets;
  }

  // 星期分布：下标 0=周日 ... 6=周六，值为手账条数
  static calcWeekdayCounts(list: MoodRecord[]): number[] {
    const counts: number[] = [0, 0, 0, 0, 0, 0, 0];
    list.forEach((item: MoodRecord) => {
      const arr = item.dateStr.split('-');
      if (arr.length === 3) {
        const d = new Date(Number(arr[0]), Number(arr[1]) - 1, Number(arr[2]));
        counts[d.getDay()] += 1;
      }
    });
    return counts;
  }

  // 手账字数与带图统计
  static calcTextStats(list: MoodRecord[]): TextStats {
    let total = 0;
    let max = 0;
    let longestDate = '';
    let images = 0;
    list.forEach((item: MoodRecord) => {
      const len = item.content !== undefined && item.content !== null ? item.content.length : 0;
      total += len;
      if (len > max) {
        max = len;
        longestDate = item.dateStr;
      }
      if (item.imageUri !== undefined && item.imageUri !== null && item.imageUri.length > 0) {
        images += 1;
      }
    });
    const avg = list.length > 0 ? Math.round(total / list.length) : 0;
    return new TextStats(total, avg, max, longestDate, images);
  }

  // 累计总览：全部历史记录
  static calcAllTime(list: MoodRecord[]): AllTimeStats {
    if (list.length === 0) {
      return new AllTimeStats(0, 0, '', 0, []);
    }
    const counts = StatsUtil.countByMood(list);
    const topMoods = StatsUtil.topMoodKeys(counts);
    const topIdx = topMoods.length > 0 ? MOOD_KEYS.indexOf(topMoods[0]) : 0;
    const days = StatsUtil.distinctDates(list).length;
    const percent = Math.round(counts[topIdx] / list.length * 100);
    const dominant = topMoods.length > 0 ? topMoods[0] : '';
    return new AllTimeStats(list.length, days, dominant, percent, topMoods);
  }
}
