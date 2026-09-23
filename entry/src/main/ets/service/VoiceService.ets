/**
 * VoiceService.ets - 语音服务（单例模式）
 *
 * 【文件作用】
 * 封装语音相关的两大功能：
 * 1. TTS（Text To Speech）：文本转语音，把 AI 回复读出来
 * 2. ASR（Automatic Speech Recognition）：语音识别，把用户说话转成文字
 *
 * 【设计模式】单例模式
 * 整个应用共用一个 VoiceService 实例，通过 getInstance() 获取。
 * 避免重复创建语音引擎，节省系统资源。
 *
 * 【使用的系统能力】
 * - textToSpeech：文本转语音引擎
 * - speechRecognizer：语音识别引擎
 * - abilityAccessCtrl：麦克风权限申请
 *
 * 【回调机制】
 * 页面注册回调函数，语音状态变化时通过回调通知 UI 更新：
 * - onAsrResult(text)：语音识别结果
 * - onAsrListeningChange(listening)：录音状态变化
 * - onTtsPlayingChange(playing)：播报状态变化
 */

import { textToSpeech, speechRecognizer } from '@kit.CoreSpeechKit';
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import type { PermissionRequestResult } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN: number = 0x0002;
const TAG: string = 'VoiceService';

export class VoiceService {
  // 单例实例
  private static instance: VoiceService | undefined = undefined;

  // TTS 引擎实例
  private ttsEngine: textToSpeech.TextToSpeechEngine | undefined = undefined;
  // ASR 引擎实例
  private asrEngine: speechRecognizer.SpeechRecognitionEngine | undefined = undefined;
  // ASR 会话ID
  private asrSessionId: string = '';
  // UI 上下文（用于权限申请）
  private context: common.UIAbilityContext | undefined = undefined;
  // 是否有麦克风权限
  private hasMicPermission: boolean = false;
  // 待播报文本（TTS引擎还没创建好时暂存）
  private pendingSpeakText: string = '';
  // TTS 引擎创建重试次数（在线模式失败后重试，最多2次，然后降级离线）
  private ttsRetryCount: number = 0;

  // ---------- 回调函数（由页面注册） ----------
  onAsrResult?: (text: string) => void;              // 语音识别结果
  onAsrListeningChange?: (listening: boolean) => void; // 录音状态变化
  onTtsPlayingChange?: (playing: boolean) => void;     // 播报状态变化

  /**
   * 获取单例实例
   */
  static getInstance(): VoiceService {
    if (!VoiceService.instance) {
      VoiceService.instance = new VoiceService();
    }
    return VoiceService.instance;
  }

  /**
   * 初始化（传入上下文，用于权限申请）
   */
  init(context: common.UIAbilityContext): void {
    this.context = context;
  }

  // ============================================================
  // TTS：文本转语音（把文字读出来）
  // ============================================================

  /**
   * 播报文本
   * 如果 TTS 引擎已创建，直接播报；否则先创建引擎，创建好后再播报暂存的文本
   */
  speak(text: string): void {
    if (!text || text.length === 0) {
      return;
    }
    if (this.ttsEngine) {
      this.doSpeak(text);
    } else {
      // 引擎还没创建好，先暂存文本，等引擎创建完成后播报
      this.pendingSpeakText = text;
      this.createTtsEngine();
    }
  }

