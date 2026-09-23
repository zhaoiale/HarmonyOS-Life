/**
 * SettingsPage.ets - 设置页面
 *
 * 【页面功能】
 * 提供应用的各项设置项，包括：
 * 1. 语音输入开关：是否启用语音识别输入
 * 2. 自动播报开关：AI 回复后是否自动朗读
 * 3. 预警通知开关：有天气预警时是否推送通知栏通知
 * 4. AI 回答模式：简洁（15字以内）/ 详细（50-300字）
 * 5. 温度单位：摄氏度°C / 华氏度°F
 *
 * 【数据持久化】
 * 设置变更时调用 PreferencesHelper.updateBool/updateString：
 * - 写入 Preferences（磁盘持久化，应用重启不丢失）
 * - 更新 AppStorage（内存全局状态，所有页面立即生效）
 *
 * 【选择器实现】
 * 使用 Stack 自定义弹窗实现选择列表（AI模式、温度单位）：
 * - 点击设置项 → 显示半透明遮罩 + 底部弹出选择列表
 * - 点击选项 → 更新设置 + 关闭弹窗
 * - 点击遮罩 → 关闭弹窗
 * 之所以不用系统 ActionSheet，是因为该 API 版本的 SheetInfo 要求 action 必填，
 * 且点击选项的回调在某些设备上不触发，所以改用自定义弹窗更稳定。
 *
 * 【状态同步】
 * aboutToAppear 时从 AppStorage 读取当前设置（@StorageLink 自动同步）
 * 页面显示的设置值始终与全局状态一致。
 */

import { Constants } from '../common/Constants';
import { PreferencesHelper } from '../common/PreferencesHelper';
import { ConfigurationConstant, common } from '@kit.AbilityKit';

@Component
export struct SettingsPage {
  @State voiceInput: boolean = true;
  @State autoSpeak: boolean = false;
  @State voiceSpeak: boolean = true;
  @State alertNotify: boolean = true;
  @State aiMode: string = 'concise';
  @State tempUnit: string = 'c';
  @State themeMode: string = 'auto';

  @State showPicker: boolean = false;
  @State pickerTitle: string = '';
  @State pickerType: string = '';
  @State pickerOptions: string[] = [];
  @State pickerValues: string[] = [];

  aboutToAppear(): void {
    this.voiceInput = AppStorage.get<boolean>(Constants.STORAGE_VOICE_INPUT) ?? true;
    this.autoSpeak = AppStorage.get<boolean>(Constants.STORAGE_AUTO_SPEAK) ?? false;
    this.voiceSpeak = AppStorage.get<boolean>(Constants.STORAGE_VOICE_SPEAK) ?? true;
    this.alertNotify = AppStorage.get<boolean>(Constants.STORAGE_ALERT_NOTIFY) ?? true;
    this.aiMode = AppStorage.get<string>(Constants.STORAGE_AI_MODE) ?? 'concise';
    this.tempUnit = AppStorage.get<string>(Constants.STORAGE_TEMP_UNIT) ?? 'c';
    this.themeMode = AppStorage.get<string>(Constants.STORAGE_THEME) ?? Constants.THEME_AUTO;
  }

  private onVoiceInputChange(v: boolean): void {
    this.voiceInput = v;
    AppStorage.setOrCreate(Constants.STORAGE_VOICE_INPUT, v);
    PreferencesHelper.updateBool(Constants.KEY_VOICE_INPUT, Constants.STORAGE_VOICE_INPUT, v);
  }

  private onAutoSpeakChange(v: boolean): void {
    this.autoSpeak = v;
    AppStorage.setOrCreate(Constants.STORAGE_AUTO_SPEAK, v);
    PreferencesHelper.updateBool(Constants.KEY_AUTO_SPEAK, Constants.STORAGE_AUTO_SPEAK, v);
  }

  // 语音播报开关切换（控制消息气泡上的播报按钮是否可用）
  private onVoiceSpeakChange(v: boolean): void {
    this.voiceSpeak = v;
    AppStorage.setOrCreate(Constants.STORAGE_VOICE_SPEAK, v);
    PreferencesHelper.updateBool(Constants.KEY_VOICE_SPEAK, Constants.STORAGE_VOICE_SPEAK, v);
  }

  private onAlertNotifyChange(v: boolean): void {
    this.alertNotify = v;
    AppStorage.setOrCreate(Constants.STORAGE_ALERT_NOTIFY, v);
    PreferencesHelper.updateBool(Constants.KEY_ALERT_NOTIFY, Constants.STORAGE_ALERT_NOTIFY, v);
  }

  private pickAiMode(): void {
    this.pickerTitle = '选择 AI 回答模式';
    this.pickerType = 'aiMode';
    this.pickerOptions = ['简洁', '详细'];
    this.pickerValues = ['concise', 'detailed'];
    this.showPicker = true;
  }

