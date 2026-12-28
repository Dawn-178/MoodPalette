import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { MoodService } from '../service/MoodService';
import { MoodRecord, getMoodColor, getMoodLabel, splitImages } from '../model/MoodEntity';

class DetailParams {
  selectDate: string;
  constructor(selectDate: string) {
    this.selectDate = selectDate;
  }
}

class EditParams {
  dateStr: string;
  id: number;
  moodType: string;
  content: string;
  imageUri: string;

  constructor(dateStr: string, id: number = 0, moodType: string = '',
    content: string = '', imageUri: string = '') {
    this.dateStr = dateStr;
    this.id = id;
    this.moodType = moodType;
    this.content = content;
    this.imageUri = imageUri;
  }
}

@Entry
@Component
struct StatDetailPage {
  @State selectDate: string = '';
  @State dayRecords: MoodRecord[] = [];
  @State previewUri: string = '';   // 非空时显示全屏预览

  aboutToAppear(): void {
    const raw = router.getParams() as DetailParams;
    if (raw !== undefined && raw !== null) {
      if (raw.selectDate !== undefined && raw.selectDate.length > 0) {
        this.selectDate = raw.selectDate;
      }
    }
  }

  // 每次回到本页都重新加载，编辑/新增/补记后能看到最新内容
  onPageShow(): void {
    this.previewUri = '';
    this.loadData();
  }

  // 全屏预览时，系统返回键先关闭预览
  onBackPress(): boolean {
    if (this.previewUri.length > 0) {
      this.previewUri = '';
      return true;
    }
    return false;
  }

  private todayStr(): string {
    const today = new Date();
    const m = today.getMonth() + 1;
    const d = today.getDate();
    return `${today.getFullYear()}-${m < 10 ? '0' + m : m}-${d < 10 ? '0' + d : d}`;
  }

  private isToday(): boolean {
    return this.selectDate === this.todayStr();
  }

  // 晚于今天：未来的日子不能新增手账（YYYY-MM-DD 可直接按字典序比较）
  private isFuture(): boolean {
    return this.selectDate.length > 0 && this.selectDate > this.todayStr();
  }

  private async loadData(): Promise<void> {
    if (this.selectDate.length === 0) {
      return;
    }
    try {
      await MoodService.initDatabase(getContext(this) as common.UIAbilityContext);
      // 重新构造数组，配合 ForEach key 变化触发整块重绘
      const list = await MoodService.getDailyMood(this.selectDate);
      const copied: MoodRecord[] = [];
      list.forEach((item: MoodRecord) => {
        copied.push(new MoodRecord(item.id, item.dateStr, item.moodType,
          item.content, item.imageUri, item.createTime));
      });
      this.dayRecords = copied;
    } catch (err) {
      console.error('loadData failed: ' + JSON.stringify(err));
      promptAction.showToast({ message: '加载当日手账失败' });
    }
  }

