import { http } from '@kit.NetworkKit';
import { QuoteUtil } from './QuoteUtil';

// 一言接口返回结构（只声明用到的字段）
class HitokotoResp {
  hitokoto?: string;
  from?: string;
  from_who?: string;
}

export class QuoteItem {
  text: string;
  from: string;

  constructor(text: string = '', from: string = '') {
    this.text = text;
    this.from = from;
  }
}

// 每日一句：联网优先，失败静默回退本地语录；同一会话内同一天只请求一次
export class QuoteService {
  private static readonly API: string = 'https://v1.hitokoto.cn/?c=d&c=i&encode=json';
  private static readonly TIMEOUT: number = 4000;
  private static cachedDate: string = '';
  private static cached: QuoteItem | null = null;

  static async getDaily(dateStr: string): Promise<QuoteItem> {
    const key = dateStr.length > 0 ? dateStr : QuoteService.todayKey();
    if (key === QuoteService.cachedDate && QuoteService.cached !== null) {
      return QuoteService.cached;
    }
    const remote: QuoteItem | null = await QuoteService.fetchRemote();
    const result: QuoteItem = remote !== null
      ? remote
      : new QuoteItem(QuoteUtil.getDailyQuote(key), '');
    QuoteService.cachedDate = key;
    QuoteService.cached = result;
    return result;
  }

  private static async fetchRemote(): Promise<QuoteItem | null> {
    const request = http.createHttp();
    try {
      const response = await request.request(QuoteService.API, {
        method: http.RequestMethod.GET,
        connectTimeout: QuoteService.TIMEOUT,
        readTimeout: QuoteService.TIMEOUT,
        expectDataType: http.HttpDataType.STRING
      });
      if (response.responseCode !== 200) {
        return null;
      }
      const body: string | Object | ArrayBuffer = response.result;
      if (typeof body !== 'string') {
        return null;
      }
      const json: string = body.trim();
      if (json.length === 0) {
        return null;
      }
      const data: HitokotoResp = JSON.parse(json) as HitokotoResp;
      const rawText: string | undefined = data.hitokoto;
      if (typeof rawText !== 'string') {
        return null;
      }
      const text: string = rawText.trim();
      if (text.length === 0 || text.length > 60) {
        return null;
      }
      const author: string = QuoteService.cleanAuthor(data.from_who, 20);
      const source: string = author.length > 0 ? author : QuoteService.cleanAuthor(data.from, 20);
      return new QuoteItem(text, source);
    } catch (err) {
      return null;
    } finally {
      request.destroy();
    }
  }

  private static cleanAuthor(value: string | undefined, max: number): string {
    if (typeof value !== 'string') {
      return '';
    }
    const trimmed: string = value.trim();
    if (trimmed.length === 0) {
      return '';
    }
    return trimmed.length > max ? trimmed.substring(0, max) + '…' : trimmed;
  }

  private static todayKey(): string {
    const d = new Date();
    const m = d.getMonth() + 1 < 10 ? '0' + (d.getMonth() + 1) : '' + (d.getMonth() + 1);
    const day = d.getDate() < 10 ? '0' + d.getDate() : '' + d.getDate();
    return `${d.getFullYear()}-${m}-${day}`;
  }
}
