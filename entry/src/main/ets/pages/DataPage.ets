import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService, RestoreResult } from '../service/MoodService';
import { MoodRecord, splitImages } from '../model/MoodEntity';
import { BackupUtil, ParseResult } from '../utils/BackupUtil';
import { FileUtil } from '../utils/FileUtil';
import { StatsUtil } from '../utils/StatsUtil';

@Entry
@Component
struct DataPage {
  @State totalRecords: number = 0;
  @State totalDays: number = 0;
  @State totalImages: number = 0;
  @State busy: boolean = false;
  @State replaceMode: boolean = false;
  @State lastMessage: string = '';

  // 首次进入先加载一次，避免 onPageShow 时机差异导致空白
  aboutToAppear(): void {
    this.loadStats();
  }

  onPageShow(): void {
    this.loadStats();
  }

  private async loadStats(): Promise<void> {
    try {
      await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
      const list = await MoodService.getAllMoodRecords();
      this.totalRecords = list.length;
      this.totalDays = StatsUtil.distinctDates(list).length;
      let imgs = 0;
      list.forEach((item: MoodRecord) => {
        imgs += splitImages(item.imageUri).length;
      });
      this.totalImages = imgs;
    } catch (err) {
      console.error('loadStats failed: ' + JSON.stringify(err));
    }
  }