  /**
   * 创建 TTS 引擎（支持在线→离线降级 + 自动重试）
   * @param useOnline 是否使用在线模式，默认 true；在线失败后会自动降级为 false
   *
   * 重试策略：
   * 1. 在线模式失败 → 延迟2秒重试，最多2次
   * 2. 在线重试都失败 → 自动降级到离线模式（online:0）
   * 3. 离线也失败 → 放弃播报，通知 UI 停止播放状态
   */
  private createTtsEngine(useOnline: boolean = true): void {
    let extraParam: Record<string, Object> = {
      'style': 'interaction-broadcast', // 播报风格
      'locate': 'CN',                   // 中文
      'name': 'TtsEngine-' + util.generateRandomUUID(true)
    };
    let params: textToSpeech.CreateEngineParams = {
      language: 'zh-CN', // 中文
      person: 0,         // 发音人
      online: useOnline ? 1 : 0, // 1=在线(需网络) 0=离线(本地引擎)
      extraParams: extraParam
    };
    try {
      textToSpeech.createEngine(params, (err: BusinessError, engine: textToSpeech.TextToSpeechEngine) => {
        if (!err) {
          // 创建成功
          this.ttsEngine = engine;
          this.ttsRetryCount = 0; // 重置重试计数
          this.setTtsListener(); // 设置播报监听器
          // 引擎创建好后，播报暂存的文本
          if (this.pendingSpeakText.length > 0) {
            const text: string = this.pendingSpeakText;
            this.pendingSpeakText = '';
            this.doSpeak(text);
          }
        } else {
          hilog.error(DOMAIN, TAG, 'TTS createEngine fail (%{public}s): %{public}d %{public}s',
            useOnline ? 'online' : 'offline', err.code, err.message);

          if (useOnline && this.ttsRetryCount < 2) {
            // 在线模式失败，延迟2秒后重试（最多2次）
            this.ttsRetryCount++;
            hilog.info(DOMAIN, TAG, 'TTS online retry, count: %{public}d', this.ttsRetryCount);
            setTimeout(() => {
              this.createTtsEngine(true);
            }, 2000);
          } else if (useOnline) {
            // 在线重试都失败，降级到离线模式
            hilog.info(DOMAIN, TAG, 'TTS online all retries failed, fallback to offline mode');
            this.ttsRetryCount = 0;
            this.createTtsEngine(false);
          } else {
            // 离线也失败，放弃播报
            this.pendingSpeakText = '';
            this.emitTtsPlaying(false);
          }
        }
      });
    } catch (e) {
      let err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'TTS createEngine exception: %{public}d %{public}s', err.code, err.message);
      // 异常也走同样的重试/降级逻辑
      if (useOnline && this.ttsRetryCount < 2) {
        this.ttsRetryCount++;
        setTimeout(() => {
          this.createTtsEngine(true);
        }, 2000);
      } else if (useOnline) {
        this.ttsRetryCount = 0;
        this.createTtsEngine(false);
      } else {
        this.pendingSpeakText = '';
        this.emitTtsPlaying(false);
      }
    }
  }

  /**
   * 设置 TTS 监听器
   * 监听播报开始、完成、停止、错误等事件
   */
  private setTtsListener(): void {
    let listener: textToSpeech.SpeakListener = {
      onStart: (reqId: string, resp: textToSpeech.StartResponse) => {
        this.emitTtsPlaying(true); // 开始播报
      },
      onComplete: (reqId: string, resp: textToSpeech.CompleteResponse) => {
        if (resp.type === 1) {
          this.emitTtsPlaying(false); // 播报完成
        }
      },
      onStop: (reqId: string, resp: textToSpeech.StopResponse) => {
        this.emitTtsPlaying(false); // 播报停止
      },
      onData: (reqId: string, audio: ArrayBuffer, resp: textToSpeech.SynthesisResponse) => {
        // playType=1（合成并播报）时不触发此回调
      },
      onError: (reqId: string, code: number, msg: string) => {
        hilog.error(DOMAIN, TAG, 'TTS error: %{public}d %{public}s', code, msg);
        this.emitTtsPlaying(false);
      }
    };
    this.ttsEngine?.setListener(listener);
  }

  /**
   * 执行播报（引擎已创建好后调用）
   */
  private doSpeak(text: string): void {
    let extraParam: Record<string, Object> = {
      'queueMode': 0,     // 队列模式：0=覆盖
      'speed': 1,         // 语速
      'volume': 2,        // 音量
      'pitch': 1,         // 音调
      'languageContext': 'zh-CN',
      'audioType': 'pcm',
      'soundChannel': 3,
      'playType': 1       // 1=合成并播报
    };
    let speakParams: textToSpeech.SpeakParams = {
      requestId: 'tts-' + Date.now(),
      extraParams: extraParam
    };
    try {
      this.ttsEngine?.speak(text, speakParams);
    } catch (e) {
      let err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'TTS speak exception: %{public}d %{public}s', err.code, err.message);
      this.emitTtsPlaying(false);
    }
  }

  /**
   * 停止播报
   */
  stopSpeak(): void {
    if (!this.ttsEngine) {
      return;
    }
    try {
      if (this.ttsEngine.isBusy()) {
        this.ttsEngine.stop();
      }
    } catch (e) {
      let err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'TTS stop exception: %{public}d %{public}s', err.code, err.message);
    }
  }

  // ============================================================
  // ASR：语音识别（把说话转成文字）
  // ============================================================

  /**
   * 开始录音识别
   * 先检查权限，没有权限则申请；有权限则创建引擎并开始识别
   */
  startListening(): void {
    if (!this.hasMicPermission) {
      this.requestPermission(); // 申请麦克风权限
      return;
    }
    if (!this.asrEngine) {
      this.createAsrEngine(); // 创建识别引擎
      return;
    }
    this.doStartListening(); // 开始识别
  }

  /**
   * 申请麦克风权限
   */
  private requestPermission(): void {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx) {
      hilog.error(DOMAIN, TAG, 'ASR context not initialized');
      return;
    }
    let atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    let permissions: Array<Permissions> = ['ohos.permission.MICROPHONE'];
    atManager.requestPermissionsFromUser(ctx, permissions)
      .then((data: PermissionRequestResult) => {
        if (data.authResults[0] === 0) { // 0=授权成功
          this.hasMicPermission = true;
          this.createAsrEngine(); // 授权成功后创建引擎
        } else {
          this.hasMicPermission = false;
          hilog.error(DOMAIN, TAG, 'ASR microphone permission denied');
          this.emitAsrListening(false);
        }
      })
      .catch((err: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'ASR permission exception: %{public}d %{public}s', err.code, err.message);
        this.emitAsrListening(false);
      });
  }

  /**
   * 创建 ASR 语音识别引擎
   */
  private createAsrEngine(): void {
    let extraParams: Record<string, Object> = {
      'locate': 'CN',
      'recognizerMode': 'short' // 短句识别模式
    };
    let initParamsInfo: speechRecognizer.CreateEngineParams = {
      language: 'zh-CN', // 中文
      online: 1,         // 在线模式
      extraParams: extraParams
    };
    try {
      speechRecognizer.createEngine(initParamsInfo, (err: BusinessError, engine: speechRecognizer.SpeechRecognitionEngine) => {
        if (!err) {
          this.asrEngine = engine;
          this.setAsrListener();    // 设置识别监听器
          this.doStartListening();  // 创建好后开始识别
        } else {
          hilog.error(DOMAIN, TAG, 'ASR createEngine fail: %{public}d %{public}s', err.code, err.message);
          this.emitAsrListening(false);
        }
      });
    } catch (e) {
      let err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'ASR createEngine exception: %{public}d %{public}s', err.code, err.message);
      this.emitAsrListening(false);
    }
  }

  /**
   * 设置 ASR 监听器
   * 监听识别开始、结果、完成、错误等事件
   */
  private setAsrListener(): void {
    let listener: speechRecognizer.RecognitionListener = {
      onStart: (sessionId: string, eventMessage: string) => {
        this.emitAsrListening(true); // 开始录音
      },
      onEvent: (sessionId: string, eventCode: number, eventMessage: string) => {
        // vadBegin（开始说话）/ vadEnd（停止说话）等状态事件
      },
      onResult: (sessionId: string, result: speechRecognizer.SpeechRecognitionResult) => {
        // 识别结果回调
        if (this.onAsrResult && result.result) {
          this.onAsrResult(result.result);
        }
      },
      onComplete: (sessionId: string, eventMessage: string) => {
        this.emitAsrListening(false); // 识别完成
      },
      onError: (sessionId: string, errorCode: number, errorMessage: string) => {
        hilog.error(DOMAIN, TAG, 'ASR error: %{public}d %{public}s', errorCode, errorMessage);
        this.emitAsrListening(false);
      }
    };
    this.asrEngine?.setListener(listener);
  }

  /**
   * 开始录音识别（引擎已创建好后调用）
   */
  private doStartListening(): void {
    if (!this.asrEngine) {
      return;
    }
    this.asrSessionId = 'asr-' + Date.now();
    let extraParam: Record<string, Object> = {
      'recognitionMode': 0,  // 识别模式
      'vadBegin': 8000,      // 开始说话检测超时（毫秒）
      'vadEnd': 8000,        // 停止说话检测超时
      'maxAudioDuration': 60000 // 最大录音时长
    };
    let recognizerParams: speechRecognizer.StartParams = {
      sessionId: this.asrSessionId,
      audioInfo: {
        audioType: 'pcm',
        sampleRate: 16000, // 采样率16kHz
        sampleBit: 16,     // 16位
        soundChannel: 1    // 单声道
      },
      extraParams: extraParam
    };
    try {
      this.asrEngine.startListening(recognizerParams);
    } catch (e) {
      let err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'ASR startListening exception: %{public}d %{public}s', err.code, err.message);
      this.emitAsrListening(false);
    }
  }

  /**
   * 停止录音识别
   */
  stopListening(): void {
    if (!this.asrEngine) {
      return;
    }
    try {
      this.asrEngine.finish(this.asrSessionId);
    } catch (e) {
      let err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'ASR finish exception: %{public}d %{public}s', err.code, err.message);
    }
    this.emitAsrListening(false);
  }

  // ============================================================
  // 资源释放
  // ============================================================

  /**
   * 关闭页面时调用，释放语音引擎资源
   */
  shutdown(): void {
    if (this.ttsEngine) {
      try {
        this.ttsEngine.setListener(null);
        this.ttsEngine.shutdown();
      } catch (e) {
        // ignore
      }
      this.ttsEngine = undefined;
    }
    if (this.asrEngine) {
      try {
        this.asrEngine.setListener(null);
        this.asrEngine.shutdown();
      } catch (e) {
        // ignore
      }
      this.asrEngine = undefined;
    }
    this.hasMicPermission = false;
    this.pendingSpeakText = '';
  }

  // ============================================================
  // 内部方法：触发回调通知 UI
  // ============================================================

  private emitTtsPlaying(playing: boolean): void {
    if (this.onTtsPlayingChange) {
      this.onTtsPlayingChange(playing);
    }
  }

  private emitAsrListening(listening: boolean): void {
    if (this.onAsrListeningChange) {
      this.onAsrListeningChange(listening);
    }
  }
}