  private pickTempUnit(): void {
    this.pickerTitle = '选择温度单位';
    this.pickerType = 'tempUnit';
    this.pickerOptions = ['摄氏度 ℃', '华氏度 ℉'];
    this.pickerValues = ['c', 'f'];
    this.showPicker = true;
  }

  private pickTheme(): void {
    this.pickerTitle = '选择深色模式';
    this.pickerType = 'themeMode';
    this.pickerOptions = ['跟随系统', '浅色', '深色'];
    this.pickerValues = [Constants.THEME_AUTO, Constants.THEME_LIGHT, Constants.THEME_DARK];
    this.showPicker = true;
  }

  // 按主题值设置应用颜色模式（resources/dark 等限定词资源会随 ColorMode 自动切换）
  private applyColorMode(mode: string): void {
    try {
      const hostCtx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!hostCtx) {
        return;
      }
      const appCtx = hostCtx.getApplicationContext();
      if (mode === Constants.THEME_DARK) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      } else if (mode === Constants.THEME_LIGHT) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
      } else {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      }
    } catch (e) {
      // 忽略设置失败，下次启动时仍会按持久化值生效
    }
  }

  private onPickerSelect(index: number): void {
    const value: string = this.pickerValues[index];
    if (this.pickerType === 'aiMode') {
      this.aiMode = value;
      AppStorage.setOrCreate(Constants.STORAGE_AI_MODE, value);
      PreferencesHelper.updateString(Constants.KEY_AI_MODE, Constants.STORAGE_AI_MODE, value);
    } else if (this.pickerType === 'tempUnit') {
      this.tempUnit = value;
      AppStorage.setOrCreate(Constants.STORAGE_TEMP_UNIT, value);
      PreferencesHelper.updateString(Constants.KEY_TEMP_UNIT, Constants.STORAGE_TEMP_UNIT, value);
    } else if (this.pickerType === 'themeMode') {
      this.themeMode = value;
      AppStorage.setOrCreate(Constants.STORAGE_THEME, value);
      PreferencesHelper.updateString(Constants.KEY_THEME, Constants.STORAGE_THEME, value);
      // 立即切换应用配色（浅色/深色/跟随系统）
      this.applyColorMode(value);
    }
    this.showPicker = false;
  }

  build() {
    Stack() {
      Column() {
        // Header
        Row() {
          Text('设置')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
        }
        .width('100%')
        .height(52)
        .padding({ left: 20, right: 20 })
        .backgroundColor($r('app.color.card_bg'))
        .alignItems(VerticalAlign.Center)

        Scroll() {
          Column() {
            // 语音设置
            Text('语音设置')
              .fontSize(13)
              .fontColor($r('app.color.text_tertiary'))
              .alignSelf(ItemAlign.Start)
              .margin({ left: 4, bottom: 8 })
            Column() {
              Row() {
                Text('语音输入')
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.voiceInput })
                  .selectedColor($r('app.color.brand_blue'))
                  .onChange((v: boolean) => { this.onVoiceInputChange(v); })
              }
              .width('100%')
              .height(52)
              .alignItems(VerticalAlign.Center)

              Divider().color($r('app.color.divider')).strokeWidth(1)

              Row() {
                Text('自动播报AI回复')
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.autoSpeak })
                  .selectedColor($r('app.color.brand_blue'))
                  .onChange((v: boolean) => { this.onAutoSpeakChange(v); })
              }
              .width('100%')
              .height(52)//
              .alignItems(VerticalAlign.Center)

              Divider().color($r('app.color.divider')).strokeWidth(1)

              Row() {
                Text('语音播报')
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.voiceSpeak })
                  .selectedColor($r('app.color.brand_blue'))
                  .onChange((v: boolean) => { this.onVoiceSpeakChange(v); })
              }
              .width('100%')
              .height(52)
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg'))
            .margin({ top: 18 })

            // 天气与通知
            Text('天气与通知')
              .fontSize(13)
              .fontColor($r('app.color.text_tertiary'))
              .alignSelf(ItemAlign.Start)
              .margin({ left: 4, bottom: 8, top: 18 })
            Column() {
              Row() {
                Text('天气预警通知')
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.alertNotify })
                  .selectedColor($r('app.color.brand_blue'))
                  .onChange((v: boolean) => { this.onAlertNotifyChange(v); })
              }
              .width('100%')
              .height(52)
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg'))

            // AI与显示
            Text('AI与显示')
              .fontSize(13)
              .fontColor($r('app.color.text_tertiary'))
              .alignSelf(ItemAlign.Start)
              .margin({ left: 4, bottom: 8, top: 18 })
            Column() {
              // AI回答模式行 - 直接内联，读取 this.aiMode
              Row() {
                Text('AI回答模式')
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Text(this.aiMode === 'detailed' ? '详细' : '简洁')
                  .fontSize(15)
                  .fontColor($r('app.color.text_secondary'))
                  .margin({ right: 4 })
                SymbolGlyph($r('sys.symbol.chevron_right'))
                  .fontSize(13)
                  .fontColor([$r('app.color.text_tertiary')])
              }
              .width('100%')
              .height(52)
              .alignItems(VerticalAlign.Center)
              .onClick(() => { this.pickAiMode(); })

              Divider().color($r('app.color.divider')).strokeWidth(1)

              // 温度单位行 - 直接内联，读取 this.tempUnit
              Row() {
                Text('温度单位')
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Text(this.tempUnit === 'f' ? '℉' : '℃')
                  .fontSize(15)
                  .fontColor($r('app.color.text_secondary'))
                  .margin({ right: 4 })
                SymbolGlyph($r('sys.symbol.chevron_right'))
                  .fontSize(13)
                  .fontColor([$r('app.color.text_tertiary')])
              }
              .width('100%')
              .height(52)
              .alignItems(VerticalAlign.Center)
              .onClick(() => { this.pickTempUnit(); })

              Divider().color($r('app.color.divider')).strokeWidth(1)

              // 深色模式行 - 直接内联，读取 this.themeMode
              Row() {
                Text('深色模式')
                  .fontSize(15)
                  .fontColor($r('app.color.text_primary'))
                  .layoutWeight(1)
                Text(this.themeMode === Constants.THEME_DARK ? '深色'
                  : (this.themeMode === Constants.THEME_LIGHT ? '浅色' : '跟随系统'))
                  .fontSize(15)
                  .fontColor($r('app.color.text_secondary'))
                  .margin({ right: 4 })
                SymbolGlyph($r('sys.symbol.chevron_right'))
                  .fontSize(13)
                  .fontColor([$r('app.color.text_tertiary')])
              }
              .width('100%')
              .height(52)
              .alignItems(VerticalAlign.Center)
              .onClick(() => { this.pickTheme(); })
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg'))

            Text('HarmonyOS Life 1.0')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
              .margin({ top: 24 })
          }
          .padding({ left: 16, right: 16, top: 8, bottom: 32 })
          .width('100%')
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.page_bg'))

      // 弹窗
      if (this.showPicker) {
        Column() {
          Column()
            .width('100%')
            .layoutWeight(1)
            .backgroundColor('rgba(0,0,0,0.5)')
            .onClick(() => { this.showPicker = false; })

          Column() {
            Row() {
              Text('取消')
                .fontSize(16)
                .fontColor($r('app.color.text_secondary'))
                .onClick(() => { this.showPicker = false; })
              Text(this.pickerTitle)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
                .textAlign(TextAlign.Center)
              Text('确定')
                .fontSize(16)
                .fontColor($r('app.color.brand_blue'))
                .fontWeight(FontWeight.Medium)
                .onClick(() => { this.showPicker = false; })
            }
            .width('100%')
            .height(52)
            .padding({ left: 16, right: 16 })
            .alignItems(VerticalAlign.Center)

            Divider().color($r('app.color.divider')).strokeWidth(1)

            Scroll() {
              Column() {
                ForEach(this.pickerOptions, (option: string, index: number) => {
                  Row() {
                    Text(option)
                      .fontSize(16)
                      .fontColor(
                        (this.pickerType === 'aiMode' && this.aiMode === this.pickerValues[index]) ||
                        (this.pickerType === 'tempUnit' && this.tempUnit === this.pickerValues[index]) ||
                        (this.pickerType === 'themeMode' && this.themeMode === this.pickerValues[index])
                          ? $r('app.color.brand_blue') : $r('app.color.text_primary'))
                      .fontWeight(
                        (this.pickerType === 'aiMode' && this.aiMode === this.pickerValues[index]) ||
                        (this.pickerType === 'tempUnit' && this.tempUnit === this.pickerValues[index]) ||
                        (this.pickerType === 'themeMode' && this.themeMode === this.pickerValues[index])
                          ? FontWeight.Bold : FontWeight.Normal)
                      .layoutWeight(1)
                    if ((this.pickerType === 'aiMode' && this.aiMode === this.pickerValues[index]) ||
                        (this.pickerType === 'tempUnit' && this.tempUnit === this.pickerValues[index]) ||
                        (this.pickerType === 'themeMode' && this.themeMode === this.pickerValues[index])) {
                      SymbolGlyph($r('sys.symbol.checkmark'))
                        .fontSize(18)
                        .fontColor([$r('app.color.brand_blue')])
                    }
                  }
                  .width('100%')
                  .height(52)
                  .padding({ left: 20, right: 20 })
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => { this.onPickerSelect(index); })

                  if (index < this.pickerOptions.length - 1) {
                    Divider().color($r('app.color.divider')).strokeWidth(1).margin({ left: 20 })
                  }
                }, (option: string, index: number) => option + '_' + index)
              }
              .width('100%')
            }
            .scrollBar(BarState.Off)
            .layoutWeight(1)
          }
          .width('100%')
          .height(320)
          .backgroundColor($r('app.color.card_bg'))
          .borderRadius({ topLeft: 16, topRight: 16 })
        }
        .width('100%')
        .height('100%')
        .position({ x: 0, y: 0 })
      }
    }
    .width('100%')
    .height('100%')
  }
}
