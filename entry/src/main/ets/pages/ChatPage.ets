/**
 * ChatPage.ets - AI 交互页面
 *
 * 【页面功能】
 * 1. 顶部天气卡片：显示当前城市天气（从 AppStorage 读取首页发布的快照）
 * 2. 消息列表：显示用户和 AI 的对话消息（流式输出）
 * 3. 输入框：文字输入 + 语音输入
 * 4. 语音播报：AI 回复可点击喇叭图标朗读
 * 5. 天气上下文：自动把当前天气（含未来几天预报）注入 AI 提示词
 * 6. 回答模式：简洁（15字以内）/ 详细（50-300字），从设置读取
 *
 * 【核心数据流】
 * 用户输入/语音识别 → sendMessage()
 *   → buildUserPrompt() 拼接（回答模式 + 天气上下文 + 用户问题）
 *   → KimiApiService.sendMessage() 发送给 AI
 *   → onToken 回调：逐字追加到消息 content（@Observed 触发 UI 刷新）
 *   → onComplete：消息状态设为 COMPLETE
 *   → 自动播报（如果设置开启）
 *
 * 【天气上下文注入】
 * @StorageLink('weatherData') 绑定首页发布的天气快照
 * buildWeatherContext() 把快照转成文本，包含：
 * - 当前天气（温度、体感、湿度、风力）
 * - 天气预警
 * - 未来5天预报（日期、天气、温度范围）
 *
 * 【语音功能】
 * - ASR：点击麦克风按钮，VoiceService.startListening() 开始录音识别
 * - TTS：点击消息气泡的喇叭按钮，VoiceService.speak() 朗读回复
 * - 自动播报：设置开启时，AI 回复完成后自动朗读
 */

import { Constants } from '../common/Constants';
import { ChatMessage, Role, MessageStatus, IApiMessage } from '../model/ChatModel';
import { WeatherSnapshot } from '../model/WeatherModels';
import { KimiApiService } from '../service/KimiApi';
import { VoiceService } from '../service/VoiceService';
import { WeatherUtils } from '../utils/WeatherUtils';
import { MessageBubble } from '../components/MessageBubble';
import { common } from '@kit.AbilityKit';

@Component
export struct ChatPage {
  onBack: () => void = () => {};

  @StorageProp('settings_tempUnit') tempUnit: string = 'c';
  @StorageProp('settings_voiceInput') voiceInputOn: boolean = true;
  @StorageProp('settings_autoSpeak') autoSpeak: boolean = false;
  @StorageProp('settings_voiceSpeak') voiceSpeak: boolean = true;
  @StorageProp('settings_aiMode') aiMode: string = 'concise';
  @StorageLink('weatherData') weatherSnap: WeatherSnapshot | null = null;

  @State messages: ChatMessage[] = [];
  @State inputText: string = '';
  @State isLoading: boolean = false;
  @State asrListening: boolean = false;
  @State playingMsgId: string = '';
  private scroller: Scroller = new Scroller();
  private kimiService: KimiApiService = new KimiApiService();

  aboutToAppear(): void {
    const voice: VoiceService = VoiceService.getInstance();
    voice.init(this.getUIContext().getHostContext() as common.UIAbilityContext);
    voice.onAsrResult = (text: string) => {
      this.inputText = text;
    };
    voice.onAsrListeningChange = (listening: boolean) => {
      this.asrListening = listening;
    };
    voice.onTtsPlayingChange = (playing: boolean) => {
      if (!playing) {
        this.playingMsgId = '';
      }
    };
    // 欢迎语
    if (this.messages.length === 0) {
      this.messages = [new ChatMessage(Role.ASSISTANT, '你好！我是你的天气生活助手，可以问我任何关于当前天气的问题～')];
    }
  }

  aboutToDisappear(): void {
    VoiceService.getInstance().shutdown();
  }

  // ---------- 提示词构建：今天天气 + 用户输入 ----------

  private buildWeatherContext(): string {
    const snap: WeatherSnapshot | null = this.weatherSnap;
    if (!snap) {
      return '暂无天气数据';
    }
    let s: string = '今天是' + snap.dateText + '，' + snap.city + '的天气：' + snap.weather +
      '，当前温度' + WeatherUtils.formatTemp(snap.temperature, this.tempUnit) +
      '，体感温度' + WeatherUtils.formatTemp(snap.feelsLike, this.tempUnit) +
      '，湿度' + snap.humidity + '%' +
      '，' + (snap.windDirection || '') + (snap.windPower || '');
    if (snap.alarms && snap.alarms.length > 0) {
      s = s + '。当前有天气预警：';
      for (let i = 0; i < snap.alarms.length; i++) {
        s = s + snap.alarms[i].title + '；';
      }
    }
    // 未来几天天气预报
    if (snap.daily && snap.daily.length > 0) {
      s = s + '。未来几天天气预报：';
      const maxDays: number = Math.min(snap.daily.length, 5); // 最多取5天
      for (let i = 0; i < maxDays; i++) {
        const day = snap.daily[i];
        const dayLabel: string = i === 0 ? '今天' : (i === 1 ? '明天' : (i === 2 ? '后天' : day.week || (day.date || '')));
        s = s + dayLabel + day.weather_day +
          WeatherUtils.formatTempRange(day.temp_max, day.temp_min, this.tempUnit);
        if (i < maxDays - 1) {
          s = s + '；';
        }
      }
    }
    return s;
  }

