import { Constants } from '../common/Constants';
import { WeatherApi } from '../api/WeatherApi';
import { AlarmApi } from '../api/AlarmApi';
import {
  WeatherResponse,
  HourlyForecastItem,
  ForecastItem,
  WeatherAlarm,
  WeatherSnapshot,
  LoadStatus
} from '../model/WeatherModels';
import { WeatherUtils } from '../utils/WeatherUtils';
import { LocationHelper } from '../utils/LocationHelper';
import { NotificationService } from '../service/NotificationService';
import { CityDb, City } from '../db/CityDb';
import { WidgetManager } from '../common/WidgetManager';
import { AqiCard } from '../components/AqiCard';
import { CurrentWeatherCard } from '../components/CurrentWeatherCard';
import { HourlySection } from '../components/HourlySection';
import { DailySection } from '../components/DailySection';
import { common, abilityAccessCtrl } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { componentSnapshot, router, promptAction } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';

// 城市显示：区/县优先，其次城市名
function displayCityName(data: WeatherResponse): string {
  if (data.district && data.district.length > 0) return data.district;
  if (data.city && data.city.length > 0) return data.city;
  if (data.province && data.province.length > 0) return data.province;
  return '未知';
}

// 预警级别 -> 颜色
function alarmColor(level: string): string {
  if (!level) return '#FA8C16';
  if (level.indexOf('红色') >= 0) return '#F5222D';
  if (level.indexOf('橙色') >= 0) return '#FA8C16';
  if (level.indexOf('黄色') >= 0) return '#ffefdb1e';
  if (level.indexOf('蓝色') >= 0) return '#1890FF';
  return '#FA8C16';
}

@Component
export struct HomePage {
  @StorageProp('settings_tempUnit') tempUnit: string = 'c';
  @StorageProp('settings_alertNotify') alertNotify: boolean = true;

  @State weather: WeatherResponse | null = null;
  @State hourlyList: HourlyForecastItem[] = [];
  @State dailyList: ForecastItem[] = [];
  @State alarms: WeatherAlarm[] = [];
  @State status: LoadStatus = LoadStatus.LOADING;
  @State errorMsg: string = '网络异常，请稍后重试';
  @State currentCity: string = '定位中...';
  @State locating: boolean = false;
  @State currentAlarmIndex: number = 0;
  @State isRefreshing: boolean = false;
  @State showAlarmDetail: boolean = false;
  @State searchText: string = '';
  @State showSearchSuggestions: boolean = false;
  @State favoriteCities: City[] = [];
  @State showCitySheet: boolean = false;
  // 城市列表版本号：城市管理页每次变更后自增，这里监听并刷新
  @StorageProp('cityListVersion') @Watch('onCityListVersionChanged') cityListVersion: number = 0;

  private loadedCity: string = Constants.DEFAULT_CITY;
  private sentAlarmIds: string[] = []; // 已发送过通知的预警编号（去重用）

  aboutToAppear(): void {
    // 启动时从数据库读当前城市并加载天气（没有则用默认城市）
    this.initFromDb();
  }

