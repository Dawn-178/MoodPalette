import { promptAction, router } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { MoodService } from '../service/MoodService';
import {
  MoodRecord, MOOD_KEYS, getMoodLabel, getMoodColor, splitImages, joinImages
} from '../model/MoodEntity';
import { PermissionUtil } from '../utils/PermissionUtil';
import { StreakUtil } from '../utils/StreakUtil';
import { ImageUtil } from '../utils/ImageUtil';

const MAX_IMAGES: number = 3;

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
struct EditMoodPage {
  @State dateStr: string = '';
  @State recordId: number = 0;
  @State selectMood: string = 'happy';
  @State originalMood: string = 'happy';  // 编辑时锁定使用的原心情
  @State content: string = '';
  @State imageList: string[] = [];        // 已选图片，最多 MAX_IMAGES 张
  @State imageTick: number = 0;           // 图片列表每次变化自增，用于强制刷新缩略图
  @State saving: boolean = false;         // 保存进行中，防止重复点击
  @State deleting: boolean = false;       // 删除进行中，防止重复点击

  aboutToAppear(): void {
    const raw = router.getParams() as EditParams;
    if (raw !== undefined && raw !== null) {
      if (raw.dateStr !== undefined && raw.dateStr.length > 0) {
        this.dateStr = raw.dateStr;
      }
      if (raw.id !== undefined && raw.id > 0) {
        this.recordId = raw.id;
        if (raw.moodType !== undefined && raw.moodType.length > 0) {
          this.selectMood = raw.moodType;
          this.originalMood = raw.moodType;
        }
        if (raw.content !== undefined) {
          this.content = raw.content;
        }
        if (raw.imageUri !== undefined) {
          this.imageList = splitImages(raw.imageUri);
          this.imageTick += 1;
        }
      }
    }
    if (this.dateStr.length === 0) {
      const today = new Date();
      const m = today.getMonth() + 1;
      const d = today.getDate();
      this.dateStr = `${today.getFullYear()}-${m < 10 ? '0' + m : m}-${d < 10 ? '0' + d : d}`;
    }
  }

  // 是否为今天：今天新增叫「新增」，往日新增叫「补记」
  private isTodayDate(): boolean {
    const today = new Date();
    const m = today.getMonth() + 1;
    const d = today.getDate();
    return this.dateStr === `${today.getFullYear()}-${m < 10 ? '0' + m : m}-${d < 10 ? '0' + d : d}`;
  }

  // 是否晚于今天（YYYY-MM-DD 可直接按字典序比较）：未来的日子不能新增手账
  private isFutureDate(): boolean {
    const today = new Date();
    const m = today.getMonth() + 1;
    const d = today.getDate();
    const todayStr = `${today.getFullYear()}-${m < 10 ? '0' + m : m}-${d < 10 ? '0' + d : d}`;
    return this.dateStr.length > 0 && this.dateStr > todayStr;
  }

  // 新增模式且日期在未来：整页禁止保存（编辑未来日期的既有记录不受影响）
  private futureBlocked(): boolean {
    return this.recordId <= 0 && this.isFutureDate();
  }

  private pageTitle(): string {
    if (this.recordId > 0) {
      return '编辑手账';
    }
    if (this.isFutureDate()) {
      return '记录心情';
    }
    return this.isTodayDate() ? '记录今日心情' : '补记手账';
  }

  // 统一更新图片列表并触发界面刷新
  private applyImageList(next: string[]): void {
    this.imageList = next;
    this.imageTick += 1;
  }

