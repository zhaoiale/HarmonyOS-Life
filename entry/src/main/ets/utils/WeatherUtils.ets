/**
 * WeatherUtils.ets - 天气工具类
 *
 * 【文件作用】
 * 提供所有天气相关的工具方法，包括：
 * 1. 天气代码/描述 → 本地图标路径映射
 * 2. 温度换算（摄氏↔华氏）和格式化
 * 3. 日期时间格式化
 * 4. AQI、紫外线等指数转中文/颜色
 *
 * 【设计原则】
 * 所有方法都是 static 静态方法，不需要实例化，直接 WeatherUtils.xxx() 调用
 * 纯函数：输入相同参数一定返回相同结果，没有副作用
 */

import { ForecastItem } from '../model/WeatherModels';

export class WeatherUtils {
  // 默认图标（当天气代码无法识别时使用）
  private static readonly FALLBACK: string = 'image/天气-阴天.png';

  // ============================================================
  // 图标映射方法
  // ============================================================

  /**
   * 天气代码 → 本地图标路径
   * 【为什么需要映射？】API 返回的是数字代码（如100=晴，305=小雨），
   * 需要映射到项目 rawfile/image/ 目录下的对应图标文件。
   *
   * @param iconCode 天气代码（字符串或数字），如 "100"、100
   * @returns 图标文件路径，如 'image/天气-晴天.png'
   */
  static getWeatherImagePath(iconCode: string | number): string {
    // 统一转成数字
    const code: number = typeof iconCode === 'string' ? parseInt(iconCode, 10) : iconCode;
    if (isNaN(code)) {
      return WeatherUtils.FALLBACK;
    }
    // 晴：100(晴)、150(晴转多云)、900(热)
    if (code === 100 || code === 150 || code === 900) {
      return 'image/天气-晴天.png';
    }
    // 多云：101(多云)、102(少云)、103(晴间多云) 及夜间版本
    if (code === 101 || code === 102 || code === 103 ||
        code === 151 || code === 152 || code === 153) {
      return 'image/天气-多云.png';
    }
    // 阴：104
    if (code === 104) {
      return 'image/天气-阴天.png';
    }
    // 阵雨：300、301、350、351
    if (code === 300 || code === 301 || code === 350 || code === 351) {
      return 'image/天气-阵雨.png';
    }
    // 雷阵雨：302、303、304
    if (code === 302 || code === 303 || code === 304) {
      return 'image/天气-雷阵雨.png';
    }
    // 小雨：305、309、313、314、399
    if (code === 305 || code === 309 || code === 313 || code === 314 || code === 399) {
      return 'image/天气-小雨.png';
    }
    // 中雨：306、315
    if (code === 306 || code === 315) {
      return 'image/天气-中雨.png';
    }
    // 大雨：307、316
    if (code === 307 || code === 316) {
      return 'image/天气-大雨.png';
    }
    // 暴雨：308、310、311、312、317、318
    if (code === 308 || code === 310 || code === 311 || code === 312 ||
        code === 317 || code === 318) {
      return 'image/暴雨.png';
    }
    // 小雪：400、408、412、413、499
    if (code === 400 || code === 408 || code === 412 || code === 413 || code === 499) {
      return 'image/天气-小雪.png';
    }
    // 中雪：401、409
    if (code === 401 || code === 409) {
      return 'image/天气-中雪.png';
    }
    // 大雪：402、403、410
    if (code === 402 || code === 403 || code === 410) {
      return 'image/天气-大雪.png';
    }
    // 雨夹雪：404、405、406、407
    if (code === 404 || code === 405 || code === 406 || code === 407) {
      return 'image/雨夹雪.png';
    }
    // 小雪（其他代码）：414、456、457
    if (code === 414 || code === 456 || code === 457) {
      return 'image/天气-小雪.png';
    }
    // 雾：500、501、509、510、514、515
    if (code === 500 || code === 501 || code === 509 || code === 510 ||
        code === 514 || code === 515) {
      return 'image/天气-雾.png';
    }
    // 霾/沙尘：502-513
    if (code === 502 || code === 503 || code === 504 || code === 507 ||
        code === 508 || code === 511 || code === 512 || code === 513) {
      return 'image/霾.png';
    }
    // 龙卷风：901、999
    if (code === 901 || code === 999) {
      return 'image/天气-龙卷风.png';
    }
    return WeatherUtils.FALLBACK;
  }