  // 启动初始化：建库 + 读当前城市 + 加载天气
  private async initFromDb(): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await CityDb.initDb(ctx);
      this.favoriteCities = await CityDb.getAllCities();
      const current: City | null = await CityDb.getCurrentCity();
      if (current) {
        await this.loadCity(current.cityName);
      } else {
        await this.loadCity(Constants.DEFAULT_CITY);
      }
    } catch (e) {
      // 数据库异常时降级到默认城市，不影响主流程
      await this.loadCity(Constants.DEFAULT_CITY);
    }
  }

  // 城市列表版本变化（从城市管理页返回/切换后触发）：刷新列表，当前城市变化则重新加载
  private onCityListVersionChanged(): void {
    this.refreshFromDb();
  }

  private async refreshFromDb(): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await CityDb.initDb(ctx);
      this.favoriteCities = await CityDb.getAllCities();
      const current: City | null = await CityDb.getCurrentCity();
      if (current && current.cityName !== this.loadedCity) {
        await this.loadCity(current.cityName);
      }
    } catch (e) {
      // 忽略，保持当前显示
    }
  }

  // 打开城市切换弹窗前刷新关注列表（保证数据最新）
  private async refreshCityList(): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await CityDb.initDb(ctx);
      this.favoriteCities = await CityDb.getAllCities();
    } catch (e) {
      // 忽略，保留已有列表
    }
  }

  // 弹窗内点击城市：设为当前城市并加载天气
  private async switchCity(city: City): Promise<void> {
    if (city.isCurrent === 1) {
      this.showCitySheet = false;
      return;
    }
    try {
      await CityDb.setCurrentCity(city.id);
      this.favoriteCities = await CityDb.getAllCities();
      this.showCitySheet = false;
      await this.loadCity(city.cityName);
    } catch (e) {
      this.toast('切换失败，请重试');
    }
  }

  // 定位：通过系统位置服务获取经纬度 -> 鸿蒙原生逆地理编码 -> 加载天气
  private async locateAndLoad(): Promise<void> {
    if (this.locating) {
      return;
    }
    this.locating = true;
    this.status = LoadStatus.LOADING;
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      // 1. 获取经纬度
      const loc = await LocationHelper.requestLocation(ctx);
      // 2. 鸿蒙原生逆地理编码得到城市名
      const request: geoLocationManager.ReverseGeoCodeRequest = {
        latitude: loc.latitude,
        longitude: loc.longitude,
        locale: 'zh',
        maxItems: 1
      };
      const result = await geoLocationManager.getAddressesFromLocation(request);
      const placeName: string = result && result.length > 0 ? (result[0].placeName || '') : '';
      if (!placeName || placeName.length === 0) {
        this.toast('无法解析当前位置的城市名');
        // 降级到默认城市
        await this.loadCity(Constants.DEFAULT_CITY);
        return;
      }
      // 3. 从地名中提取城市名
      const cityName: string = this.extractCityName(placeName);
      // 4. 加载该城市天气
      await this.loadCity(cityName);
      this.toast('已定位到 ' + this.currentCity);
    } catch (e) {
      const msg: string = (e as Error).message || '定位失败';
      this.toast(msg);
      // 定位失败降级到默认城市
      await this.loadCity(Constants.DEFAULT_CITY);
    } finally {
      this.locating = false;
    }
  }

  // 从逆地理返回的地名中提取城市名
  private extractCityName(placeName: string): string {
    if (!placeName) return Constants.DEFAULT_CITY;
    // 直辖市直接返回
    const directCities: string[] = ['北京', '上海', '天津', '重庆'];
    for (let i = 0; i < directCities.length; i++) {
      if (placeName.indexOf(directCities[i]) >= 0) {
        return directCities[i];
      }
    }
    // 匹配 "XX市" 格式
    const match = placeName.match(/^(.+?)(?:市|盟|自治州|地区)/);
    if (match && match[1]) {
      return match[1];
    }
    return placeName;
  }

  // 双接口加载：实况+24小时 & 7天预报 + 独立预警接口
  private async loadCity(city: string): Promise<void> {
    this.status = LoadStatus.LOADING;
    try {
      const realtime: WeatherResponse = await WeatherApi.getRealtimeWithHourly(city);
      const weekly: WeatherResponse = await WeatherApi.get7DayForecast(city);

      this.weather = realtime;
      this.hourlyList = realtime.hourly_forecast ? realtime.hourly_forecast.slice(0, 24) : [];
      this.dailyList = (weekly.forecast ? weekly.forecast : []).slice(0, 7);
      this.loadedCity = city;
      this.currentCity = displayCityName(realtime);
      this.currentAlarmIndex = 0;

      // 预警：优先用独立预警 API，天气接口自带的 alarm 作为备用
      let alarmList: WeatherAlarm[] = HomePage.getAlarms(realtime);
      try {
        const cityAlarms: WeatherAlarm[] = await AlarmApi.getCityAlarms(this.currentCity);
        if (cityAlarms.length > 0) {
          alarmList = cityAlarms;
        }
      } catch (e) {
        // 独立预警接口失败时使用天气接口自带数据
      }
      this.alarms = alarmList;

      this.status = LoadStatus.SUCCESS;

      // 共享天气快照给 AI 页
      this.publishSnapshot();

      // 预警通知：有警告必须弹通知栏（受设置开关控制），每条警告对应一条通知
      // 去重：同一条预警只通知一次，后续刷新不再重复推送
      if (this.alarms.length > 0 && this.alertNotify) {
        const newAlarms: WeatherAlarm[] = [];
        for (let i = 0; i < this.alarms.length; i++) {
          const alarm: WeatherAlarm = this.alarms[i];
          if (alarm.id && alarm.id.length > 0 && this.sentAlarmIds.indexOf(alarm.id) < 0) {
            newAlarms.push(alarm);
            this.sentAlarmIds.push(alarm.id);
          }
        }
        if (newAlarms.length > 0) {
          NotificationService.publishAlarmNotifications(newAlarms, this.currentCity);
        }
      }
    } catch (e) {
      this.errorMsg = (e as Error).message || '网络异常，请稍后重试';
      this.status = LoadStatus.ERROR;
    }
  }

  // alarm 字段容错（兼容 alerts 旧字段）
  private static getAlarms(data: WeatherResponse): WeatherAlarm[] {
    const src: WeatherAlarm[] | undefined = data.alarm ? data.alarm : data.alerts;
    if (!src) {
      return [];
    }
    const result: WeatherAlarm[] = [];
    for (let i = 0; i < src.length; i++) {
      result.push(src[i]);
    }
    return result;
  }

  private publishSnapshot(): void {
    const w = this.weather;
    if (!w) {
      return;
    }
    const snap: WeatherSnapshot = {
      city: this.currentCity,
      weather: w.weather || '',
      weatherIcon: w.weather_icon || '104',
      temperature: w.temperature || 0,
      feelsLike: w.feels_like !== undefined ? w.feels_like : w.temperature,
      humidity: w.humidity || 0,
      windDirection: w.wind_direction || '',
      windPower: w.wind_power || '',
      aqiCategory: w.aqi_category || '',
      tempMax: w.temp_max !== undefined ? w.temp_max : w.temperature,
      tempMin: w.temp_min !== undefined ? w.temp_min : w.temperature,
      reportTime: w.report_time || '',
      alarms: this.alarms,
      dateText: WeatherUtils.getTodayText(),
      daily: this.dailyList
    };
    AppStorage.setOrCreate(Constants.STORAGE_WEATHER, snap);
    // 同步推送到桌面服务卡片（有卡片时更新，无卡片静默跳过）
    WidgetManager.pushWeather(snap);
  }

  // 统一提示（getPromptAction().showToast 标注 @throws，包一层避免编译警告）
  private toast(message: string): void {
    try {
      this.toast(message);
    } catch (e) {
      // toast 失败不影响主流程，忽略
    }
  }

  // 下拉刷新 / 失败重试：重新加载当前城市
  private async refresh(): Promise<void> {
    this.isRefreshing = true;
    try {
      await this.loadCity(this.loadedCity);
    } finally {
      this.isRefreshing = false;
    }
  }

  // 点击某天预报 → 跳转天气详情页（路由传参：城市 + 当天预报对象）
  private openDayDetail(item: ForecastItem): void {
    try {
      this.getUIContext().getRouter().pushUrl({
        url: 'pages/DayDetail',
        params: { city: this.currentCity, day: item }
      });
    } catch (e) {
      this.toast('打开详情失败');
    }
  }

  // 搜索城市天气
  private async searchCity(city: string): Promise<void> {
    if (!city || city.trim().length === 0) {
      return;
    }
    const trimmed = city.trim();
    this.showSearchSuggestions = false;
    this.searchText = '';
    await this.loadCity(trimmed);
  }

  // 获取搜索建议（从热门城市列表中过滤）
  private getSearchSuggestions(): string[] {
    if (!this.searchText || this.searchText.length === 0) {
      return [];
    }
    const result: string[] = [];
    for (let i = 0; i < Constants.HOT_CITY_LIST.length; i++) {
      if (Constants.HOT_CITY_LIST[i].indexOf(this.searchText) >= 0) {
        result.push(Constants.HOT_CITY_LIST[i]);
        if (result.length >= 8) break;
      }
    }
    return result;
  }


  build() {
    Stack() {
      // 底层：天气背景图（根据天气代码切换）
      if (this.weather) {
        Image($rawfile(WeatherUtils.getWeatherBackgroundPath(this.weather.weather_icon)))
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
        // 半透明遮罩，让前景内容更清晰（深浅色模式下自动切换深浅遮罩）
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.weather_bg_mask'))
      }

      // 上层：页面内容
      Column() {
        this.TopBar();
        this.SearchBar();
        if (this.status === LoadStatus.LOADING) {
          this.LoadingView();
        } else if (this.status === LoadStatus.ERROR) {
          this.ErrorView();
        } else if (this.weather) {
          this.ContentView();
        } else {
          this.EmptyView();
        }
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
    // 城市切换底部弹窗
    .bindSheet($$this.showCitySheet, this.CitySheet(), {
      height: 500,
      showClose: true,
      dragBar: true,
      backgroundColor: $r('app.color.card_bg')
    })
  }

  // 搜索框 + 搜索建议
  @Builder
  SearchBar() {
    Column() {
      Row() {
        TextInput({ placeholder: '输入城市名搜索天气', text: this.searchText })
          .layoutWeight(1)
          .height(36)
          .fontSize(14)
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_tertiary'))
          .backgroundColor($r('app.color.card_bg'))
          .borderRadius(18)
          .padding({ left: 16, right: 16 })
          .onChange((value: string) => {
            this.searchText = value;
            this.showSearchSuggestions = value.length > 0;
          })
          .onSubmit(() => {
            if (this.searchText && this.searchText.trim().length > 0) {
              this.searchCity(this.searchText);
            }
          })
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(18)
          .fontColor([$r('app.color.text_secondary')])
          .margin({ left: 10 })
          .onClick(() => {
            if (this.searchText && this.searchText.trim().length > 0) {
              this.searchCity(this.searchText);
            }
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16 })

      // 搜索建议列表
      if (this.showSearchSuggestions && this.getSearchSuggestions().length > 0) {
        Column() {
          ForEach(this.getSearchSuggestions(), (item: string) => {
            Text(item)
              .fontSize(14)
              .fontColor($r('app.color.text_primary'))
              .padding({ left: 16, right: 16, top: 12, bottom: 12 })
              .width('100%')
              .onClick(() => {
                this.searchCity(item);
              })
            Divider()
              .color($r('app.color.divider'))
              .strokeWidth(1)
              .margin({ left: 16 })
          }, (item: string) => item)
        }
        .width('92%')
        .backgroundColor($r('app.color.card_bg'))
        .borderRadius(12)
        .margin({ top: 6 })
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .padding({ top: 4, bottom: 4 })
  }

  // 顶部栏：定位图标（点击定位）+ 城市名（点击弹出城市切换）+ 右侧刷新
  @Builder
  TopBar() {
    Row() {
      Image($rawfile('image/定位 .png'))
        .width(20)
        .height(20)
        .objectFit(ImageFit.Contain)
        .margin({ right: 8 })
        .onClick(() => {
          this.locateAndLoad();
        })

      Row() {
        Text(this.currentCity)
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        SymbolGlyph($r('sys.symbol.chevron_down'))
          .fontSize(13)
          .fontColor([$r('app.color.text_tertiary')])
          .margin({ left: 3 })
      }
      .alignItems(VerticalAlign.Center)
      .layoutWeight(1)
      .onClick(() => {
        this.refreshCityList();
        this.showCitySheet = true;
      })

      Image($rawfile('image/刷新 (1).png'))
        .width(22)
        .height(22)
        .objectFit(ImageFit.Contain)
        .onClick(() => {
          this.refresh();
        })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 14, bottom: 8 })
    .alignItems(VerticalAlign.Center)
  }

  // 城市切换底部弹窗（半屏）：关注城市列表 + 管理入口
  @Builder
  CitySheet() {
    Column() {
      Text('切换城市')
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
        .textAlign(TextAlign.Start)
        .padding({ left: 20, top: 16, bottom: 12 })

      if (this.favoriteCities.length === 0) {
        Column() {
          Text('暂无关注城市')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
          Text('可前往「城市管理」搜索添加')
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .margin({ top: 6 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        List({ space: 8 }) {
          ForEach(this.favoriteCities, (city: City) => {
            ListItem() {
              Row() {
                Text(city.cityName)
                  .fontSize(16)
                  .fontWeight(city.isCurrent === 1 ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(city.isCurrent === 1 ? $r('app.color.brand_blue') : $r('app.color.text_primary'))
                  .layoutWeight(1)
                if (city.isCurrent === 1) {
                  Text('当前')
                    .fontSize(11)
                    .fontColor($r('app.color.brand_blue'))
                    .backgroundColor($r('app.color.brand_blue_light'))
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(8)
                }
              }
              .width('100%')
              .height(46)
              .padding({ left: 20, right: 20 })
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                this.switchCity(city);
              })
            }
          }, (city: City) => city.id.toString())
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }

      Button('管理城市')
        .width('100%')
        .height(46)
        .margin({ left: 16, right: 16, top: 12, bottom: 16 })
        .backgroundColor($r('app.color.brand_blue'))
        .fontColor('#FFFFFF')
        .fontSize(15)
        .onClick(() => {
          this.showCitySheet = false;
          this.getUIContext().getRouter().pushUrl({ url: 'pages/CityManage' });
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.card_bg'))
  }

  @Builder
  LoadingView() {
    Column() {
      LoadingProgress()
        .width(44)
        .height(44)
        .color($r('app.color.brand_blue'))
        .margin({ bottom: 10 })
      Text('加载中...')
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  ErrorView() {
    Column() {
      Text(this.errorMsg)
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .margin({ bottom: 16 })
      Button('重试', { type: ButtonType.Capsule })
        .height(38)
        .padding({ left: 28, right: 28 })
        .backgroundColor($r('app.color.brand_blue'))
        .fontColor('#FFFFFF')
        .onClick(() => {
          this.refresh();
        })
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  EmptyView() {
    Column() {
      Text('暂无数据')
        .fontSize(15)
        .fontColor($r('app.color.text_secondary'))
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
  }

  // 分享天气卡片：权限申请 -> 组件截图 -> 编码写入相册
  private async shareWeatherCard(): Promise<void> {
    if (!this.weather) {
      return;
    }
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    if (!context) {
      this.toast('获取应用上下文失败');
      return;
    }
    // 1. 申请相册写入权限（WRITE_IMAGEVIDEO 为 user_grant 权限，首次会弹系统授权框）
    const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    try {
      const res = await atManager.requestPermissionsFromUser(context, ['ohos.permission.WRITE_IMAGEVIDEO']);
      if (res.authResults.length > 0 && res.authResults[0] !== 0) {
        this.toast('需要相册权限才能保存天气卡片');
        return;
      }
    } catch (e) {
      this.toast('相册权限请求失败');
      return;
    }
    this.toast('正在生成分享图...');
    // 2. 截取天气卡片组件（id 为 weatherShareCard，只截卡片本体）
    this.getUIContext().getComponentSnapshot().get('weatherShareCard', (error: BusinessError, pixelMap: image.PixelMap) => {
      if (error || !pixelMap) {
        this.toast('生成图片失败，请重试');
        return;
      }
      this.saveWeatherCardImage(context, pixelMap);
    });
  }

  // 把截图的 PixelMap 编码为 JPEG 并写入系统相册
  private async saveWeatherCardImage(context: common.UIAbilityContext, pixelMap: image.PixelMap): Promise<void> {
    try {
      // 3. 在相册创建一张 jpg（返回可写 uri）
      const helper: photoAccessHelper.PhotoAccessHelper = photoAccessHelper.getPhotoAccessHelper(context);
      const uri: string = await helper.createAsset(photoAccessHelper.PhotoType.IMAGE, 'jpg');
      // 4. 打开文件句柄，用 imagePacker 压缩编码后写入
      const file: fs.File = await fs.open(uri, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
      try {
        const packer: image.ImagePacker = image.createImagePacker();
        try {
          const options: image.PackingOption = { format: 'image/jpeg', quality: 95 };
          await packer.packToFile(pixelMap, file.fd, options);
        } finally {
          await packer.release();
        }
      } finally {
        await fs.close(file);
      }
      this.toast('天气卡片已保存到相册');
    } catch (e) {
      this.toast('保存失败，请重试');
    } finally {
      try {
        await pixelMap.release();
      } catch (e) {
        // 截图释放失败不影响保存结果
      }
    }
  }

  @Builder
  ContentView() {
    Refresh({ refreshing: this.isRefreshing, offset: 80, friction: 100 }) {
      Scroll() {
        Column() {
        // 预警横幅放最顶部（有预警优先展示，符合预警优先级）
        this.AlarmSection();
        // 天气大卡片 + 右上角分享按钮（按钮是卡片的外层兄弟节点，截图不会包含按钮）
        Stack({ alignContent: Alignment.TopEnd }) {
          CurrentWeatherCard({ weather: this.weather, tempUnit: this.tempUnit });
          Text('分享')
            .fontSize(12)
            .fontColor($r('app.color.weather_card_metric'))
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .borderRadius(14)
            .backgroundColor($r('app.color.weather_card_mask'))
            .margin({ top: 10, right: 10 })
            .onClick(() => {
              this.shareWeatherCard();
            })
        }
        // AQI 空气质量 + 紫外线卡片（数据来自实时接口扩展字段，缺失时自动隐藏）
        AqiCard({
          aqi: this.weather && this.weather.aqi !== undefined ? this.weather.aqi : -1,
          uv: this.weather && this.weather.uv !== undefined ? this.weather.uv : -1,
          aqiPrimary: this.weather && this.weather.aqi_primary ? this.weather.aqi_primary : ''
        });
        HourlySection({ hourlyList: this.hourlyList, tempUnit: this.tempUnit });
        DailySection({
          dailyList: this.dailyList,
          tempUnit: this.tempUnit,
          onDayClick: (item: ForecastItem) => this.openDayDetail(item)
        });
      }
      .padding({ left: 16, right: 16, top: 8, bottom: 28 })
      .width('100%')
    }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
      .width('100%')
    }
    .onRefreshing(() => {
      this.refresh();
    })
  }

  // 天气预警：多条左右切换（Swiper），点击看详情
  @Builder
  AlarmSection() {
    Column() {
      Text('天气预警')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 10 })

      if (this.alarms.length > 0) {
        Swiper() {
          ForEach(this.alarms, (alarm: WeatherAlarm, index: number) => {
            Row() {
              SymbolGlyph($r('sys.symbol.bell_fill'))
                .fontSize(22)
                .fontColor(['#FA8C16'])
                .margin({ right: 10 })

              Column() {
                Row() {
                  Text(alarm.title || '天气预警')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.warning_text'))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(alarm.level || '')
                    .fontSize(11)
                    .fontColor('#FFFFFF')
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(8)
                    .backgroundColor(alarmColor(alarm.level))
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                Text(alarm.text || '')
                  .fontSize(12)
                  .fontColor($r('app.color.warning_text'))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .margin({ top: 4 })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding(14)
            .borderRadius(14)
            .backgroundColor($r('app.color.warning_bg'))
            .border({ width: 1, color: $r('app.color.warning_border') })
            .onClick(() => {
              this.currentAlarmIndex = index;
              this.showAlarmDetail = true;
            })
          }, (alarm: WeatherAlarm, index: number) => (alarm.title || '') + '_' + index)
        }
        .width('100%')
        .height(86)
        .indicator(true)
        .loop(false)
        .onChange((index: number) => {
          this.currentAlarmIndex = index;
        })
      } else {
        Row() {
          SymbolGlyph($r('sys.symbol.bell'))
            .fontSize(20)
            .fontColor(['#BBBBBB'])
            .margin({ right: 8 })
          Text('当前暂无天气预警')
            .fontSize(13)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .padding(14)
        .borderRadius(14)
        .backgroundColor($r('app.color.card_bg'))
      }
    }
    .width('100%')
    .margin({ top: 16 })
    .bindSheet($$this.showAlarmDetail, this.AlarmDetailSheet(), {
      height: 380,
      showClose: true,
      dragBar: true,
      backgroundColor: $r('app.color.card_bg')
    })
  }

  // 预警详情底部弹层
  @Builder
  AlarmDetailSheet() {
    Column() {
      if (this.alarms.length > 0) {
        Row() {
          Text(this.alarms[this.currentAlarmIndex].title || '天气预警')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
            .layoutWeight(1)
          Text(this.alarms[this.currentAlarmIndex].level || '')
            .fontSize(12)
            .fontColor('#FFFFFF')
            .padding({ left: 10, right: 10, top: 3, bottom: 3 })
            .borderRadius(10)
            .backgroundColor(alarmColor(this.alarms[this.currentAlarmIndex].level))
        }
        .width('100%')

        Row() {
          Text('发布单位：' + (this.alarms[this.currentAlarmIndex].publisher || '未知'))
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
          Text('发布时间：' + (this.alarms[this.currentAlarmIndex].publish_time || '未知'))
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
        }
        .width('100%')
        .margin({ top: 8 })

        Text(this.alarms[this.currentAlarmIndex].text || '暂无详情')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .lineHeight(22)
          .width('100%')
          .margin({ top: 12 })
          .textAlign(TextAlign.Start)

        if (this.alarms[this.currentAlarmIndex].guidance &&
            this.alarms[this.currentAlarmIndex].guidance.length > 0) {
          Column() {
            Text('防御指南：')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .alignSelf(ItemAlign.Start)
            ForEach(this.alarms[this.currentAlarmIndex].guidance, (g: string, i: number) => {
              Text((i + 1) + '. ' + g)
                .fontSize(13)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
                .margin({ top: 4 })
                .textAlign(TextAlign.Start)
            }, (g: string, i: number) => g + '_' + i)
          }
          .width('100%')
          .margin({ top: 12 })
          .alignItems(HorizontalAlign.Start)
        }
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 16, bottom: 24 })
  }
}
