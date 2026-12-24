// 空状态引导卡片：新用户还没有任何手账时显示，点击按钮一键去记一笔
@Component
export struct EmptyGuide {
  title: string = '还没有手账';
  desc: string = '点这里记一笔，写下今天的心情吧';
  actionText: string = '＋ 记一笔';
  onAction: () => void = () => {
  };

  build() {
    Column() {
      Text('🎨').fontSize(42)
      Text(this.title)
        .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#333333')
        .margin({ top: 10 })
      Text(this.desc)
        .fontSize(13).fontColor('#888888').lineHeight(20)
        .textAlign(TextAlign.Center).margin({ top: 6 })
      Button(this.actionText)
        .fontSize(15).height(40)
        .padding({ left: 26, right: 26 })
        .backgroundColor('#42A5F5')
        .margin({ top: 14 })
        .onClick(() => {
          this.onAction();
        })
    }
    .width('92%')
    .padding({ top: 22, bottom: 22, left: 16, right: 16 })
    .borderRadius(14)
    .backgroundColor('#F3F8FF')
    .border({ width: 1, color: '#DCEAFB' })
    .margin({ bottom: 8 })
  }
}