  /**
   * 天气代码 → 背景图路径（rawfile/back/）
   * 用于首页全屏背景，根据天气显示不同的背景图/动图
   *
   * @param iconCode 天气代码
   * @returns 背景图路径，如 'back/qing.png'
   */
  static getWeatherBackgroundPath(iconCode: string | number): string {
    const code: number = typeof iconCode === 'string' ? parseInt(iconCode, 10) : iconCode;
    if (isNaN(code)) return 'back/yin.png';
    if (code === 100 || code === 150 || code === 900) return 'back/qing.png';
    if (code === 101 || code === 102 || code === 103 ||
        code === 151 || code === 152 || code === 153) return 'back/yun.png';
    if (code === 104) return 'back/yin.png';
    if (code === 302 || code === 303 || code === 304) return 'back/lei.gif'; // 雷动用GIF
    if (code >= 300 && code < 400) return 'back/yu.png';  // 所有雨类
    if (code >= 400 && code < 500) return 'back/xue.png'; // 所有雪类
    if (code >= 500 && code <= 515) return 'back/yin.png';// 雾霾类用阴天背景
    return 'back/yin.png';
  }

  /**
   * 根据中文天气描述返回图标路径
   * 【使用场景】24小时预报和多日预报项没有天气代码，只有中文描述（如"小雨"），
   * 需要通过文字匹配来选择图标。
   *
   * 【匹配顺序】按优先级从高到低：更具体/更严重的天气优先匹配
   * 例如"雷阵雨"先匹配"雷"，不会被"雨"匹配成小雨
   *
   * @param desc 中文天气描述，如"小雨转多云"
   * @returns 图标文件路径
   */
  static getWeatherImageByDesc(desc: string): string {
    if (!desc) {
      return WeatherUtils.FALLBACK;
    }
    if (desc.indexOf('雷') >= 0) {
      return 'image/天气-雷阵雨.png';
    }
    if (desc.indexOf('特大暴雨') >= 0 || desc.indexOf('大暴雨') >= 0 || desc.indexOf('暴雨') >= 0) {
      return 'image/暴雨.png';
    }
    if (desc.indexOf('大雨') >= 0) {
      return 'image/天气-大雨.png';
    }
    if (desc.indexOf('中雨') >= 0) {
      return 'image/天气-中雨.png';
    }
    if (desc.indexOf('阵雨') >= 0) {
      return 'image/天气-阵雨.png';
    }
    // 注意：雨夹雪必须在"雨"和"雪"之前判断，否则会被误匹配
    if (desc.indexOf('雨夹雪') >= 0) {
      return 'image/雨夹雪.png';
    }
    if (desc.indexOf('雨') >= 0) {
      return 'image/天气-小雨.png';
    }
    if (desc.indexOf('暴雪') >= 0 || desc.indexOf('大雪') >= 0) {
      return 'image/天气-大雪.png';
    }
    if (desc.indexOf('中雪') >= 0) {
      return 'image/天气-中雪.png';
    }
    if (desc.indexOf('雪') >= 0) {
      return 'image/天气-小雪.png';
    }
    if (desc.indexOf('雾') >= 0) {
      return 'image/天气-雾.png';
    }
    if (desc.indexOf('霾') >= 0 || desc.indexOf('沙') >= 0 || desc.indexOf('尘') >= 0) {
      return 'image/霾.png';
    }
    if (desc.indexOf('晴') >= 0) {
      return 'image/天气-晴天.png';
    }
    if (desc.indexOf('多云') >= 0 || desc.indexOf('少云') >= 0) {
      return 'image/天气-多云.png';
    }
    if (desc.indexOf('阴') >= 0) {
      return 'image/天气-阴天.png';
    }
    return WeatherUtils.FALLBACK;
  }