  private async exportJson(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await MoodService.initDatabase(context);
      const list = await MoodService.getAllMoodRecords();
      const content = BackupUtil.buildJson(list);
      const fileName = 'MoodPalette_backup_' + BackupUtil.dateTag() + '.json';
      const uri = await FileUtil.saveText(context, fileName, content);
      if (uri.length === 0) {
        this.lastMessage = '已取消导出';
        return;
      }
      this.lastMessage = `已导出 JSON（${list.length} 条）：${fileName}`;
      promptAction.showToast({ message: 'JSON 导出成功' });
    } catch (err) {
      console.error('exportJson failed: ' + JSON.stringify(err));
      this.lastMessage = 'JSON 导出失败，请重试';
      promptAction.showToast({ message: 'JSON 导出失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  private async exportCsv(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await MoodService.initDatabase(context);
      const list = await MoodService.getAllMoodRecords();
      const content = BackupUtil.buildCsv(list);
      const fileName = 'MoodPalette_mood_' + BackupUtil.dateTag() + '.csv';
      const uri = await FileUtil.saveText(context, fileName, content);
      if (uri.length === 0) {
        this.lastMessage = '已取消导出';
        return;
      }
      this.lastMessage = `已导出 CSV（${list.length} 条）：${fileName}`;
      promptAction.showToast({ message: 'CSV 导出成功' });
    } catch (err) {
      console.error('exportCsv failed: ' + JSON.stringify(err));
      this.lastMessage = 'CSV 导出失败，请重试';
      promptAction.showToast({ message: 'CSV 导出失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  private async startRestore(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const text = await FileUtil.pickJsonText(context);
      if (text.length === 0) {
        this.lastMessage = '已取消恢复';
        return;
      }
      const parsed: ParseResult = BackupUtil.parseBackup(text);
      if (!parsed.ok) {
        this.lastMessage = parsed.message;
        promptAction.showToast({ message: parsed.message });
        return;
      }
      const records: MoodRecord[] = parsed.records;
      const modeText = this.replaceMode
        ? '覆盖恢复：会先清空当前所有手账'
        : '合并恢复：保留现有手账，自动跳过重复记录';
      AlertDialog.show({
        title: '确认恢复备份',
        message: `备份文件包含 ${records.length} 条记录。\n当前模式：${modeText}。\n是否继续？`,
        primaryButton: {
          value: '取消',
          action: () => {
            this.lastMessage = '已取消恢复';
          }
        },
        secondaryButton: {
          value: '确认恢复',
          action: () => {
            this.applyRestore(records, this.replaceMode);
          }
        }
      });
    } catch (err) {
      console.error('startRestore failed: ' + JSON.stringify(err));
      this.lastMessage = '读取备份失败，请重试';
      promptAction.showToast({ message: '读取备份失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  private async applyRestore(records: MoodRecord[], replace: boolean): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await MoodService.initDatabase(context);
      const result: RestoreResult = await MoodService.restoreRecords(records, replace);
      await this.loadStats();
      let msg = `恢复完成：新增 ${result.added} 条`;
      if (result.skipped > 0) {
        msg += `，跳过重复 ${result.skipped} 条`;
      }
      this.lastMessage = msg;
      promptAction.showToast({ message: msg });
    } catch (err) {
      console.error('applyRestore failed: ' + JSON.stringify(err));
      this.lastMessage = '恢复失败，请重试';
      promptAction.showToast({ message: '恢复失败，请重试' });
    } finally {
      this.busy = false;
    }
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        Row() {
          Button('返回').onClick(() => { router.back(); })
          Text('数据导出与备份')
            .fontSize(22).fontWeight(FontWeight.Medium)
            .layoutWeight(1).textAlign(TextAlign.Center)
        }
        .width('92%').margin({ top: 12 })

        // 当前数据概览：直接绑定 @State，保证异步加载后刷新
        Column() {
          Text('📦 当前数据')
            .fontSize(14).fontWeight(FontWeight.Medium).fontColor($r('app.color.primary'))
            .width('100%')
          Row() {
            Column() {
              Text(`${this.totalRecords} 条`)
                .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
              Text('手账记录')
                .fontSize(12).fontColor($r('app.color.text_hint')).margin({ top: 4 })
            }
            .layoutWeight(1)

            Column() {
              Text(`${this.totalDays} 天`)
                .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
              Text('覆盖天数')
                .fontSize(12).fontColor($r('app.color.text_hint')).margin({ top: 4 })
            }
            .layoutWeight(1)

            Column() {
              Text(`${this.totalImages} 张`)
                .fontSize(18).fontWeight(FontWeight.Bold).fontColor($r('app.color.text_primary'))
              Text('图片引用')
                .fontSize(12).fontColor($r('app.color.text_hint')).margin({ top: 4 })
            }
            .layoutWeight(1)
          }
          .width('100%').margin({ top: 10 })
        }
        .width('92%').padding(14).borderRadius(12)
        .backgroundColor($r('app.color.info_bg'))
        .border({ width: 1, color: $r('app.color.info_border') })

        // 导出
        Column({ space: 10 }) {
          Text('导出数据')
            .fontSize(16).fontWeight(FontWeight.Medium).width('100%')
          Text('JSON 文件可再次导入用于恢复；CSV 可用 Excel / WPS 打开查看。图片只保存相册路径引用，不包含图片文件本身。')
            .fontSize(12).fontColor($r('app.color.text_hint')).lineHeight(18).width('100%')
          Button('📄 导出 JSON（备份文件）')
            .width('100%')
            .enabled(!this.busy)
            .onClick(() => { this.exportJson(); })
          Button('📊 导出 CSV（表格查看）')
            .width('100%')
            .backgroundColor($r('app.color.btn_green'))
            .enabled(!this.busy)
            .onClick(() => { this.exportCsv(); })
        }
        .width('92%').padding(14).borderRadius(12)
        .backgroundColor($r('app.color.surface_soft'))
        .border({ width: 1, color: $r('app.color.border_soft') })

        // 恢复
        Column({ space: 10 }) {
          Text('恢复备份')
            .fontSize(16).fontWeight(FontWeight.Medium).width('100%')
          Row({ space: 8 }) {
            Button('合并恢复')
              .layoutWeight(1).height(36).fontSize(13)
              .backgroundColor(this.replaceMode
                ? $r('app.color.seg_inactive_bg') : $r('app.color.btn_blue'))
              .fontColor(this.replaceMode
                ? $r('app.color.text_secondary') : $r('app.color.text_inverse'))
              .onClick(() => { this.replaceMode = false; })
            Button('覆盖恢复')
              .layoutWeight(1).height(36).fontSize(13)
              .backgroundColor(this.replaceMode
                ? $r('app.color.danger_btn') : $r('app.color.seg_inactive_bg'))
              .fontColor(this.replaceMode
                ? $r('app.color.text_inverse') : $r('app.color.text_secondary'))
              .onClick(() => { this.replaceMode = true; })
          }
          .width('100%')

          Text(this.replaceMode
            ? '覆盖恢复：先清空当前所有手账，再写入备份中的记录。'
            : '合并恢复：保留现有手账，与备份中重复的记录会自动跳过。')
            .fontSize(12)
            .fontColor(this.replaceMode ? $r('app.color.danger_text') : $r('app.color.text_hint'))
            .lineHeight(18).width('100%')

          Button('📥 选择 JSON 备份文件并恢复')
            .width('100%')
            .backgroundColor($r('app.color.btn_orange'))
            .enabled(!this.busy)
            .onClick(() => { this.startRestore(); })

          if (this.lastMessage.length > 0) {
            Text(this.lastMessage)
              .fontSize(12).fontColor($r('app.color.text_secondary')).width('100%')
          }
        }
        .width('92%').padding(14).borderRadius(12)
        .backgroundColor($r('app.color.warm_bg'))
        .border({ width: 1, color: $r('app.color.warm_border') })
      }
      .width('100%').padding({ bottom: 24 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%').height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
