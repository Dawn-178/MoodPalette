import { MoodRecord, MOOD_KEYS, getMoodLabel, splitImages } from '../model/MoodEntity';

export class BackupFile {
  app: string = 'MoodPalette';
  version: number = 1;
  exportTime: number = 0;
  count: number = 0;
  records: MoodRecord[] = [];
}

export class ParseResult {
  ok: boolean;
  message: string;
  records: MoodRecord[];

  constructor(ok: boolean = false, message: string = '', records: MoodRecord[] = []) {
    this.ok = ok;
    this.message = message;
    this.records = records;
  }
}

export class BackupUtil {
  static pad(n: number): string {
    return n < 10 ? '0' + n : '' + n;
  }

  // 文件名日期标记，如 2026-12-23
  static dateTag(): string {
    const d = new Date();
    return `${d.getFullYear()}-${BackupUtil.pad(d.getMonth() + 1)}-${BackupUtil.pad(d.getDate())}`;
  }

  // 时间戳格式化为 YYYY-MM-DD HH:mm:ss
  static formatTime(ts: number): string {
    if (ts === undefined || ts === null || ts <= 0) {
      return '';
    }
    const d = new Date(ts);
    return `${d.getFullYear()}-${BackupUtil.pad(d.getMonth() + 1)}-${BackupUtil.pad(d.getDate())} ` +
      `${BackupUtil.pad(d.getHours())}:${BackupUtil.pad(d.getMinutes())}:${BackupUtil.pad(d.getSeconds())}`;
  }

  // 生成 JSON 备份文本
  static buildJson(records: MoodRecord[]): string {
    const data = new BackupFile();
    data.exportTime = new Date().getTime();
    data.count = records.length;
    const safe: MoodRecord[] = [];
    records.forEach((item: MoodRecord) => {
      safe.push(new MoodRecord(item.id, item.dateStr, item.moodType, item.content,
        item.imageUri, item.createTime));
    });
    data.records = safe;
    return JSON.stringify(data, null, 2);
  }

  // 解析 JSON 备份文本，返回结构与校验结果（不抛异常）
  static parseBackup(text: string): ParseResult {
    let parsed: BackupFile;
    try {
      parsed = JSON.parse(text) as BackupFile;
    } catch (e) {
      return new ParseResult(false, '不是有效的 JSON 文件', []);
    }
    if (parsed === undefined || parsed === null || !Array.isArray(parsed.records)) {
      return new ParseResult(false, '备份文件格式不正确：缺少 records 列表', []);
    }
    const list: MoodRecord[] = [];
    parsed.records.forEach((item: MoodRecord) => {
      if (item === undefined || item === null) {
        return;
      }
      if (typeof item.dateStr !== 'string' || item.dateStr.length === 0) {
        return;
      }
      if (typeof item.moodType !== 'string' || MOOD_KEYS.indexOf(item.moodType) < 0) {
        return;
      }
      const content = typeof item.content === 'string' ? item.content : '';
      const imageUri = typeof item.imageUri === 'string' ? item.imageUri : '';
      const createTime = typeof item.createTime === 'number' ? item.createTime : 0;
      list.push(new MoodRecord(0, item.dateStr, item.moodType, content, imageUri, createTime));
    });
    if (list.length === 0) {
      return new ParseResult(false, '备份文件中没有可恢复的有效记录', []);
    }
    return new ParseResult(true, '', list);
  }

  // CSV 单元格转义：含逗号/引号/换行时用双引号包裹，内部引号翻倍
  private static csvCell(value: string): string {
    let v = value;
    if (v === undefined || v === null) {
      v = '';
    }
    const needQuote = v.indexOf(',') >= 0 || v.indexOf('"') >= 0 ||
      v.indexOf('\n') >= 0 || v.indexOf('\r') >= 0;
    if (!needQuote) {
      return v;
    }
    let out = '';
    for (let i = 0; i < v.length; i++) {
      const ch = v.charAt(i);
      out += ch === '"' ? '""' : ch;
    }
    return '"' + out + '"';
  }

  // 生成 CSV 文本（带 BOM，Excel / WPS 直接打开不乱码）
  static buildCsv(records: MoodRecord[]): string {
    const lines: string[] = [];
    lines.push('日期,心情,情绪标识,内容,图片数量,创建时间,图片路径');
    records.forEach((item: MoodRecord) => {
      const images = splitImages(item.imageUri);
      const cells: string[] = [
        item.dateStr,
        getMoodLabel(item.moodType),
        item.moodType,
        item.content === undefined || item.content === null ? '' : item.content,
        '' + images.length,
        BackupUtil.formatTime(item.createTime),
        images.join(' | ')
      ];
      const escaped: string[] = [];
      cells.forEach((c: string) => {
        escaped.push(BackupUtil.csvCell(c));
      });
      lines.push(escaped.join(','));
    });
    return '\uFEFF' + lines.join('\r\n');
  }
}
