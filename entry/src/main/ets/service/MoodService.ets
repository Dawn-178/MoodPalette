import { common } from '@kit.AbilityKit';
import { MoodRepository } from '../repository/MoodRepository';
import { MoodRecord, MOOD_KEYS } from '../model/MoodEntity';

export class MoodService {
  static async initDatabase(context: common.UIAbilityContext): Promise<void> {
    await MoodRepository.initDB(context);
  }

  static async saveMoodRecord(record: MoodRecord): Promise<void> {
    await MoodRepository.addRecord(record);
  }

  static async getDailyMood(dateStr: string): Promise<MoodRecord[]> {
    return await MoodRepository.queryByDate(dateStr);
  }

  static async getMonthMood(startDate: string, endDate: string): Promise<MoodRecord[]> {
    return await MoodRepository.queryMonth(startDate, endDate);
  }

  static async removeRecord(id: number): Promise<void> {
    await MoodRepository.deleteRecord(id);
  }

  // 按 happy / calm / anxious / tired 顺序返回数量
  static calcMoodCount(list: MoodRecord[]): number[] {
    const counts: number[] = [0, 0, 0, 0];
    list.forEach((item: MoodRecord) => {
      const idx = MOOD_KEYS.indexOf(item.moodType);
      if (idx >= 0) {
        counts[idx] += 1;
      }
    });
    return counts;
  }
}
