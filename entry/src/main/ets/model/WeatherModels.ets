export interface WeatherResponse {
  // ---------- 地理位置信息 ----------
  province: string;   // 省份，如"陕西省"
  city: string;       // 城市，如"西安市"
  district: string;   // 区县，如"雁塔区"
  adcode: string;     // 行政区划代码

  // ---------- 当前天气基本信息 ----------
  weather: string;        // 中文天气描述，如"多云"、"小雨"
  weather_icon: string;   // 天气代码，如"100"（晴）、"305"（小雨），用于映射本地图标
  temperature: number;    // 当前温度（摄氏度）
  wind_direction: string; // 风向，如"东北风"
  wind_power: string;     // 风力，如"2级"
  humidity: number;       // 湿度（百分比）
  report_time: string;    // 数据发布时间

  // ---------- 扩展信息（extended=true 时返回，可选） ----------
  feels_like?: number;    // 体感温度
  visibility?: number;    // 能见度（km）
  pressure?: number;      // 气压（hPa）
  uv?: number;            // 紫外线指数
  precipitation?: number; // 降水量
  cloud?: number;         // 云量
  aqi?: number;           // 空气质量指数
  aqi_level?: number;     // 空气质量等级（1-6）
  aqi_category?: string;  // 空气质量类别，如"优"、"良"
  aqi_primary?: string;   // 首要污染物

  // ---------- 当日最高/最低温 ----------
  temp_max?: number;  // 当日最高温
  temp_min?: number;  // 当日最低温

  // ---------- 24小时预报（hourly=true 时返回） ----------
  hourly_forecast?: HourlyForecastItem[];

  // ---------- 多日预报（forecast=true 时返回，取前7天） ----------
  forecast?: ForecastItem[];

  // ---------- 天气预警 ----------
  // 注意：UAPI 接口实际不返回预警数据，预警由独立的 AlarmApi 获取
  // 这里保留字段是为了数据结构的完整性和兼容性
  alarm?: WeatherAlarm[];   // 预警信息（新字段名）
  alerts?: WeatherAlarm[];  // 预警信息（旧字段名，兼容用）
}

// ============================================================
// HourlyForecastItem - 24小时预报中的单小时数据
// ============================================================
export interface HourlyForecastItem {
  time: string;          // 时间，格式 YYYY-MM-DD HH:MM:SS
  temperature: number;   // 该小时温度
  weather: string;       // 该小时天气描述
  wind_direction: string;// 风向
  wind_speed: number;    // 风速
  wind_scale: string;    // 风力等级
  humidity: number;      // 湿度
  precip: number;        // 降水量
  feels_like: number;    // 体感温度
  visibility: number;    // 能见度
  pop: number;           // 降水概率
  uv_index: number;      // 紫外线指数
}

// ============================================================
// ForecastItem - 多日预报中的单日数据
// ============================================================
export interface ForecastItem {
  date: string;              // 日期，格式 YYYY-MM-DD
  week: string;              // 星期几，如"周一"
  temp_max: number;          // 当日最高温
  temp_min: number;          // 当日最低温
  weather_day: string;       // 白天天气描述
  weather_night: string;     // 夜间天气描述
  wind_dir_day: string;      // 白天风向
  wind_dir_night: string;    // 夜间风向
  wind_scale_day: string;    // 白天风力
  wind_scale_night: string;  // 夜间风力
  wind_speed_day: number;    // 白天风速
  humidity: number;          // 湿度
  precip: number;            // 降水量
  pop: number;               // 降水概率
  cloud: number;             // 云量
  uv_index: number;          // 紫外线指数
  sunrise: string;           // 日出时间
  sunset: string;            // 日落时间
}

// ============================================================
// WeatherAlarm - 天气预警单条数据
// 数据来源：接口盒子 tqyb.php（列表）+ yj.php（详情）
// ============================================================
export interface WeatherAlarm {
  id: string;           // 预警编号（唯一标识，用于通知去重）
  title: string;        // 预警标题，如"西安市气象台发布山洪灾害黄色预警"
  type: string;         // 预警类型，如"暴雨"、"雷电"、"山洪灾害事件"
  level: string;        // 预警等级，如"蓝色"、"黄色"、"橙色"、"红色"
  text: string;         // 预警详细内容（调用 yj.php 获取）
  publish_time: string; // 发布时间
  publisher: string;    // 发布单位
  guidance: string[];   // 防御指南（数组）
}

// ============================================================
// LoadStatus - 页面加载状态枚举
// 用于控制页面显示：加载中 / 成功 / 失败
// ============================================================
export enum LoadStatus {
  LOADING = 'loading',  // 加载中，显示 LoadingProgress
  SUCCESS = 'success',  // 加载成功，显示天气内容
  ERROR = 'error'       // 加载失败，显示错误提示和重试按钮
}

// ============================================================
/*WeatherSnapshot - 首页共享给 AI 页的天气快照
 *
 * 【为什么需要快照？】
 * 首页加载完天气后，把关键数据打包成快照存入 AppStorage，
 * AI 对话页通过 @StorageLink 读取快照，在用户提问时把天气信息注入提示词。
 * 这样 AI 就能结合当前天气回答问题，不需要重新请求天气接口。
 *
 * 【数据流向】
 * HomePage.loadCity() → publishSnapshot() → AppStorage.setOrCreate()
 *                                                         ↓
 * ChatPage @StorageLink('weatherData') ← 自动同步 ←──────┘
 *                                                         ↓
 * buildWeatherContext() → 拼入 AI 提示词 → 发送给 Kimi API
*/
export interface WeatherSnapshot {
  city: string;           // 城市名
  weather: string;        // 当前天气描述
  weatherIcon: string;    // 天气代码（用于AI页顶部卡片显示图标）
  temperature: number;    // 当前温度
  feelsLike: number;      // 体感温度
  humidity: number;       // 湿度
  windDirection: string;  // 风向
  windPower: string;      // 风力
  aqiCategory: string;    // 空气质量类别
  tempMax: number;        // 当日最高温
  tempMin: number;        // 当日最低温
  reportTime: string;     // 数据发布时间
  alarms: WeatherAlarm[]; // 天气预警列表
  dateText: string;       // 今天日期文本（如"8月19日 周三"）
  daily: ForecastItem[];  // 未来几天预报（AI回答未来天气用）
}
