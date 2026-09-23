export class Constants {

  static readonly WEATHER_API_KEY: string = 'YOUR_UAPIS_API_KEY';
  static readonly WEATHER_API_BASE_URL: string = 'https://uapis.cn/api/v1/misc/weather';

  static readonly ALARM_API_URL: string = 'http://101.35.2.25/api/tianqi/tqyb.php';
  static readonly ALARM_DETAIL_URL: string = 'http://101.35.2.25/api/tianqi/yj.php';
  static readonly ALARM_API_USER_ID: string = '10020197';
  static readonly ALARM_API_USER_KEY: string = 'YOUR_ALARM_API_USER_KEY';

  static readonly KIMI_API_KEY: string = 'YOUR_KIMI_API_KEY';
  static readonly KIMI_BASE_URL: string = 'https://api.moonshot.cn/v1';
  static readonly KIMI_MODEL: string = 'kimi-k2.6';
  static readonly AI_SYSTEM_PROMPT: string =
    '你是一个友好的AI助手，擅长结合天气信息回答用户问题。' +
    '请使用纯文本回复，不要使用任何 Markdown 格式标记（不要使用 *、**、#、- 以及数字编号列表等符号）。';

  static readonly DEFAULT_CITY: string = '西安';

  // 热门城市列表（首页搜索建议 + 城市管理页添加建议共用）
  static readonly HOT_CITY_LIST: string[] = [
    '北京', '上海', '广州', '深圳', '杭州', '成都', '武汉', '西安',
    '南京', '重庆', '天津', '苏州', '郑州', '长沙', '青岛', '宁波',
    '厦门', '福州', '济南', '哈尔滨', '沈阳', '大连', '合肥', '无锡',
    '佛山', '东莞', '昆明', '长春', '石家庄', '常州', '泉州', '南宁',
    '温州', '南昌', '贵阳', '烟台', '太原', '兰州', '海口', '珠海'
  ];

  static readonly HTTP_TIMEOUT: number = 15000;


  static readonly PREFS_NAME: string = 'harbor_life_prefs';
  static readonly KEY_VOICE_INPUT: string = 'voice_input';
  static readonly KEY_AUTO_SPEAK: string = 'auto_speak';
  static readonly KEY_VOICE_SPEAK: string = 'voice_speak';
  static readonly KEY_ALERT_NOTIFY: string = 'alert_notify';
  static readonly KEY_AI_MODE: string = 'ai_mode';
  static readonly KEY_TEMP_UNIT: string = 'temp_unit';
  static readonly KEY_THEME: string = 'theme_mode';
  static readonly KEY_SEARCH_HISTORY: string = 'search_history';

  static readonly STORAGE_WEATHER: string = 'weatherData';
  static readonly STORAGE_VOICE_INPUT: string = 'settings_voiceInput';
  static readonly STORAGE_AUTO_SPEAK: string = 'settings_autoSpeak';
  static readonly STORAGE_VOICE_SPEAK: string = 'settings_voiceSpeak';
  static readonly STORAGE_ALERT_NOTIFY: string = 'settings_alertNotify';
  static readonly STORAGE_AI_MODE: string = 'settings_aiMode';
  static readonly STORAGE_TEMP_UNIT: string = 'settings_tempUnit';
  static readonly STORAGE_THEME: string = 'settings_themeMode';
  // 主题模式：auto=跟随系统，light=强制浅色，dark=强制深色
  static readonly THEME_AUTO: string = 'auto';
  static readonly THEME_LIGHT: string = 'light';
  static readonly THEME_DARK: string = 'dark';
  // 城市列表版本号（城市管理页每次变更自增，首页 @StorageProp + @Watch 监听刷新）
  static readonly STORAGE_CITY_LIST_VERSION: string = 'cityListVersion';
}
