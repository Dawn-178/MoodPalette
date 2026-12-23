// 手账实体与情绪常量
export class MoodRecord {
  id: number;
  dateStr: string;
  moodType: string;
  content: string;
  imageUri: string;
  createTime: number;

  constructor(id: number = 0, dateStr: string = '', moodType: string = 'happy',
    content: string = '', imageUri: string = '', createTime: number = 0) {
    this.id = id;
    this.dateStr = dateStr;
    this.moodType = moodType;
    this.content = content;
    this.imageUri = imageUri;
    this.createTime = createTime;
  }
}

export const MOOD_KEYS: string[] = ['happy', 'calm', 'anxious', 'tired', 'angry', 'sad'];

export function getMoodColor(moodType: string): string {
  switch (moodType) {
    case 'happy':
      return '#FFD54F';
    case 'calm':
      return '#81C784';
    case 'anxious':
      return '#9575CD';
    case 'tired':
      return '#64B5F6';
    case 'angry':
      return '#EF5350';
    case 'sad':
      return '#78909C';
    default:
      return '#F2F3F5';
  }
}

export function getMoodLabel(moodType: string): string {
  switch (moodType) {
    case 'happy':
      return '😄开心';
    case 'calm':
      return '😌平静';
    case 'anxious':
      return '😰焦虑';
    case 'tired':
      return '😴疲惫';
    case 'angry':
      return '😠生气';
    case 'sad':
      return '😢伤心';
    default:
      return moodType;
  }
}


// 把数据库中的 imageUri 拆成图片列表
export function splitImages(imageUri: string): string[] {
  const result: string[] = [];
  if (imageUri === undefined || imageUri === null || imageUri.length === 0) {
    return result;
  }
  const arr = imageUri.split('|');
  arr.forEach((s: string) => {
    if (s.length > 0 && result.indexOf(s) < 0) {
      result.push(s);
    }
  });
  return result;
}

// 把图片列表拼成一个 imageUri 字符串
export function joinImages(list: string[]): string {
  let out = '';
  list.forEach((s: string) => {
    if (s !== undefined && s !== null && s.length > 0) {
      out = out.length === 0 ? s : out + '|' + s;
    }
  });
  return out;
}