  // 删除前二次确认：展示情绪与内容摘要，用户点「删除」才真正执行
  private confirmDelete(item: MoodRecord): void {
    const text = item.content.trim();
    const summary = text.length === 0 ? '（无文字内容）'
      : (text.length > 16 ? text.substring(0, 16) + '…' : text);
    AlertDialog.show({
      title: '删除手账',
      message: `确定删除这条「${getMoodLabel(item.moodType)}」手账吗？\n内容：${summary}\n删除后无法恢复。`,
      autoCancel: true,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: $r('app.color.danger'),
        action: () => {
          this.deleteItem(item.id);
        }
      }
    });
  }

  private async deleteItem(id: number): Promise<void> {
    try {
      await MoodService.removeRecord(id);
      promptAction.showToast({ message: '已删除' });
    } catch (err) {
      console.error('deleteItem failed: ' + JSON.stringify(err));
      promptAction.showToast({ message: '删除失败，请重试' });
    }
    await this.loadData();
  }

  private goEdit(item: MoodRecord): void {
    router.pushUrl({
      url: 'pages/EditMoodPage',
      params: new EditParams(item.dateStr, item.id, item.moodType, item.content, item.imageUri)
    });
  }

  // 新增/补记：进入新增模式的编辑页，日期取当前查看的那一天
  private goAddRecord(): void {
    // 未来的日子先拦截，不给进入新增页
    if (this.isFuture()) {
      promptAction.showToast({ message: '这一天还没到，暂时不能记手账' });
      return;
    }
    router.pushUrl({
      url: 'pages/EditMoodPage',
      params: new EditParams(this.selectDate)
    });
  }

  build() {
    Stack() {
      Scroll() {
        Column() {
          Row() {
            Button('返回日历').onClick(() => { router.back(); })
            Text(`【${this.selectDate}】手账详情`)
              .fontSize(18).fontWeight(FontWeight.Medium)
              .layoutWeight(1).margin({ left: 8 })
          }
          .width('92%').margin(10)

          // 今天叫「新增」，往日叫「补记」，未来的日子不可添加
          if (this.selectDate.length > 0) {
            if (this.isFuture()) {
              Row() {
                Text('🔒 这一天还没到，暂时不能记手账')
                  .fontSize(13).fontColor($r('app.color.text_tertiary'))
              }
              .width('92%').justifyContent(FlexAlign.Center).padding(10)
              .backgroundColor($r('app.color.surface_soft'))
              .borderRadius(8).margin({ bottom: 8 })
            } else {
              Button(this.isToday() ? '＋ 新增今日手账' : '＋ 补记当日手账')
                .width('92%').margin({ bottom: 8 })
                .onClick(() => { this.goAddRecord(); })
            }
          }

          Text('当日记录')
            .fontSize(16).fontWeight(FontWeight.Medium)
            .width('92%').margin({ top: 8, bottom: 6 })

          if (this.dayRecords.length === 0) {
            Text('当日暂无手账记录')
              .fontColor($r('app.color.text_hint')).margin(16)
          } else {
            ForEach(this.dayRecords, (item: MoodRecord) => {
              Column() {
                // 卡片底色为固定的浅色情绪色，文字统一用深色，深浅模式都清晰
                Text(getMoodLabel(item.moodType))
                  .fontSize(18).fontColor($r('app.color.on_mood'))
                if (item.content.length > 0) {
                  Text(item.content)
                    .fontSize(14).fontColor($r('app.color.on_mood')).margin(6)
                }
                if (item.imageUri.length > 0) {
                  Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
                    ForEach(splitImages(item.imageUri), (uri: string, index: number) => {
                      Image(uri)
                        .width(100).height(100)
                        .objectFit(ImageFit.Cover)
                        .borderRadius(8)
                        .margin({ right: 6, top: 6 })
                        .accessibilityText(`查看第 ${index + 1} 张图片大图`)
                        .onClick(() => { this.previewUri = uri; })
                    }, (uri: string, index: number) =>
                    item.id + '_' + index + '_' + uri + '_' + item.imageUri.length)
                  }
                  .width('100%').margin({ top: 2 })

                  Text('点击图片可放大预览')
                    .fontSize(11).fontColor($r('app.color.on_mood_sub')).textAlign(TextAlign.Center)
                    .width('100%').margin({ top: 4 })
                }
                Row() {
                  Button('编辑').fontSize(12)
                    .backgroundColor($r('app.color.mood_card_btn_bg'))
                    .fontColor($r('app.color.mood_card_btn_font'))
                    .margin({ right: 8 })
                    .onClick(() => { this.goEdit(item); })
                  Button('删除').fontSize(12)
                    .backgroundColor($r('app.color.mood_card_delete_bg'))
                    .fontColor($r('app.color.text_inverse'))
                    .onClick(() => { this.confirmDelete(item); })
                }
                .width('100%').justifyContent(FlexAlign.Center).margin({ top: 8 })
              }
              .width('92%').padding(12).borderRadius(10).margin({ bottom: 10 })
              .backgroundColor(getMoodColor(item.moodType))
            }, (item: MoodRecord) =>
            item.id + '|' + item.moodType + '|' + item.content + '|' + item.imageUri)
          }
        }
        .width('100%').padding({ bottom: 20 })
      }
      .width('100%').height('100%')
      .backgroundColor($r('app.color.page_bg'))

      // 全屏图片预览层
      if (this.previewUri.length > 0) {
        Column() {
          Row() {
            Text('图片预览').fontSize(14).fontColor($r('app.color.preview_text'))
            Blank()
            Button('退出全屏')
              .fontSize(13).height(30)
              .backgroundColor($r('app.color.preview_btn_bg'))
              .fontColor($r('app.color.preview_text'))
              .onClick(() => { this.previewUri = ''; })
          }
          .width('92%').margin({ top: 12, bottom: 8 })

          Image(this.previewUri)
            .width('100%').layoutWeight(1)
            .objectFit(ImageFit.Contain)
            .accessibilityText('图片预览，点击退出全屏')
            .onClick(() => { this.previewUri = ''; })

          Text('点击图片或空白处退出全屏')
            .fontSize(12).fontColor($r('app.color.preview_hint'))
            .margin({ bottom: 20, top: 10 })
        }
        .width('100%').height('100%')
        .backgroundColor($r('app.color.preview_bg'))
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .onClick(() => { this.previewUri = ''; })
      }
    }
    .width('100%').height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
