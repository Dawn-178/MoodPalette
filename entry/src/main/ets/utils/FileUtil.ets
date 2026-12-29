import { common } from '@kit.AbilityKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';

export class FileUtil {
  // 拉起系统保存界面，把文本写入用户选定的文件；用户取消返回 ''
  static async saveText(context: common.UIAbilityContext, fileName: string, content: string): Promise<string> {
    const docPicker = new picker.DocumentViewPicker(context);
    const options = new picker.DocumentSaveOptions();
    options.newFileNames = [fileName];
    const uris: Array<string> = await docPicker.save(options);
    if (uris === undefined || uris.length === 0 || uris[0].length === 0) {
      return '';
    }
    const file: fileIo.File = await fileIo.open(uris[0], fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      await fileIo.write(file.fd, content);
    } finally {
      await fileIo.close(file);
    }
    return uris[0];
  }

  // 拉起系统文件选择界面读取一个 JSON 文本；用户取消返回 ''
  static async pickJsonText(context: common.UIAbilityContext): Promise<string> {
    const docPicker = new picker.DocumentViewPicker(context);
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    options.fileSuffixFilters = ['JSON 备份|.json'];
    const uris: Array<string> = await docPicker.select(options);
    if (uris === undefined || uris.length === 0 || uris[0].length === 0) {
      return '';
    }
    const file = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
    try {
      const stat = fileIo.statSync(file.fd);
      const buf = new ArrayBuffer(stat.size);
      const len = fileIo.readSync(file.fd, buf);
      const decoder = util.TextDecoder.create('utf-8');
      return decoder.decodeToString(new Uint8Array(buf, 0, len));
    } finally {
      fileIo.closeSync(file);
    }
  }
}
