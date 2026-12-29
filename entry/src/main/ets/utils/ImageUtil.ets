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

// 沙箱图片与相册原始 URI 的对应关系，用于再次选图时预选
class OriginItem {
  sandbox: string = '';
  origin: string = '';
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

  // 取沙箱图片保存前的相册 URI；没有记录（旧数据 / 非沙箱图）时返回空串
  static getOriginUri(context: common.UIAbilityContext, sandboxUri: string): string {
    const name = ImageUtil.fileNameOf(sandboxUri);
    if (name.length === 0) {
      return '';
    }
    const items = ImageUtil.loadOrigins(context);
    for (let i = 0; i < items.length; i++) {
      if (items[i].sandbox === name) {
        return items[i].origin;
      }
    }
    return '';
  }

  // 把一张相册临时 URI 复制到沙箱，返回沙箱 URI（file:// 开头）
  // 已是沙箱图片或空串时原样返回；复制失败会抛异常，由调用方处理
  static async persistImage(context: common.UIAbilityContext, uri: string): Promise<string> {
    if (uri.length === 0 || ImageUtil.isLocalImage(context, uri)) {
      return uri;
    }
    const dir = ImageUtil.imageDir(context);
    if (!(await fileIo.access(dir))) {
      await fileIo.mkdir(dir);
    }
    const ext = ImageUtil.guessExt(uri);
    const stamp = new Date().getTime();
    const rand = Math.floor(Math.random() * 100000);
    const destPath = `${dir}/img_${stamp}_${rand}${ext}`;
    const srcFile: fileIo.File = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
    try {
      const dstFile: fileIo.File = await fileIo.open(destPath,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try {
        await fileIo.copyFile(srcFile.fd, dstFile.fd);
      } finally {
        await fileIo.close(dstFile);
      }
    } finally {
      await fileIo.close(srcFile);
    }
    return 'file://' + destPath;
  }

  // 批量转存：逐张复制，单张失败时保留原 URI 并计入 failed，保证保存流程不中断
  static async persistImages(context: common.UIAbilityContext, uris: string[]): Promise<PersistResult> {
    const out: string[] = [];
    let failed = 0;
    const added: OriginItem[] = [];
    for (let i = 0; i < uris.length; i++) {
      const source = uris[i];
      try {
        const saved = await ImageUtil.persistImage(context, source);
        out.push(saved);
        // 刚从相册复制到沙箱：记下来源，之后重开应用再选图时用来预选
        if (saved !== source && !ImageUtil.isLocalImage(context, source)) {
          const item = new OriginItem();
          item.sandbox = ImageUtil.fileNameOf(saved);
          item.origin = source;
          added.push(item);
        }
      } catch (err) {
        console.error('persist image failed: ' + JSON.stringify(err));
        out.push(source);
        failed += 1;
      }
    }
    if (added.length > 0) {
      ImageUtil.mergeOrigins(context, added);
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

  private static originsPath(context: common.UIAbilityContext): string {
    return ImageUtil.imageDir(context) + '/origins.json';
  }

  private static fileNameOf(uri: string): string {
    const clean = uri.split('?')[0];
    return clean.substring(clean.lastIndexOf('/') + 1);
  }

  private static loadOrigins(context: common.UIAbilityContext): OriginItem[] {
    const out: OriginItem[] = [];
    try {
      const path = ImageUtil.originsPath(context);
      if (!fileIo.accessSync(path)) {
        return out;
      }
      const text = fileIo.readTextSync(path);
      if (text.length === 0) {
        return out;
      }
      const parsed = JSON.parse(text) as OriginItem[];
      for (let i = 0; i < parsed.length; i++) {
        const item = parsed[i];
        if (item !== null && item !== undefined &&
          typeof item.sandbox === 'string' && typeof item.origin === 'string') {
          const copy = new OriginItem();
          copy.sandbox = item.sandbox;
          copy.origin = item.origin;
          out.push(copy);
        }
      }
    } catch (err) {
      console.error('load origins failed: ' + JSON.stringify(err));
    }
    return out;
  }

  private static saveOrigins(context: common.UIAbilityContext, items: OriginItem[]): void {
    try {
      const dir = ImageUtil.imageDir(context);
      if (!fileIo.accessSync(dir)) {
        fileIo.mkdirSync(dir);
      }
      const file = fileIo.openSync(ImageUtil.originsPath(context),
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(file.fd, JSON.stringify(items));
      } finally {
        fileIo.closeSync(file);
      }
    } catch (err) {
      console.error('save origins failed: ' + JSON.stringify(err));
    }
  }

  private static mergeOrigins(context: common.UIAbilityContext, added: OriginItem[]): void {
    const items = ImageUtil.loadOrigins(context);
    for (let i = 0; i < added.length; i++) {
      let idx = -1;
      for (let j = 0; j < items.length; j++) {
        if (items[j].sandbox === added[i].sandbox) {
          idx = j;
          break;
        }
      }
      if (idx >= 0) {
        items[idx].origin = added[i].origin;
      } else {
        items.push(added[i]);
      }
    }
    ImageUtil.saveOrigins(context, items);
  }
}
