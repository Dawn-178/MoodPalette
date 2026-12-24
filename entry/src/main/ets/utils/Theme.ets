import { common } from '@kit.AbilityKit';

// 主题工具：页面配色统一走 color.json（base 浅色 / dark 深色由系统自动切换），
// 这里只处理 Canvas 等必须以字符串形式提供颜色的少数场景。
export class ThemeUtil {
  // 把 resourceManager 返回的 ARGB 数值（如 0xFFF2F3F5）转成 #RRGGBB
  static argbToHex(argb: number): string {
    let hex = (argb & 0xFFFFFF).toString(16);
    while (hex.length < 6) {
      hex = '0' + hex;
    }
    return '#' + hex;
  }

  // 按颜色资源名读取当前模式下的颜色字符串；失败时返回兜底值
  static colorString(context: common.Context, name: string, fallback: string): string {
    try {
      const argb: number = context.resourceManager.getColorByNameSync(name);
      return ThemeUtil.argbToHex(argb);
    } catch (err) {
      console.error('read color failed: ' + name + ' ' + JSON.stringify(err));
      return fallback;
    }
  }
}
