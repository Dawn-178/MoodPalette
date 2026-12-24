import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';

export class PersistResult {
  uris: string[];
  failed: number;

  constructor(uris: string[] = [], failed: number = 0) {
    this.uris = uris;
    this.failed = failed;
  }
}

export class ImageUtil {
  // 应用沙箱图片目录：<filesDir>/images
  static imageDir(context: common.UIAbilityContext): string {
    return context.filesDir + '/images';
  }

  // 沙箱图片 URI 前缀：file://<filesDir>/images/
  static imageUriPrefix(context: common.UIAbilityContext): string {
    return 'file://' + ImageUtil.imageDir(context) + '/';
  }

  // 判断 URI 是否已经是沙箱内的图片
  static isLocalImage(context: common.UIAbilityContext, uri: string): boolean {
    return uri.startsWith(ImageUtil.imageUriPrefix(context));
  }

  // 把一张相册临时 URI 复制到沙箱，返回沙箱 URI（file:// 开头）
  // 已是沙箱图片或空串时原样返回；复制失败会抛异常，由调用方处理
  static async persistImage(context: common.UIAbilityContext, uri: string): Promise<string> {
    if (uri.length === 0 || ImageUtil.isLocalImage(context, uri)) {
      return uri;
    }
    const dir = ImageUtil.imageDir(context);
    if (!fileIo.accessSync(dir)) {
      fileIo.mkdirSync(dir);
    }
    const ext = ImageUtil.guessExt(uri);
    const stamp = new Date().getTime();
    const rand = Math.floor(Math.random() * 100000);
    const destPath = `${dir}/img_${stamp}_${rand}${ext}`;
    const srcFile = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    let dstFile: fileIo.File | null = null;
    try {
      dstFile = fileIo.openSync(destPath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      fileIo.copyFileSync(srcFile.fd, dstFile.fd);
    } finally {
      fileIo.closeSync(srcFile);
      if (dstFile !== null) {
        fileIo.closeSync(dstFile);
      }
    }
    return 'file://' + destPath;
  }

  // 批量转存：逐张复制，单张失败时保留原 URI 并计入 failed，保证保存流程不中断
  static async persistImages(context: common.UIAbilityContext, uris: string[]): Promise<PersistResult> {
    const out: string[] = [];
    let failed = 0;
    for (let i = 0; i < uris.length; i++) {
      try {
        const saved = await ImageUtil.persistImage(context, uris[i]);
        out.push(saved);
      } catch (err) {
        console.error('persist image failed: ' + JSON.stringify(err));
        out.push(uris[i]);
        failed += 1;
      }
    }
    return new PersistResult(out, failed);
  }

  // 从 URI 里推断扩展名，识别不了默认 .jpg（copyFile 按字节复制，不影响内容）
  private static guessExt(uri: string): string {
    const clean = uri.split('?')[0];
    const name = clean.substring(clean.lastIndexOf('/') + 1);
    const dot = name.lastIndexOf('.');
    if (dot > 0 && dot < name.length - 1) {
      const ext = name.substring(dot).toLowerCase();
      if (ext === '.jpg' || ext === '.jpeg' || ext === '.png' || ext === '.webp' ||
        ext === '.heic' || ext === '.gif' || ext === '.bmp') {
        return ext;
      }
    }
    return '.jpg';
  }
}
