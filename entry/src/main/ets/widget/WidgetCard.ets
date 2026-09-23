/**
 * WidgetCard.ets - 天气服务卡片 UI（2*2）
 *
 * 【展示内容】当前城市 + 实时温度 + 天气文案 + 天气图标
 * 【数据来源】formBindingData 推送的数据（键名与 WidgetManager.buildFormData 一致）
 * 【交互】
 * - 点击卡片：postCardAction 打开 App 首页
 * - 点"刷新"：postCardAction message 动作 → EntryFormAbility.onFormEvent 拉取最新天气
 * 【说明】postCardAction 是卡片页全局函数（无需 import），官方文档示例均直接调用
 */

@Entry
@Component
struct WidgetCard {
  @LocalStorageProp('city') city: string = '--';
  @LocalStorageProp('temp') temp: string = '--';
  @LocalStorageProp('weather') weather: string = '--';
  @LocalStorageProp('icon') icon: string = '';

  build() {
    Column() {
      // 顶部：城市 + 刷新
      Row() {
        Text(this.city)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Blank()
        Text('刷新')
          .fontSize(10)
          .fontColor('#E6FFFFFF')
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .backgroundColor('#33FFFFFF')
          .borderRadius(8)
          .onClick(() => {
            postCardAction(this, {
              action: 'message',
              params: { refresh: true }
            });
          })
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10 })

      // 中部：温度 + 天气图标
      Row() {
        Text(this.temp)
          .fontSize(34)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .maxLines(1)
        if (this.icon && this.icon.length > 0) {
          Image($rawfile(this.icon))
            .width(36)
            .height(36)
            .objectFit(ImageFit.Contain)
            .margin({ left: 8 })
        }
      }
      .width('100%')
      .padding({ left: 12, top: 2 })
      .alignItems(VerticalAlign.Center)

      // 底部：天气文案
      Text(this.weather)
        .fontSize(12)
        .fontColor('#E6FFFFFF')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .padding({ left: 12, right: 12, top: 2, bottom: 10 })
    }
    .width('100%')
    .height('100%')
    .borderRadius(16)
    .backgroundColor('#0A3EB8')
    .onClick(() => {
      postCardAction(this, {
        action: 'router',
        abilityName: 'EntryAbility',
        params: { targetPage: 'pages/Index' }
      });
    })
  }
}
