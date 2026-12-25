import { describe, it, expect } from '@ohos/hypium';
import { StreakUtil } from '../main/ets/utils/StreakUtil';
import { StatsUtil } from '../main/ets/utils/StatsUtil';
import { BackupUtil } from '../main/ets/utils/BackupUtil';
import { MoodRecord } from '../main/ets/model/MoodEntity';

// 以今天为基准偏移若干天，返回 YYYY-MM-DD（负数为过去）
function dateOffset(offset: number): string {
  const d = new Date();
  d.setDate(d.getDate() + offset);
  const m = d.getMonth() + 1;
  const day = d.getDate();
  return `${d.getFullYear()}-${m < 10 ? '0' + m : m}-${day < 10 ? '0' + day : day}`;
}

function rec(dateStr: string, moodType: string, content: string = '',
  imageUri: string = '', createTime: number = 0): MoodRecord {
  return new MoodRecord(0, dateStr, moodType, content, imageUri, createTime);
}

export default function localUnitTest() {
  describe('utilsUnitTest', () => {
    // 1. 连续打卡：今天、昨天、前天有记录，大前天断档
    it('streak_calcConsecutive', 0, () => {
      const info = StreakUtil.calc([dateOffset(0), dateOffset(-1), dateOffset(-2), dateOffset(-4)]);
      expect(info.currentStreak).assertEqual(3);
      expect(info.longestStreak).assertEqual(3);
      expect(info.totalDays).assertEqual(4);

      // 今天还没打卡、昨天和前天有记录：当前连续从昨天倒推，仍为 2
      const noToday = StreakUtil.calc([dateOffset(-1), dateOffset(-2)]);
      expect(noToday.currentStreak).assertEqual(2);
      expect(noToday.longestStreak).assertEqual(2);
      expect(noToday.totalDays).assertEqual(2);

      // 同一天多条记录只算一天
      const dup = StreakUtil.calc([dateOffset(0), dateOffset(0), dateOffset(-1)]);
      expect(dup.totalDays).assertEqual(2);
      expect(dup.currentStreak).assertEqual(2);

      // 空列表
      const empty = StreakUtil.calc([]);
      expect(empty.currentStreak).assertEqual(0);
      expect(empty.longestStreak).assertEqual(0);
      expect(empty.totalDays).assertEqual(0);
    });

    // 2. 徽章：已达成的最高徽章与下一枚待解锁徽章
    it('streak_badges', 0, () => {
      expect(StreakUtil.getBadge(0).name).assertEqual('等待第一次打卡');
      expect(StreakUtil.getBadge(0).emoji).assertEqual('💤');
      expect(StreakUtil.getBadge(1).name).assertEqual('初来乍到');
      expect(StreakUtil.getBadge(2).name).assertEqual('初来乍到');
      expect(StreakUtil.getBadge(7).name).assertEqual('一周达人');
      expect(StreakUtil.getBadge(120).name).assertEqual('百日之心');

      const nextAfter0 = StreakUtil.getNextBadge(0);
      expect(nextAfter0 !== null ? nextAfter0.threshold : -1).assertEqual(1);
      const nextAfter7 = StreakUtil.getNextBadge(7);
      expect(nextAfter7 !== null ? nextAfter7.threshold : -1).assertEqual(15);
      // 100 天已解锁最后一枚徽章，下一枚返回 null
      expect(StreakUtil.getNextBadge(100) === null).assertEqual(true);
    });

    // 3. 情绪计数与并列最高情绪（统计页并列展示的数据基础）
    it('stats_moodCountsAndTie', 0, () => {
      const list: MoodRecord[] = [
        rec('2026-12-01', 'happy'), rec('2026-12-02', 'tired'),
        rec('2026-12-03', 'happy'), rec('2026-12-03', 'tired'),
        rec('2026-12-04', 'calm'), rec('2026-12-04', 'unknown')
      ];
      const counts = StatsUtil.countByMood(list);
      // 未知情绪不计入任何一类：happy 2、calm 1、tired 2
      expect(JSON.stringify(counts)).assertEqual(JSON.stringify([2, 1, 0, 2, 0, 0]));
      expect(StatsUtil.moodKinds(counts)).assertEqual(3);
      // happy 与 tired 并列，按 MOOD_KEYS 顺序全部返回
      expect(JSON.stringify(StatsUtil.topMoodKeys(counts)))
        .assertEqual(JSON.stringify(['happy', 'tired']));
      // 全 0 时返回空数组
      expect(StatsUtil.topMoodKeys([0, 0, 0, 0, 0, 0]).length).assertEqual(0);
      expect(StatsUtil.distinctDates(list).length).assertEqual(4);
    });

    // 4. 累计总览：并列最常情绪全部保留
    it('stats_allTimeTie', 0, () => {
      const list: MoodRecord[] = [
        rec('2026-12-01', 'happy'), rec('2026-12-01', 'tired'),
        rec('2026-12-02', 'happy'), rec('2026-12-02', 'tired')
      ];
      const all = StatsUtil.calcAllTime(list);
      expect(all.totalRecords).assertEqual(4);
      expect(all.totalDays).assertEqual(2);
      expect(all.dominantMood).assertEqual('happy');
      expect(all.dominantPercent).assertEqual(50);
      expect(JSON.stringify(all.topMoods)).assertEqual(JSON.stringify(['happy', 'tired']));

      const none = StatsUtil.calcAllTime([]);
      expect(none.totalRecords).assertEqual(0);
      expect(none.dominantMood).assertEqual('');
      expect(none.topMoods.length).assertEqual(0);
    });

    // 5. 按周分桶：2026 年 12 月共 31 天，分 5 周，最后一周为 29-31 日
    it('stats_weekBuckets', 0, () => {
      const list: MoodRecord[] = [
        rec('2026-12-01', 'happy'),
        rec('2026-12-02', 'tired'),
        rec('2026-12-02', 'tired'),
        rec('2026-12-08', 'angry'),
        rec('2026-12-15', 'happy'),
        rec('2026-12-15', 'calm')
      ];
      const buckets = StatsUtil.calcWeekBuckets(list, 2026, 12);
      expect(buckets.length).assertEqual(5);

      // 第 1 周（1-7 日）：3 条，tired 2 条为主情绪
      expect(buckets[0].label).assertEqual('第1周');
      expect(buckets[0].rangeText).assertEqual('1-7日');
      expect(buckets[0].count).assertEqual(3);
      expect(buckets[0].dominant).assertEqual('tired');
      expect(JSON.stringify(buckets[0].topMoods)).assertEqual(JSON.stringify(['tired']));

      // 第 2 周（8-14 日）
      expect(buckets[1].count).assertEqual(1);
      expect(buckets[1].dominant).assertEqual('angry');

      // 第 3 周（15-21 日）：happy 与 calm 并列，两条都保留，主情绪取靠前的 happy
      expect(buckets[2].count).assertEqual(2);
      expect(buckets[2].dominant).assertEqual('happy');
      expect(JSON.stringify(buckets[2].topMoods)).assertEqual(JSON.stringify(['happy', 'calm']));

      // 第 4 周无记录
      expect(buckets[3].count).assertEqual(0);
      expect(buckets[3].dominant).assertEqual('');
      expect(buckets[3].topMoods.length).assertEqual(0);

      // 第 5 周为不完整的 3 天
      expect(buckets[4].label).assertEqual('第5周');
      expect(buckets[4].rangeText).assertEqual('29-31日');
    });

    // 6. 打卡率、字数统计与星期分布
    it('stats_rateTextWeekday', 0, () => {
      // 2026 年 1 月已过完，固定 31 天：20/31 ≈ 65%，超出 100% 截断为 100
      expect(StatsUtil.calcCheckRate(20, 2026, 1)).assertEqual(65);
      expect(StatsUtil.calcCheckRate(0, 2026, 1)).assertEqual(0);
      expect(StatsUtil.calcCheckRate(40, 2026, 1)).assertEqual(100);

      const list: MoodRecord[] = [
        rec('2026-12-01', 'happy', 'abc', 'a|b'),
        rec('2026-12-02', 'calm', 'hello!', ''),
        rec('2026-12-03', 'sad', '', 'c')
      ];
      const text = StatsUtil.calcTextStats(list);
      expect(text.totalChars).assertEqual(9);
      expect(text.avgChars).assertEqual(3);
      expect(text.maxChars).assertEqual(6);
      expect(text.longestDate).assertEqual('2026-12-02');
      expect(text.imageCount).assertEqual(2);

      // 2026-12-06 是周日（下标 0）、2026-12-07 是周一（下标 1）
      const weekday = StatsUtil.calcWeekdayCounts([rec('2026-12-06', 'happy'), rec('2026-12-07', 'calm')]);
      expect(weekday[0]).assertEqual(1);
      expect(weekday[1]).assertEqual(1);
      expect(weekday[2]).assertEqual(0);
    });

    // 7. 备份 JSON：生成后能完整解析回来，非法内容不抛异常而是返回失败原因
    it('backup_jsonRoundTrip', 0, () => {
      const source: MoodRecord[] = [
        new MoodRecord(11, '2026-12-01', 'happy', '今天很好', 'a.jpg|b.jpg', 1700000000000),
        new MoodRecord(12, '2026-12-02', 'tired', '', '', 1700000001000)
      ];
      const json = BackupUtil.buildJson(source);
      const parsed = BackupUtil.parseBackup(json);
      expect(parsed.ok).assertEqual(true);
      expect(parsed.records.length).assertEqual(2);
      // 解析后主键归零（恢复时由数据库重新分配），其余字段保持一致
      expect(parsed.records[0].id).assertEqual(0);
      expect(parsed.records[0].dateStr).assertEqual('2026-12-01');
      expect(parsed.records[0].moodType).assertEqual('happy');
      expect(parsed.records[0].content).assertEqual('今天很好');
      expect(parsed.records[0].imageUri).assertEqual('a.jpg|b.jpg');
      expect(parsed.records[0].createTime).assertEqual(1700000000000);
      expect(parsed.records[1].createTime).assertEqual(1700000001000);

      // 非 JSON 文本
      expect(BackupUtil.parseBackup('not a json').ok).assertEqual(false);
      expect(BackupUtil.parseBackup('not a json').message).assertEqual('不是有效的 JSON 文件');
      // 缺少 records 列表
      expect(BackupUtil.parseBackup('{"foo":1}').ok).assertEqual(false);
      // 记录全部非法：不认识的 moodType、空日期都会被过滤，最终没有可恢复记录
      const bad = BackupUtil.parseBackup(
        '{"records":[{"dateStr":"2026-12-01","moodType":"unknown"},{"dateStr":"","moodType":"happy"}]}');
      expect(bad.ok).assertEqual(false);
      expect(bad.records.length).assertEqual(0);
      expect(bad.message).assertEqual('备份文件中没有可恢复的有效记录');
      // 混合数据：只保留合法记录，缺失的 content / createTime 用默认值补齐
      const mixed = BackupUtil.parseBackup(
        '{"records":[{"dateStr":"2026-12-03","moodType":"sad"},{"dateStr":"2026-12-04","moodType":"nope"}]}');
      expect(mixed.ok).assertEqual(true);
      expect(mixed.records.length).assertEqual(1);
      expect(mixed.records[0].content).assertEqual('');
      expect(mixed.records[0].createTime).assertEqual(0);
    });

    // 8. 备份 CSV：带 BOM、逗号和引号转义、多图数量与路径
    it('backup_csv', 0, () => {
      const list: MoodRecord[] = [
        new MoodRecord(1, '2026-12-01', 'happy', '你好, "世界"', 'p1.jpg|p2.jpg', 0)
      ];
      const csv = BackupUtil.buildCsv(list);
      // UTF-8 BOM，Excel / WPS 直接打开不乱码
      expect(csv.charCodeAt(0)).assertEqual(0xFEFF);
      const lines = csv.split('\r\n');
      expect(lines.length).assertEqual(2);
      // 首行带 BOM 前缀，表头从下标 1 开始
      expect(lines[0].indexOf('日期,心情,情绪标识,内容,图片数量,创建时间,图片路径') > 0).assertEqual(true);
      // 含逗号和引号的内容被双引号包裹，内部引号翻倍
      expect(lines[1]).assertEqual('2026-12-01,😄开心,happy,"你好, ""世界""",2,,p1.jpg | p2.jpg');
      // 空列表只输出表头
      expect(BackupUtil.buildCsv([]).split('\r\n').length).assertEqual(1);
    });
  });
}
