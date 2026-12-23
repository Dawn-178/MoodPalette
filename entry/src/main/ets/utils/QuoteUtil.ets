// 每日一句 / 随机鼓励语
const QUOTES: string[] = [
  '今天也要好好爱自己，慢慢来，一切都会好起来的。',
  '允许自己休息，休息不是放弃，是为了走更远的路。',
  '你不必每天都闪闪发光，偶尔阴天也没关系。',
  '记录下此刻的心情，就已经是在认真生活了。',
  '把大目标拆成小事，今天先完成一件就很好。',
  '难过的时候不用急着变好，先抱抱自己。',
  '你比自己以为的更坚强，也比昨天更懂自己。',
  '深呼吸，慢慢来，时间会把答案带来。',
  '平凡的日子里，也藏着很多值得开心的小事。',
  '别和昨天的自己比较太久，看看今天走了多少步。',
  '情绪没有好坏，它们只是在提醒你内心的需要。',
  '写下来的烦恼会变轻，说出口的委屈会变淡。',
  '每一天都是新的开始，你随时可以重新出发。',
  '记得喝水、记得吃饭、记得早点睡觉。',
  '不用讨好所有人，先让自己心里舒服一点。',
  '你已经做得很好了，给自己一点掌声吧。',
  '阳光会照进来的，你只要再等一小会儿。',
  '坏天气会过去，你的好心情也会回来。',
  '把注意力放回自己身上，你值得被温柔对待。',
  '慢一点没关系，方向对了就好。',
  '今天的努力，会在未来的某天悄悄回报你。',
  '愿你被这个世界温柔以待，也学会温柔待己。',
  '累了就停下来看看风景，路不会跑掉。',
  '此刻的你，已经很棒了。'
];

export class QuoteUtil {
  // 按日期取固定一句：同一天不变，不同天自动轮换
  static getDailyQuote(dateStr: string): string {
    if (QUOTES.length === 0) {
      return '';
    }
    const key = dateStr.length > 0 ? dateStr : QuoteUtil.fallbackKey();
    let hash = 0;
    for (let i = 0; i < key.length; i++) {
      hash = (hash * 31 + key.charCodeAt(i)) % 1000003;
    }
    return QUOTES[hash % QUOTES.length];
  }

  // 随机一句
  static getRandomQuote(): string {
    if (QUOTES.length === 0) {
      return '';
    }
    return QUOTES[Math.floor(Math.random() * QUOTES.length)];
  }

  static count(): number {
    return QUOTES.length;
  }

  private static fallbackKey(): string {
    const d = new Date();
    return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
  }
}