  private async selectPhoto(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    const granted = await PermissionUtil.requestPhotoPermission(context);
    if (!granted) {
      promptAction.showToast({ message: '相册权限被拒绝，无法选择图片' });
      return;
    }
    // 沙箱图片不能直接作为预选项，用保存时记录的相册原图 URI 去预选；
    // 本次编辑中新选的相册临时图本身就可以直接预选
    const localOnes: string[] = [];
    const localOrigins: string[] = [];   // 与 localOnes 下标一一对应，空串表示没有来源记录
    const galleryOnes: string[] = [];
    this.imageList.forEach((u: string) => {
      if (ImageUtil.isLocalImage(context, u)) {
        localOnes.push(u);
        localOrigins.push(ImageUtil.getOriginUri(context, u));
      } else {
        galleryOnes.push(u);
      }
    });
    const remain = MAX_IMAGES - localOnes.length;
    if (remain <= 0) {
      promptAction.showToast({ message: `已有图片已达 ${MAX_IMAGES} 张上限，可先点 × 删除` });
      return;
    }
    const preselect: string[] = galleryOnes.slice();
    localOrigins.forEach((origin: string) => {
      if (origin.length > 0 && preselect.indexOf(origin) < 0) {
        preselect.push(origin);
      }
    });
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      // 预选的旧图也占选择器里的名额，所以上限要加上预选数量，最多不超过 MAX_IMAGES
      const limit = remain + preselect.length;
      options.maxSelectNumber = limit < MAX_IMAGES ? limit : MAX_IMAGES;
      if (preselect.length > 0) {
        options.preselectedUris = preselect.slice();
      }
      const result = await picker.select(options);
      if (result.photoUris !== undefined && result.photoUris.length > 0) {
        // 先保留已有沙箱图片；选择器返回的预选原图跳过（沙箱版已在列表里），
        // 本次新选的相册图追加进来，总数不超过上限
        const next: string[] = localOnes.slice();
        result.photoUris.forEach((u: string) => {
          if (localOrigins.indexOf(u) >= 0) {
            return;
          }
          if (next.indexOf(u) < 0 && next.length < MAX_IMAGES) {
            next.push(u);
          }
        });
        this.applyImageList(next);
      }
    } catch (err) {
      console.error('select photo failed: ' + JSON.stringify(err));
    }
  }

  private removeImage(index: number): void {
    if (index < 0 || index >= this.imageList.length) {
      return;
    }
    const next: string[] = this.imageList.slice();
    next.splice(index, 1);
    this.applyImageList(next);
  }

  // 删除前二次确认：展示情绪与当前内容摘要，用户点「删除」才真正执行
  private confirmDelete(): void {
    if (this.recordId <= 0 || this.deleting || this.saving) {
      return;
    }
    const text = this.content.trim();
    const summary = text.length === 0 ? '（无文字内容）'
      : (text.length > 16 ? text.substring(0, 16) + '…' : text);
    AlertDialog.show({
      title: '删除手账',
      message: `确定删除这条「${getMoodLabel(this.originalMood)}」手账吗？\n内容：${summary}\n删除后无法恢复。`,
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
          this.deleteRecord();
        }
      }
    });
  }

  private async deleteRecord(): Promise<void> {
    if (this.deleting || this.saving || this.recordId <= 0) {
      return;
    }
    this.deleting = true;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await MoodService.initDatabase(context);
      await MoodService.removeRecord(this.recordId);
      promptAction.showToast({ message: '已删除' });
      router.back();
    } catch (err) {
      console.error('deleteRecord failed: ' + JSON.stringify(err));
      promptAction.showToast({ message: '删除失败，请重试' });
    } finally {
      this.deleting = false;
    }
  }

  private async saveRecord(): Promise<void> {
    if (this.saving || this.deleting) {
      return;
    }
    // 兜底校验：无论从哪里进入，未来的日子都不允许新增手账
    if (this.futureBlocked()) {
      promptAction.showToast({ message: '这一天还没到，暂时不能记手账' });
      return;
    }
    if (this.content.trim().length === 0 && this.imageList.length === 0) {
      promptAction.showToast({ message: '写点内容或选张图片再保存吧' });
      return;
    }
    this.saving = true;
    const isEdit = this.recordId > 0;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      await MoodService.initDatabase(context);

      // 把相册临时 URI 复制到应用沙箱，数据库只保存沙箱路径，避免授权失效后图片打不开
      const saved = await ImageUtil.persistImages(context, this.imageList);
      const imageField = joinImages(saved.uris);
      const failTip = saved.failed > 0 ? `（${saved.failed} 张图片转存失败）` : '';

      // 编辑已有记录：只更新文字与图片，心情固定为原心情
      if (isEdit) {
        const record = new MoodRecord(this.recordId, this.dateStr, this.originalMood,
          this.content, imageField, 0);
        await MoodService.updateMoodRecord(record);
        promptAction.showToast({ message: '修改成功' + failTip });
        router.back();
        return;
      }

      // 新增：先看这一天是否已有记录，用于判断是不是“当天首次打卡”
      const existing = await MoodService.getDailyMood(this.dateStr);
      const record = new MoodRecord(0, this.dateStr, this.selectMood,
        this.content, imageField, new Date().getTime());
      await MoodService.saveMoodRecord(record);

      // 到这里记录已写入成功；连续打卡统计只影响提示文案，失败不能算成保存失败
      const today = this.isTodayDate();
      let doneMsg = today ? '保存成功' : '补记成功';
      if (existing.length === 0 && today) {
        try {
          const allRecords = await MoodService.getAllMoodRecords();
          const dates: string[] = [];
          allRecords.forEach((item: MoodRecord) => {
            dates.push(item.dateStr);
          });
          const info = StreakUtil.calc(dates);
          const badge = StreakUtil.getBadge(info.currentStreak);
          doneMsg = `打卡成功！已连续 ${info.currentStreak} 天，解锁「${badge.emoji} ${badge.name}」`;
        } catch (streakErr) {
          console.error('calc streak failed: ' + JSON.stringify(streakErr));
          doneMsg = '打卡成功！';
        }
      }
      promptAction.showToast({ message: doneMsg + failTip });
      router.back();
    } catch (err) {
      console.error('saveRecord failed: ' + JSON.stringify(err));
      promptAction.showToast({ message: isEdit ? '修改失败，请重试' : '保存失败，请重试' });
    } finally {
      this.saving = false;
    }
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          // 左侧固定宽度占位，保证中间标题始终居中
          Row() {
            Button('返回').onClick(() => { router.back(); })
          }
          .width(76).justifyContent(FlexAlign.Start)

          Text(this.pageTitle())
            .fontSize(22).fontWeight(FontWeight.Medium)
            .layoutWeight(1).textAlign(TextAlign.Center)

          // 右侧：仅编辑已有手账时显示「删除」，新增/补记的新手写页不显示
          Row() {
            if (this.recordId > 0) {
              Button('删除')
                .fontSize(14).height(32)
                .backgroundColor($r('app.color.danger_bg'))
                .fontColor($r('app.color.danger'))
                .enabled(!this.saving && !this.deleting)
                .onClick(() => { this.confirmDelete(); })
            }
          }
          .width(76).justifyContent(FlexAlign.End)
        }
        .width('92%').margin(12)

        Text(`日期：${this.dateStr}`)
          .fontSize(14).fontColor($r('app.color.text_tertiary')).width('92%')

        if (this.futureBlocked()) {
          Row() {
            Text('🔒 这一天还没到，等那天到了再来记录吧')
              .fontSize(13).fontColor($r('app.color.orange_accent'))
          }
          .width('92%').justifyContent(FlexAlign.Center).padding(10).margin({ top: 8 })
          .backgroundColor($r('app.color.surface_soft')).borderRadius(8)
        }

        if (this.recordId > 0) {
          // 编辑模式：心情只读展示，不可更改
          Text('心情（编辑时不可修改）')
            .width('92%').fontSize(16).margin({ top: 14, bottom: 6 })

          Row() {
            Circle({ width: 14, height: 14 }).fill(getMoodColor(this.originalMood))
            Text(getMoodLabel(this.originalMood))
              .fontSize(18).fontWeight(FontWeight.Medium).margin({ left: 8 })
            Text('🔒 已锁定')
              .fontSize(12).fontColor($r('app.color.text_faint'))
              .layoutWeight(1).textAlign(TextAlign.End)
          }
          .width('92%').padding(12).borderRadius(10)
          .backgroundColor($r('app.color.surface_soft'))
          .border({ width: 1, color: $r('app.color.border_soft') })
        } else {
          // 新增模式：可选 6 种情绪
          Text('选择情绪').width('92%').fontSize(16).margin({ top: 14, bottom: 6 })
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(MOOD_KEYS, (key: string) => {
              Button(getMoodLabel(key))
                .backgroundColor(this.selectMood === key
                  ? $r('app.color.btn_accent') : $r('app.color.chip_bg'))
                .fontColor($r('app.color.text_inverse'))
                .accessibilityText(`心情：${getMoodLabel(key)}${this.selectMood === key ? '，已选中' : ''}`)
                .margin({ right: 8, bottom: 8 })
                .onClick(() => { this.selectMood = key; })
            })
          }
          .width('92%')
        }

        TextArea({ text: this.content, placeholder: '写下今天的感受...' })
          .onChange((val: string) => { this.content = val; })
          .width('92%').height(120).margin(12)

        Button(`从相册选择图片（${this.imageList.length}/${MAX_IMAGES}）`)
          .width('92%')
          .onClick(() => { this.selectPhoto(); })

        if (this.imageList.length > 0) {
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
            ForEach(this.imageList, (uri: string, index: number) => {
              Stack({ alignContent: Alignment.TopEnd }) {
                Image(uri)
                  .width(96).height(96)
                  .objectFit(ImageFit.Cover)
                  .borderRadius(8)
                // 视觉仍是 22×22 圆点，外层用 44×44 透明按钮扩大点击区（不超出缩略图范围，避免误触相邻图片）
                Button() {
                  Stack({ alignContent: Alignment.TopEnd }) {
                    Text('×')
                      .fontSize(12)
                      .fontColor($r('app.color.text_inverse'))
                      .width(22).height(22)
                      .lineHeight(22)
                      .textAlign(TextAlign.Center)
                      .borderRadius(11)
                      .backgroundColor($r('app.color.image_close_bg'))
                      .margin({ right: 2, top: 2 })
                  }
                  .width('100%').height('100%')
                }
                .width(44).height(44)
                .padding(0)
                .borderRadius(22)
                .backgroundColor(Color.Transparent)
                .accessibilityText(`删除第 ${index + 1} 张图片`)
                .onClick(() => { this.removeImage(index); })
              }
              .width(96).height(96).margin({ right: 8, bottom: 8 })
            }, (uri: string, index: number) => this.imageTick + '_' + index + '_' + uri)
          }
          .width('92%').margin({ top: 12 })

          Text('点右上角 × 可删除该图片')
            .fontSize(12).fontColor($r('app.color.text_faint')).textAlign(TextAlign.Center)
            .width('92%').margin({ top: 2 })
        }

        Button(this.recordId > 0 ? '保存修改' : '保存手账')
          .width('80%').margin(20)
          .enabled(!this.saving && !this.deleting && !this.futureBlocked())
          .onClick(() => { this.saveRecord(); })
      }
      .width('100%').padding({ bottom: 20 })
    }
    .width('100%').height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
