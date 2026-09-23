/**
 * MessageBubble.ets - 聊天消息气泡组件
 *
 * 【文件作用】
 * AI 对话页面中每条消息的 UI 组件，根据消息角色（用户/AI）显示不同样式：
 * - 用户消息：右侧蓝色气泡，白色文字
 * - AI 消息：左侧白色气泡，深色文字 + 语音播报按钮
 *
 * 【装饰器说明】
 * - @ObjectLink：接收父组件传入的 ChatMessage 对象，对象属性变化时自动刷新
 * - @Prop：接收父组件传入的简单类型（布尔值），单向绑定
 *
 * 【语音播报按钮】
 * AI 消息下方有一个小喇叭图标按钮，点击触发 onTogglePlay 回调，
 * 由父组件（ChatPage）处理语音播报的开始/停止逻辑。
 */

import { ChatMessage, Role } from '../model/ChatModel';

@Component
export struct MessageBubble {
  // 消息对象（@ObjectLink 监听对象内部属性变化，流式输出时 content 变化自动刷新）
  @ObjectLink msg: ChatMessage;
  // 是否正在播报此消息（控制喇叭图标颜色）
  @Prop isPlaying: boolean = false;
  // 是否显示语音播报按钮（由设置页的"语音播报"开关控制）
  @Prop showSpeakButton: boolean = true;
  // 点击播报按钮的回调
  onTogglePlay: () => void = () => {};

  /**
   * 判断是否为用户消息
   */
  private isUserMessage(): boolean {
    return this.msg.role === Role.USER;
  }

  build() {
    Row() {
      // ---------- 用户消息：右对齐，蓝色气泡 ----------
      if (this.isUserMessage()) {
        Blank(); // 左侧空白，把气泡推到右边
        Column() {
          Text(this.msg.content)
            .fontSize(16)
            .fontColor('#FFFFFF') // 白色文字
            .maxLines(100)
            .textAlign(TextAlign.Start)
        }
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor($r('app.color.user_bubble')) // 蓝色背景（深浅色模式下自动适配）
        .borderRadius(14)
        .constraintSize({ maxWidth: '72%' }) // 最大宽度72%，避免占满整行
        .margin({ left: 8 })
        .alignItems(HorizontalAlign.Start)
      }
      // ---------- AI 消息：左对齐，白色气泡 + 播报按钮 ----------
      else {
        Column() {
          // 消息内容
          Text(this.msg.content)
            .fontSize(16)
            .fontColor($r('app.color.text_primary')) // 深色文字（深浅色模式下自动适配）
            .maxLines(100)
            .textAlign(TextAlign.Start)
            .margin({ bottom: 6 })
          // 语音播报按钮（只有小喇叭图标，没有文字）
          if (this.showSpeakButton) {
            Row() {
              SymbolGlyph($r('sys.symbol.speaker_wave_1'))
                .fontSize(15)
                // 正在播报时蓝色，否则灰色（深浅色模式下自动适配）
                .fontColor([this.isPlaying ? $r('app.color.brand_blue') : $r('app.color.text_secondary')])
            }
            .alignItems(VerticalAlign.Center)
            .padding(6)
            .borderRadius(10)
            // 正在播报时浅蓝色背景，否则浅灰背景（深浅色模式下自动适配）
            .backgroundColor(this.isPlaying ? $r('app.color.brand_blue_light') : $r('app.color.input_bg'))
            .onClick(() => {
              this.onTogglePlay(); // 触发父组件的播报逻辑
            })
          }
        }
        .padding({ left: 14, right: 14, top: 12, bottom: 10 })
        .backgroundColor($r('app.color.ai_bubble')) // 白色背景（深浅色模式下自动适配）
        .borderRadius(14)
        .constraintSize({ maxWidth: '72%' })
        .margin({ right: 8 })
        .alignItems(HorizontalAlign.Start)

        Blank(); // 右侧空白，把气泡推到左边
      }
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 6, bottom: 6 })
    .alignItems(VerticalAlign.Top)
  }
}
