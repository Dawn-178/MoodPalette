import { common } from '@kit.AbilityKit';
import { MoodRepository } from '../repository/MoodRepository';
import { MoodRecord, MOOD_KEYS } from '../model/MoodEntity';

export class RestoreResult {
  added: number;
  skipped: number;

  constructor(added: number = 0, skipped: number = 0) {
    this.added = added;
    this.skipped = skipped;
  }
}

export class MoodService {
  static async initDatabase(context: common.UIAbilityContext): Promise<void> {
    await MoodRepository.initDB(context);
  }

  static async saveMoodRecord(record: MoodRecord): Promise<void> {
    await MoodRepository.addRecord(record);
  }

  static async updateMoodRecord(record: MoodRecord): Promise<void> {
    await MoodRepository.updateRecord(record);
  }

  static async getDailyMood(dateStr: string): Promise<MoodRecord[]> {
    return await MoodRepository.queryByDate(dateStr);
  }

  static async getMonthMood(startDate: string, endDate: string): Promise<MoodRecord[]> {
    return await MoodRepository.queryMonth(startDate, endDate);
  }

  static async getAllMoodRecords(): Promise<MoodRecord[]> {
    return await MoodRepository.queryAllRecords();
  }

  static async removeRecord(id: number): Promise<void> {
    await MoodRepository.deleteRecord(id);
  }

  static async clearAllRecords(): Promise<void> {
    await MoodRepository.clearAllRecords();
  }

  // 去重用的记录指纹：日期 + 心情 + 内容 + 图片 + 创建时间
  private static recordKey(item: MoodRecord): string {
    return item.dateStr + '\u0001' + item.moodType + '\u0001' + item.content + '\u0001' +
    item.imageUri + '\u0001' + item.createTime;
  }

  // 恢复备份：replace=true 先清空再全部写入；false 为合并，跳过已存在的重复记录
  // 整个「清空 + 写入」放在同一个数据库事务里，任一步失败都会回滚，避免半截数据
  static async restoreRecords(records: MoodRecord[], replace: boolean): Promise<RestoreResult> {
    const keys: string[] = [];
    if (!replace) {
      const existing = await MoodRepository.queryAllRecords();
      existing.forEach((item: MoodRecord) => {
        keys.push(MoodService.recordKey(item));
      });
    }

    let added = 0;
    let skipped = 0;
    try {
      MoodRepository.beginTransaction();
      if (replace) {
        await MoodRepository.clearAllRecords();
      }
      for (let i = 0; i < records.length; i++) {
        const item = records[i];
        if (!replace && keys.indexOf(MoodService.recordKey(item)) >= 0) {
          skipped += 1;
          continue;
        }
        const fresh = new MoodRecord(0, item.dateStr, item.moodType, item.content,
          item.imageUri, item.createTime);
        await MoodRepository.addRecord(fresh);
        keys.push(MoodService.recordKey(item));
        added += 1;
      }
      MoodRepository.commitTransaction();
    } catch (err) {
      try {
        MoodRepository.rollbackTransaction();
      } catch (rollbackErr) {
        console.error('rollback failed: ' + JSON.stringify(rollbackErr));
      }
      throw new Error('恢复备份失败：' + JSON.stringify(err));
    }
    return new RestoreResult(added, skipped);
  }

  static calcMoodCount(list: MoodRecord[]): number[] {
    const counts: number[] = [0, 0, 0, 0, 0, 0];
    const daySets: Array<Array<string>> = [[], [], [], [], [], []];
    list.forEach((item: MoodRecord) => {
      const idx = MOOD_KEYS.indexOf(item.moodType);
      if (idx < 0) {
        return;
      }
      if (daySets[idx].indexOf(item.dateStr) < 0) {
        daySets[idx].push(item.dateStr);
        counts[idx] += 1;
      }
    });
    return counts;
  }
}