  private buildUserPrompt(input: string): string {
    // AI 回答模式作为前缀注入提示词
    const modePrefix: string = this.aiMode === 'detailed'
      ? '请用详细的方式回答，展开说明原因、细节和具体建议，50到300字左右，可以分点说明。'
      : '请用最简洁的方式回答，严格控制在15字以内，只说核心结论，不要任何展开和解释。';
    return modePrefix + '\n\n今天的天气：' + this.buildWeatherContext() + '\n\n用户提问：' + input;
  }

  // ---------- 发送 ----------

  private sendMessage(): void {
    const text = this.inputText.trim();
    if (text.length === 0 || this.isLoading) {
      return;
    }

    const userMsg: ChatMessage = new ChatMessage(Role.USER, text);
    const aiMsg: ChatMessage = new ChatMessage(Role.ASSISTANT, '', MessageStatus.STREAMING);

    this.messages = [...this.messages, userMsg, aiMsg];
    this.inputText = '';
    this.isLoading = true;
    this.scrollToBottom();

    // 聊天列表只显示用户原话，提示词在内部拼接（天气上下文 + 用户输入）
    const apiMessages: IApiMessage[] = [
      { role: Role.SYSTEM, content: Constants.AI_SYSTEM_PROMPT },
      { role: Role.USER, content: this.buildUserPrompt(text) }
    ];

    this.kimiService.sendMessage(
      apiMessages,
      (token: string) => {
        aiMsg.content += token;
        this.scrollToBottom();
      },
      () => {
        aiMsg.status = MessageStatus.COMPLETE;
        this.isLoading = false;
        this.scrollToBottom();
        // 自动播报：设置开启时生成完直接朗读
        if (this.autoSpeak && aiMsg.content.length > 0) {
          this.playingMsgId = aiMsg.id;
          VoiceService.getInstance().speak(aiMsg.content);
        }
      },
      (err: string) => {
        aiMsg.status = MessageStatus.ERROR;
        aiMsg.content = '❌ ' + err;
        this.isLoading = false;
      }
    );
  }

  private scrollToBottom(): void {
    setTimeout(() => {
      const lastIndex: number = this.messages.length - 1;
      if (lastIndex >= 0) {
        this.scroller.scrollToIndex(lastIndex, false, ScrollAlign.END);
      }
    }, 50);
  }

  private clearConversation(): void {
    this.kimiService.cancel();
    this.isLoading = false;
    this.messages = [];
  }

  // 语音输入：受设置页开关控制
  private toggleVoiceInput(): void {
    if (!this.voiceInputOn) {
      try {
        this.getUIContext().getPromptAction().showToast({ message: '请在设置栏开启语音输入' });
      } catch (e) {
        // 忽略
      }
      return;
    }
    const voice: VoiceService = VoiceService.getInstance();
    if (this.asrListening) {
      voice.stopListening();
    } else {
      voice.startListening();
    }
  }

  private togglePlay(msg: ChatMessage): void {
    const voice: VoiceService = VoiceService.getInstance();
    if (this.playingMsgId === msg.id) {
      voice.stopSpeak();
      this.playingMsgId = '';
    } else {
      if (!msg.content || msg.content.length === 0) {
        return;
      }
      this.playingMsgId = msg.id;
      voice.speak(msg.content);
    }
  }

  // ============ UI ============