  // ============================================================
  // 温度换算与格式化
  // ============================================================

  /**
   * 摄氏度 → 华氏度
   * 公式：F = C × 9/5 + 32
   */
  static celsiusToFahrenheit(celsius: number): number {
    return celsius * 9 / 5 + 32;
  }

  /**
   * 按设置单位格式化单个温度
   * @param celsius 摄氏度数值
   * @param unit 温度单位，'c'=摄氏度，'f'=华氏度
   * @returns 格式化后的字符串，如 "25°C" 或 "77°F"
   */
  static formatTemp(celsius: number, unit: string): string {
    if (unit === 'f') {
      return Math.round(WeatherUtils.celsiusToFahrenheit(celsius)).toString() + '°F';
    }
    return Math.round(celsius).toString() + '°C';
  }

  /**
   * 格式化温度区间（用于多日预报的最高/最低温）
   * @param max 最高温（摄氏度）
   * @param min 最低温（摄氏度）
   * @param unit 温度单位
   * @returns 如 "29°C / 23°C"
   */
  static formatTempRange(max: number, min: number, unit: string): string {
    if (unit === 'f') {
      return Math.round(WeatherUtils.celsiusToFahrenheit(max)) + '°F / ' +
        Math.round(WeatherUtils.celsiusToFahrenheit(min)) + '°F';
    }
    return Math.round(max) + '°C / ' + Math.round(min) + '°C';
  }

  // ============================================================
  // 日期时间格式化
  // ============================================================

  /**
   * 从 "YYYY-MM-DD HH:MM:SS" 提取小时，格式化为 "HH:00"
   * 用于24小时预报的时间显示
   */
  static formatHourlyHour(timeStr: string): string {
    if (!timeStr) return '';
    const parts = timeStr.split(' ');
    if (parts.length < 2) return timeStr;
    const hm = parts[1].split(':');
    if (hm.length < 1) return '00:00';
    return hm[0] + ':00';
  }

