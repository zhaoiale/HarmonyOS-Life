/**
 * WeatherApi.ets - 天气 API 请求层
 *
 * 【文件作用】
 * 封装 UAPI 天气接口的网络请求，提供两个方法：
 * 1. getRealtimeWithHourly()：获取实时天气 + 24小时预报
 * 2. get7DayForecast()：获取未来7天预报
 *
 * 【为什么分两个接口？】
 * UAPI 天气接口通过参数控制返回内容，一次请求只返回一种数据。
 * 首页需要同时显示实时天气、24小时预报、7天预报，所以用 Promise.all 并行请求两个接口。
 *
 * 【数据源】UAPI（https://uapis.cn/api/v1/misc/weather）
 * 注意：该接口不返回预警数据，预警由独立的 AlarmApi 获取。
 */

import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Constants } from '../common/Constants';
import { WeatherResponse } from '../model/WeatherModels';

/**
 * 通用 HTTP GET 请求封装
 *
 * 【实现步骤】
 * 1. createHttp() 创建请求实例
 * 2. 配置请求方法、超时、请求头
 * 3. request() 发起请求
 * 4. 成功：销毁实例，返回响应体字符串
 * 5. 失败：销毁实例，抛出错误
 *
 * 【为什么必须 destroy？】
 * 每个 HttpRequest 实例占用系统资源，不销毁会导致内存泄漏。
 * 成功和失败都必须调用 destroy()。
 */
function httpGet(url: string, headers: Record<string, string>): Promise<string> {
  return new Promise((resolve: (value: string) => void, reject: (reason: Error) => void) => {
    const httpRequest = http.createHttp();
    const opts: http.HttpRequestOptions = {
      method: http.RequestMethod.GET,
      connectTimeout: Constants.HTTP_TIMEOUT, // 连接超时15秒
      readTimeout: Constants.HTTP_TIMEOUT,    // 读取超时15秒
      header: headers
    };
    httpRequest.request(url, opts).then((resp: http.HttpResponse) => {
      httpRequest.destroy(); // 请求完成必须销毁
      if (resp.responseCode === 200) {
        // 响应体可能是 string 或 Object，统一转成 string
        const text: string = typeof resp.result === 'string'
          ? resp.result
          : JSON.stringify(resp.result);
        resolve(text);
      } else {
        reject(new Error('HTTP ' + resp.responseCode));
      }
    }).catch((err: BusinessError) => {
      httpRequest.destroy(); // 失败也要销毁
      reject(new Error(err.message || '网络请求失败'));
    });
  });
}

/**
 * 解析 UAPI 天气接口响应
 *
 * 【兼容处理】
 * UAPI 接口可能返回两种格式：
 * 1. {code: 200, msg: "ok", data: {...}} - 带包装
 * 2. 直接返回 {...} - 无包装
 * 这里统一处理，取出真正的天气数据。
 *
 * 另外兼容 alarm 和 alerts 两个字段名（接口可能用任意一个）。
 */
function parseWeather(text: string): WeatherResponse {
  const raw: Record<string, Object> = JSON.parse(text) as Record<string, Object>;
  const dataObj: Object | undefined = raw['data'];
  // 有 data 字段就取 data，没有就用整个对象
  const body: WeatherResponse = (dataObj !== undefined ? dataObj : raw) as WeatherResponse;
  // 容错：如果没有 alarm 但有 alerts，把 alerts 赋值给 alarm
  if (!body.alarm && (body.alerts !== undefined)) {
    body.alarm = body.alerts;
  }
  return body;
}

export class WeatherApi {
  /**
   * 获取实时天气 + 24小时预报
   *
   * 【请求参数】
   * - city：城市名（URL编码）
   * - extended=true：返回扩展信息（体感温度、气压、紫外线等）
   * - hourly=true：返回24小时预报
   * - alarm=true：返回预警信息（实际UAPI不返回，保留参数）
   * - lang=zh：中文
   *
   * @param city 城市名，如"西安"
   * @returns WeatherResponse 天气数据对象
   */
  static async getRealtimeWithHourly(city: string): Promise<WeatherResponse> {
    const params: string[] = [
      'city=' + encodeURIComponent(city), // 中文必须URL编码
      'extended=true',
      'hourly=true',
      'alarm=true',
      'lang=zh'
    ];
    const url: string = Constants.WEATHER_API_BASE_URL + '?' + params.join('&');
    const text: string = await httpGet(url, {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ' + Constants.WEATHER_API_KEY // API Key 放在 Authorization 头
    });
    return parseWeather(text);
  }

  /**
   * 获取未来7天预报
   *
   * @param city 城市名
   * @returns WeatherResponse（其中 forecast 字段包含7天数据）
   */
  static async get7DayForecast(city: string): Promise<WeatherResponse> {
    const params: string[] = [
      'city=' + encodeURIComponent(city),
      'forecast=true', // 只返回多日预报
      'lang=zh'
    ];
    const url: string = Constants.WEATHER_API_BASE_URL + '?' + params.join('&');
    const text: string = await httpGet(url, {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ' + Constants.WEATHER_API_KEY
    });
    return parseWeather(text);
  }
}