  build() {
    Column() {
      this.Header();
      this.WeatherBanner();
      this.MessageList();
      this.InputBar();
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }

  @Builder
  Header() {
    Row() {
      Text('AI交互')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .textAlign(TextAlign.Start)
    }
    .width('100%')
    .height(52)
    .padding({ left: 20, right: 16 })
    .backgroundColor($r('app.color.card_bg'))
    .alignItems(VerticalAlign.Center)
  }

  // 顶部天气卡片：精简版（与首页风格一致，更短更紧凑）
  @Builder
  WeatherBanner() {
    if (this.weatherSnap) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        // 右下角装饰圆
        Column()
          .width(80)
          .height(80)
          .borderRadius(40)
          .backgroundColor('rgba(255,255,255,0.3)')
          .margin({ right: -20, bottom: -25 })

        Column() {
          Row() {
            // 左侧：温度 + 天气
            Column() {
              Row() {
                Text(this.tempUnit === 'f'
                  ? Math.round(WeatherUtils.celsiusToFahrenheit(this.weatherSnap.temperature)).toString()
                  : Math.round(this.weatherSnap.temperature).toString())
                  .fontSize(36)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.weather_card_temp'))
                Text(this.tempUnit === 'f' ? '°F' : '°C')
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.weather_card_temp'))
                  .margin({ top: 6 })
                Text(this.weatherSnap.weather)
                  .fontSize(14)
                  .fontColor($r('app.color.weather_card_text'))
                  .margin({ left: 10 })
              }
              .alignItems(VerticalAlign.Top)

              Text(this.weatherSnap.city)
                .fontSize(12)
                .fontColor($r('app.color.weather_card_metric'))
                .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            // 右侧：天气图标
            Image($rawfile(WeatherUtils.getWeatherImagePath(this.weatherSnap.weatherIcon)))
              .width(52)
              .height(52)
              .objectFit(ImageFit.Contain)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          // 底部三指标（紧凑一行）
          Row() {
            Image($rawfile('image/温度.png'))
              .width(14)
              .height(14)
              .objectFit(ImageFit.Contain)
              .margin({ right: 3 })
            Text('体感' + WeatherUtils.formatTemp(this.weatherSnap.feelsLike, this.tempUnit))
              .fontSize(11)
              .fontColor($r('app.color.weather_card_metric'))
              .margin({ right: 12 })

            Image($rawfile('image/湿度.png'))
              .width(14)
              .height(14)
              .objectFit(ImageFit.Contain)
              .margin({ right: 3 })
            Text('湿度' + this.weatherSnap.humidity + '%')
              .fontSize(11)
              .fontColor($r('app.color.weather_card_metric'))
              .margin({ right: 12 })

            Image($rawfile('image/风向.png'))
              .width(14)
              .height(14)
              .objectFit(ImageFit.Contain)
              .margin({ right: 3 })
            Text(this.weatherSnap.windPower || '')
              .fontSize(11)
              .fontColor($r('app.color.weather_card_metric'))
          }
          .width('100%')
          .margin({ top: 8 })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      }
      .width('100%')
      .linearGradient({
        angle: 135,
        colors: [
          [$r('app.color.weather_card_grad_start'), 0.0],
          [$r('app.color.weather_card_grad_end'), 1.0]
        ]
      })
      .borderRadius(16)
      .margin({ left: 12, right: 12, top: 10 })
    } else {
      Row() {
        Text('正在同步首页天气...')
          .fontSize(13)
          .fontColor($r('app.color.text_tertiary'))
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 12, bottom: 12 })
      .borderRadius(14)
      .backgroundColor($r('app.color.card_bg'))
      .margin({ left: 12, right: 12, top: 10 })
      .justifyContent(FlexAlign.Center)
    }
  }

  @Builder
  MessageList() {
    List({ space: 2, scroller: this.scroller }) {
      ForEach(this.messages, (msg: ChatMessage) => {
        ListItem() {
          MessageBubble({
            msg: msg,
            isPlaying: msg.id === this.playingMsgId,
            showSpeakButton: this.voiceSpeak,
            onTogglePlay: () => {
              this.togglePlay(msg);
            }
          })
        }
      }, (msg: ChatMessage) => msg.id)
    }
    .width('100%')
    .layoutWeight(1)
    .scrollBar(BarState.Off)
    .alignListItem(ListItemAlign.Start)
    .margin({ top: 6, bottom: 6 })
  }

  @Builder
  InputBar() {
    Row() {
      Stack() {
        Image(this.asrListening ? $rawfile('image/语音.png') : $rawfile('image/语音un.png'))
          .width(26)
          .height(26)
      }
        .padding(7)
        .margin({ right: 6 })
        .accessibilityText(this.asrListening ? '停止语音输入' : '语音输入')
        .onClick(() => {
          this.toggleVoiceInput();
        })

      TextInput({ placeholder: '输入你的问题...', text: this.inputText })
        .layoutWeight(1)
        .height(42)
        .backgroundColor($r('app.color.input_bg'))
        .borderRadius(21)
        .padding({ left: 16, right: 16 })
        .fontSize(15)
        .enabled(!this.isLoading && !this.asrListening)
        .onChange((value: string) => {
          this.inputText = value;
        })
        .onSubmit(() => {
          this.sendMessage();
        })

      Button('发送')
        .height(42)
        .margin({ left: 8 })
        .padding({ left: 16, right: 16 })
        .fontSize(15)
        .fontColor('#FFFFFF')
        // 有输入且非加载中：绿色可点击；否则灰色禁用
        .backgroundColor(this.inputText.trim().length > 0 && !this.isLoading ? '#07C160' : '#CCCCCC')
        .enabled(this.inputText.trim().length > 0 && !this.isLoading)
        .onClick(() => {
          this.sendMessage();
        })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 12 })
    .backgroundColor($r('app.color.card_bg'))
    .alignItems(VerticalAlign.Center)
  }
}
