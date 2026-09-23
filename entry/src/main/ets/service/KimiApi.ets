/**
 * KimiApi.ets - Kimi 大模型 API 服务
 *
 * 【文件作用】
 * 封装 Moonshot AI（Kimi）的对话接口，发送消息并接收 AI 回复。
 * 通过回调函数的方式，把 AI 回复内容逐段传递给 UI 层显示。
 *
 * 【API 信息】
 * - 接口地址：https://api.moonshot.cn/v1/chat/completions
 * - 模型：kimi-k2.6
 * - 认证方式：Authorization: Bearer {API_KEY}
 * - 请求格式：OpenAI 兼容格式（model, messages, stream）
 *
 * 【当前实现】
 * 使用非流式请求（stream: false），一次性返回完整回复。
 * onToken 回调会一次性收到完整内容（不是真正的逐字流式）。
 *
 * 【回调机制】
 * sendMessage(messages, onToken, onComplete, onError)
 *   - onToken(token)：收到回复内容时调用
 *   - onComplete()：回复完成时调用
 *   - onError(err)：出错时调用
 */

import { http } from '@kit.NetworkKit';
import { Constants } from '../common/Constants';
import { IApiMessage } from '../model/ChatModel';
import { hilog } from '@kit.PerformanceAnalysisKit';

// ============================================================
// API 响应数据结构
// ============================================================

/** 单条回复选择 */
interface IChoice {
  message: IApiMessage;  // AI 回复的消息
  finish_reason: string | null; // 结束原因
}

/** 完整响应结构 */
interface IChatResponse {
  choices: IChoice[];
}

/** 请求体结构 */
interface IChatRequest {
  model: string;           // 模型名称
  messages: IApiMessage[]; // 消息列表
  stream: boolean;         // 是否流式输出
}

// hilog 日志参数
const DOMAIN: number = 0x0001;
const TAG: string = 'KimiApi';

export class KimiApiService {
  // HTTP 请求实例
  private httpRequest: http.HttpRequest | null = null;
  // 回调函数引用
  private onTokenCallback: ((token: string) => void) | null = null;
  private onCompleteCallback: (() => void) | null = null;
  private onErrorCallback: ((err: string) => void) | null = null;

  /**
   * 发送消息给 Kimi API
   *
   * 【执行步骤】
   * 1. 保存回调函数引用
   * 2. 构造请求体（model, messages, stream=false）
   * 3. 创建 HTTP 请求，POST 方式发送
   * 4. 响应回调中解析 JSON，提取 AI 回复内容
   * 5. 通过 onToken 回调传递内容，onComplete 通知完成
   * 6. 出错时通过 onError 回调传递错误信息
   * 7. 最后清理资源（destroy 请求实例）
   *
   * @param messages 消息列表（系统提示词 + 用户消息）
   * @param onToken 收到内容时的回调
   * @param onComplete 回复完成时的回调
   * @param onError 出错时的回调
   */
  sendMessage(
    messages: IApiMessage[],
    onToken: (token: string) => void,
    onComplete: () => void,
    onError: (err: string) => void
  ): void {
    // 保存回调引用
    this.onTokenCallback = onToken;
    this.onCompleteCallback = onComplete;
    this.onErrorCallback = onError;

    // 构造请求体
    const requestBody: IChatRequest = {
      model: Constants.KIMI_MODEL,
      messages: messages,
      stream: false // 非流式，一次性返回
    };

    const url: string = Constants.KIMI_BASE_URL + '/chat/completions';
    const bodyStr: string = JSON.stringify(requestBody);

    hilog.info(DOMAIN, TAG, 'Request URL: %{public}s', url);

    // 创建 HTTP 请求实例
    this.httpRequest = http.createHttp();

    // 发起 POST 请求（使用回调形式，不是 Promise）
    this.httpRequest.request(url, {
      method: http.RequestMethod.POST,
      header: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ' + Constants.KIMI_API_KEY
      },
      extraData: bodyStr,           // 请求体
      expectDataType: http.HttpDataType.STRING, // 期望返回字符串
      connectTimeout: 30000,        // 连接超时30秒
      readTimeout: 300000           // 读取超时5分钟（AI回复可能较慢）
    }, (err: Error, response: http.HttpResponse) => {
      // ---------- 请求出错 ----------
      if (err) {
        hilog.error(DOMAIN, TAG, 'Request error: %{public}s', err.message);
        this.emitError('请求错误: ' + err.message);
        this.cleanup();
        return;
      }

      // 获取响应体字符串
      const resStr: string = typeof response.result === 'string'
        ? response.result
        : JSON.stringify(response.result);

      // HTTP 状态码 >= 400 表示出错
      if (response.responseCode >= 400) {
        this.emitError('服务器错误(' + response.responseCode + '): ' + resStr);
        this.cleanup();
        return;
      }

      // ---------- 解析响应 ----------
      try {
        const parsed: IChatResponse = JSON.parse(resStr) as IChatResponse;
        if (parsed.choices && parsed.choices.length > 0) {
          // 提取 AI 回复内容
          const content: string = parsed.choices[0].message.content;
          if (content && content.length > 0) {
            this.emitToken(content); // 传递回复内容
          }
          this.emitComplete(); // 通知完成
        } else {
          this.emitError('未获取到回复内容');
        }
      } catch (e) {
        this.emitError('解析响应失败');
      }
      this.cleanup();
    });
  }

  /**
   * 取消当前请求
   */
  cancel(): void {
    this.cleanup();
  }

  // ============================================================
  // 内部方法：触发回调
  // ============================================================

  private emitToken(token: string): void {
    if (this.onTokenCallback) {
      this.onTokenCallback(token);
    }
  }

  private emitComplete(): void {
    if (this.onCompleteCallback) {
      this.onCompleteCallback();
    }
  }

  private emitError(err: string): void {
    if (this.onErrorCallback) {
      this.onErrorCallback(err);
    }
  }

  /**
   * 清理资源：销毁 HTTP 请求实例，清空回调引用
   * 必须在请求结束后调用，防止内存泄漏
   */
  private cleanup(): void {
    if (this.httpRequest) {
      try {
        this.httpRequest.destroy();
      } catch (_) {
        // 忽略销毁失败
      }
      this.httpRequest = null;
    }
    this.onTokenCallback = null;
    this.onCompleteCallback = null;
    this.onErrorCallback = null;
  }
}
