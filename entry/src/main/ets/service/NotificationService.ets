/**
 * NotificationService.ets - 通知栏通知服务
 *
 * 【文件作用】
 * 封装系统通知栏通知的发布，用于天气预警时推送通知。
 * 每条预警对应一条通知，显示在系统通知栏，用户点击可查看详情。
 *
 * 【使用的系统能力】
 * notificationManager：通知管理服务，发布系统级通知
 *
 * 【通知ID规则】
 * 预警通知从 1000 开始编号，每条预警一个ID，避免覆盖。
 *
 * 【注意事项】
 * 需要用户在系统设置中开启本应用的通知权限，否则通知不会显示。
 * 通知发布失败（如权限被关闭）不影响应用主流程。
 */

import { notificationManager } from '@kit.NotificationKit';
import { WeatherAlarm } from '../model/WeatherModels';

export class NotificationService {
  /**
   * 发布多条预警通知
   * 遍历预警列表，每条预警发布一条通知栏通知
   *
   * @param alarms 预警列表
   * @param city 城市名（用于通知标题前缀）
   */
  static async publishAlarmNotifications(alarms: WeatherAlarm[], city: string): Promise<void> {
    if (!alarms || alarms.length === 0) {
      return;
    }
    for (let i = 0; i < alarms.length; i++) {
      const alarm = alarms[i];
      // 通知标题：城市名 + 预警标题
      const title: string = alarm.title || '天气预警';
      // 通知内容：优先用详情文本，没有则用等级+类型
      const text: string = alarm.text || (alarm.level || '') + ' ' + (alarm.type || '');
      // 通知ID从1000开始，每条预警不同ID
      NotificationService.publishOne(1000 + i, city + ' ' + title, text);
    }
  }

  /**
   * 发布单条通知
   *
   * @param id 通知ID（相同ID会覆盖之前的通知）
   * @param title 通知标题
   * @param text 通知内容
   */
  private static async publishOne(id: number, title: string, text: string): Promise<void> {
    try {
      // 构造通知请求
      const request: notificationManager.NotificationRequest = {
        id: id,
        content: {
          // 基础文本通知类型
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: title,
            text: text
          }
        },
        // 通知渠道类型：社交通信（会有声音和震动提醒）
        notificationSlotType: notificationManager.SlotType.SOCIAL_COMMUNICATION
      };
      // 发布通知到系统通知栏
      await notificationManager.publish(request);
    } catch (e) {
      // 通知发布失败（如用户关闭了通知权限）不阻断主流程
    }
  }
}