  /**
   * "YYYY-MM-DD" → "MM/DD 周X"
   * 用于多日预报的日期显示
   */
  static formatForecastDate(dateStr: string): string {
    if (!dateStr) return '';
    const parts = dateStr.split('-');
    if (parts.length < 3) return dateStr;
    // 注意：JS 的 Date 月份从0开始，所以要 -1
    const date = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10));
    const weekdays: string[] = ['日', '一', '二', '三', '四', '五', '六'];
    return parts[1] + '/' + parts[2] + ' 周' + weekdays[date.getDay()];
  }

  /**
   * "YYYY-MM-DD" → "X月X日 星期X"
   * 用于详细日期显示
   */
  static formatDate(dateStr: string): string {
    if (!dateStr) return '';
    const parts = dateStr.split('-');
    if (parts.length < 3) return dateStr;
    const date = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10));
    const weekdays: string[] = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];
    return (date.getMonth() + 1) + '月' + date.getDate() + '日 ' + weekdays[date.getDay()];
  }

  /**
   * 天气代码 → 背景动图路径（rawfile/back/）
   * 只有晴、雨、阴三种天气有动图，其他天气返回空字符串（用默认渐变背景）
   */
  static getWeatherBackgroundGif(iconCode: string | number): string {
    const code: number = typeof iconCode === 'string' ? parseInt(iconCode, 10) : iconCode;
    if (isNaN(code)) return '';
    // 晴：100(晴)、150(晴转多云)、900(热)
    if (code === 100 || code === 150 || code === 900) {
      return 'back/晴空蓝天白云_爱给网_aigei_com.gif';
    }
    // 所有雨类：300-399
    if (code >= 300 && code < 400) {
      return 'back/下雨天气雨丝雨滴雨点子gif图素材_爱给网_aigei_com.gif';
    }
    // 阴/多云：104(阴)、101(多云)、102(少云)、103(晴间多云)
    if (code === 104 || code === 101 || code === 102 || code === 103) {
      return 'back/阴天天空白云翻滚实拍GIF图片制作素材下载_爱给网_aigei_com.gif';
    }
    // 其他天气（多云、雪、雾、霾等）无动图，用默认渐变背景
    return '';
  }

  /**
   * 天气代码 → 粒子动画类型（WeatherParticleLayer 使用）
   * - halo: 晴/热      → 太阳光晕（呼吸动画）
   * - rain: 雨类/雷雨  → 斜落雨滴
   * - snow: 雪类       → 飘落雪花
   * - fog:  雾/霾      → 缓慢漂移的淡雾
   * - none: 阴/多云等  → 无粒子（保留原有动图/渐变背景）
   */
  static getParticleType(iconCode: string | number): string {
    const code: number = typeof iconCode === 'string' ? parseInt(iconCode, 10) : iconCode;
    if (isNaN(code)) {
      return 'none';
    }
    // 晴：100(晴)、150(晴转多云)、900(热)
    if (code === 100 || code === 150 || code === 900) {
      return 'halo';
    }
    // 所有雨类（含雷雨 302/303/304）：300-399
    if (code >= 300 && code < 400) {
      return 'rain';
    }
    // 所有雪类：400-499
    if (code >= 400 && code < 500) {
      return 'snow';
    }
    // 雾/霾：500-515
    if (code >= 500 && code <= 515) {
      return 'fog';
    }
    return 'none';
  }

  /**
   * 获取今天的日期，格式 "YYYY-MM-DD"
   */
  static getTodayDate(): string {
    const d = new Date();
    // padStart(2, '0')：不足两位前面补0，如 8 → "08"
    const m = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    return d.getFullYear() + '-' + m + '-' + day;
  }

  /**
   * 获取今天的中文日期，格式 "YYYY年M月D日"
   * 用于 AI 提示词中的日期上下文
   */
  static getTodayText(): string {
    const d = new Date();
    return d.getFullYear() + '年' + (d.getMonth() + 1) + '月' + d.getDate() + '日';
  }

  // ============================================================
  // 空气质量与紫外线
  // ============================================================

  /**
   * AQI 数值 → 中文等级
   */
  static getAqiText(aqi: number): string {
    if (aqi <= 50) return '优';
    if (aqi <= 100) return '良';
    if (aqi <= 150) return '轻度污染';
    if (aqi <= 200) return '中度污染';
    if (aqi <= 300) return '重度污染';
    return '严重污染';
  }

  /**
   * AQI 数值 → 对应颜色
   */
  static getAqiColor(aqi: number): string {
    if (aqi <= 50) return '#00C853';   // 优-绿色
    if (aqi <= 100) return '#FFEB3B';  // 良-黄色
    if (aqi <= 150) return '#FF9800';  // 轻度-橙色
    if (aqi <= 200) return '#F44336';  // 中度-红色
    if (aqi <= 300) return '#8E24AA';  // 重度-紫色
    return '#7E0023';                   // 严重-褐红色
  }

  /**
   * 紫外线指数 → 中文等级
   */
  static getUvLevelText(uv: number): string {
    if (uv <= 2) return '弱';
    if (uv <= 5) return '中等';
    if (uv <= 7) return '强';
    if (uv <= 10) return '很强';
    return '极强';
  }

  // ============================================================
  // 日期辅助方法
  // ============================================================

  /**
   * 从日期字符串获取星期几（如"周一"）
   * 用于多日预报列表显示
   */
  static getWeekdayFromDate(dateStr: string): string {
    if (!dateStr) return '';
    const parts = dateStr.split('-');
    if (parts.length < 3) return dateStr;
    const date = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10));
    const weekdays: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
    return weekdays[date.getDay()];
  }

  /**
   * 判断某天是否为今天
   * 用于多日预报中高亮"今天"那一行
   */
  static isToday(dateStr: string): boolean {
    return dateStr === WeatherUtils.getTodayDate();
  }
}
