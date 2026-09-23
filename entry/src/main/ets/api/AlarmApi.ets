/**
 * AlarmApi.ets - 天气预警 API（接口盒子平台）
 *
 * 【文件作用】
 * 获取指定城市的天气预警信息。由于 UAPI 天气接口不返回预警数据，
 * 使用接口盒子平台的独立预警接口。
 *
 * 【两个接口配合使用】
 * 1. tqyb.php?place=城市名 → 获取该城市的天气 + 预警列表（含预警编号 id）
 * 2. yj.php?number=预警编号 → 根据预警编号获取单条预警的详细文本内容
 *
 * 【数据流向】
 * getCityAlarms(city)
 *   → 调 tqyb.php 获取预警列表（id, title, type, level, effective）
 *   → 遍历每条预警，调 yj.php 获取详情文本
 *   → 组合成 WeatherAlarm[] 返回
 *
 * 【注意】这两个接口是 HTTP 明文协议，需要在 network_config.json 中允许明文流量
 */

import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Constants } from '../common/Constants';
import { WeatherAlarm } from '../model/WeatherModels';

// ============================================================
// 接口盒子 API 返回的数据结构定义
// ============================================================

/** tqyb.php 返回的单条预警结构 */
interface ApiBoxAlarmItem {
  id: string;           // 预警编号（唯一标识，用于去重和查详情）
  title: string;        // 预警标题
  signaltype: string;   // 预警天气类别，如"暴雨"、"雷电"
  signallevel: string;  // 预警等级，如"蓝色"、"黄色"、"橙色"、"红色"
  effective: string;    // 生效时间，格式 YYYY/MM/DD HH:MM
  eventType: string;    // 事件类型代码
  severity: string;     // 等级英文，如"ORANGE"
  type: string;         // 预警类型代码
}

/** tqyb.php 返回的完整响应结构 */
interface ApiBoxWeatherResponse {
  code: number;         // 状态码，200=成功
  msg: string;          // 提示信息
  sheng: string;        // 省份
  shi: string;          // 城市
  name: string;         // 地点名称
  alarm: ApiBoxAlarmItem[]; // 预警列表
}

/** yj.php 返回的预警详情响应结构 */
interface ApiBoxAlarmDetailResponse {
  code: number;  // 状态码
  msg: string;   // 预警详情文本（完整的预警内容）
}

/**
 * 通用 HTTP GET 请求（无自定义请求头）
 */
function httpGet(url: string): Promise<string> {
  return new Promise((resolve: (value: string) => void, reject: (reason: Error) => void) => {
    const httpRequest = http.createHttp();
    const opts: http.HttpRequestOptions = {
      method: http.RequestMethod.GET,
      connectTimeout: Constants.HTTP_TIMEOUT,
      readTimeout: Constants.HTTP_TIMEOUT,
      header: {
        'Content-Type': 'application/json'
      }
    };
    httpRequest.request(url, opts).then((resp: http.HttpResponse) => {
      httpRequest.destroy();
      if (resp.responseCode === 200) {
        const text: string = typeof resp.result === 'string'
          ? resp.result
          : JSON.stringify(resp.result);
        resolve(text);
      } else {
        reject(new Error('HTTP ' + resp.responseCode));
      }
    }).catch((err: BusinessError) => {
      httpRequest.destroy();
      reject(new Error(err.message || '网络请求失败'));
    });
  });
}

export class AlarmApi {
  /**
   * 获取指定城市的天气预警（含详情文本）
   *
   * 【执行步骤】
   * 1. 调用 tqyb.php 获取该城市的预警列表
   * 2. 如果没有预警，直接返回空数组
   * 3. 遍历每条预警，调用 yj.php 获取详情文本
   * 4. 组合列表信息+详情文本，转换成 WeatherAlarm 格式返回
   *
   * 【错误处理】
   * - 整个接口失败：返回空数组（不影响天气主流程）
   * - 单条详情获取失败：该条预警详情为空，不影响其他预警
   *
   * @param city 城市名，如"西安"
   * @returns WeatherAlarm[] 预警列表
   */
  static async getCityAlarms(city: string): Promise<WeatherAlarm[]> {
    if (!city || city.length === 0) {
      return [];
    }

    try {
      // ---------- 第一步：获取预警列表 ----------
      const listUrl: string = Constants.ALARM_API_URL
        + '?id=' + encodeURIComponent(Constants.ALARM_API_USER_ID)
        + '&key=' + encodeURIComponent(Constants.ALARM_API_USER_KEY)
        + '&place=' + encodeURIComponent(city);

      const listText: string = await httpGet(listUrl);
      const listResp: ApiBoxWeatherResponse = JSON.parse(listText) as ApiBoxWeatherResponse;

      // 没有预警或请求失败，返回空数组
      if (listResp.code !== 200 || !listResp.alarm || !Array.isArray(listResp.alarm) || listResp.alarm.length === 0) {
        return [];
      }

      // ---------- 第二步：逐条获取详情文本 ----------
      const result: WeatherAlarm[] = [];
      for (let i = 0; i < listResp.alarm.length; i++) {
        const item: ApiBoxAlarmItem = listResp.alarm[i];
        let detailText: string = '';

        try {
          const detailUrl: string = Constants.ALARM_DETAIL_URL
            + '?id=' + encodeURIComponent(Constants.ALARM_API_USER_ID)
            + '&key=' + encodeURIComponent(Constants.ALARM_API_USER_KEY)
            + '&number=' + encodeURIComponent(item.id); // 用预警编号查详情

          const detailTextRaw: string = await httpGet(detailUrl);
          const detailResp: ApiBoxAlarmDetailResponse = JSON.parse(detailTextRaw) as ApiBoxAlarmDetailResponse;
          if (detailResp.code === 200 && detailResp.msg) {
            detailText = detailResp.msg;
          }
        } catch (e) {
          // 单条详情获取失败不影响其他预警，详情留空
          detailText = '';
        }

        result.push(AlarmApi.toWeatherAlarm(item, detailText));
      }

      return result;
    } catch (e) {
      // 整个预警接口失败不影响主流程，返回空数组
      return [];
    }
  }

  /**
   * 将接口盒子的预警数据转换为应用内部的 WeatherAlarm 格式
   *
   * 【字段映射】
   * item.id          → id（预警编号，用于去重）
   * item.title       → title
   * item.signaltype  → type
   * item.signallevel → level
   * detailText       → text（详情文本）
   * item.effective   → publish_time（格式转换：/ → -）
   */
  private static toWeatherAlarm(item: ApiBoxAlarmItem, detailText: string): WeatherAlarm {
    // 时间格式转换：YYYY/MM/DD HH:MM → YYYY-MM-DD HH:MM
    let publishTime: string = item.effective || '';
    if (publishTime.indexOf('/') >= 0) {
      publishTime = publishTime.replace(/\//g, '-');
    }

    return {
      id: item.id || '',
      title: item.title || '天气预警',
      type: item.signaltype || '',
      level: item.signallevel || '',
      text: detailText,
      publish_time: publishTime,
      publisher: '',
      guidance: []
    };
  }
}
