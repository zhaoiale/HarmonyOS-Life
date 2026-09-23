/**
 * DayDetail.ets - 单日天气详情页
 *
 * 【入口】首页"未来7天"列表点击某天，router 传参进入：
 *   params: { city: string, day: ForecastItem }
 *
 * 【展示内容】
 * - 日期 / 城市 / 天气图标与描述（白天·夜间）
 * - 当日最高 / 最低温
 * - 指标网格：湿度、降水概率、云量、紫外线、日出、日落、风向风力
 * - 穿衣建议（基于天气描述的生活规则，非接口字段）
 */

import { router } from '@kit.ArkUI';
import { Constants } from '../common/Constants';
import { WeatherUtils } from '../utils/WeatherUtils';
import { ForecastItem } from '../model/WeatherModels';

// 路由参数结构
interface DayDetailParams {
  city: string;
  day: ForecastItem;
}

@Entry
@Component
struct DayDetail {
  @State city: string = '';
  @State day: ForecastItem | null = null;

  aboutToAppear(): void {
    const params = this.getUIContext().getRouter().getParams() as DayDetailParams;
    if (params) {
      this.city = params.city || Constants.DEFAULT_CITY;
      this.day = params.day || null;
    }
  }

  // 穿衣建议：基于天气描述的生活规则（客户端规则，非接口字段）
  private getDressTip(day: ForecastItem): string {
    const w: string = (day.weather_day || '') + (day.weather_night || '');
    if (w.indexOf('雪') >= 0) {
      return '有降雪，注意保暖防滑，建议穿厚羽绒服和防滑鞋';
    }
    if (w.indexOf('雷') >= 0) {
      return '有雷雨，减少户外活动，注意防雷安全';
    }
    if (w.indexOf('雨') >= 0) {
      return '有降雨，记得带伞，建议穿防水外套';
    }
    if (w.indexOf('晴') >= 0) {
      return '天气晴好，早晚温差较大，注意及时增减衣物';
    }
    if (w.indexOf('多云') >= 0) {
      return '多云天气，体感较舒适，建议穿长袖衬衫';
    }
    if (w.indexOf('阴') >= 0) {
      return '阴天体感偏凉，建议穿薄外套';
    }
    return '天气多变，建议根据实时气温增减衣物';
  }

  @Builder
  Header() {
    Row() {
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(20)
          .fontColor([$r('app.color.text_primary')])
        Text('返回')
          .fontSize(15)
          .fontColor($r('app.color.text_primary'))
      }
      .height(44)
      .padding({ left: 4, right: 14 })
      .alignItems(VerticalAlign.Center)
      .onClick(() => {
        this.getUIContext().getRouter().back();
      })

      Text('天气详情')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .textAlign(TextAlign.Start)
    }
    .width('100%')
    .height(52)
    .padding({ left: 8 })
    .backgroundColor($r('app.color.card_bg'))
    .alignItems(VerticalAlign.Center)
  }

  // 顶部：日期 + 城市 + 天气图标 + 温度范围
  @Builder
  SummaryCard(day: ForecastItem) {
    Column() {
      Row() {
        Column() {
          Text(WeatherUtils.isToday(day.date) ? '今天' : WeatherUtils.getWeekdayFromDate(day.date))
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text(WeatherUtils.formatForecastDate(day.date))
            .fontSize(12)
            .fontColor($r('app.color.text_tertiary'))
            .margin({ top: 4 })
          Text(this.city)
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Image($rawfile(WeatherUtils.getWeatherImageByDesc(day.weather_day)))
          .width(64)
          .height(64)
          .objectFit(ImageFit.Contain)
      }
      .width('100%')

      Text(day.weather_day || '')
        .fontSize(26)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ top: 12 })

      Text('夜间：' + (day.weather_night || '—'))
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .alignSelf(ItemAlign.Start)
        .margin({ top: 4 })

      Text(WeatherUtils.formatTempRange(day.temp_max, day.temp_min, 'c'))
        .fontSize(34)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.brand_blue'))
        .alignSelf(ItemAlign.Start)
        .margin({ top: 12 })
    }
    .width('100%')
    .padding(20)
    .borderRadius(16)
    .backgroundColor($r('app.color.card_bg'))
  }

  // 指标网格：2 列 × 4 行
  @Builder
  MetricsCard(day: ForecastItem) {
    Column() {
      Text('详细指标')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 12 })

      Row() {
        this.MetricItem('湿度', day.humidity + '%')
        this.MetricItem('降水概率', day.pop + '%')
      }
      .width('100%')

      Row() {
        this.MetricItem('云量', day.cloud + '%')
        this.MetricItem('紫外线', day.uv_index + ' ' + WeatherUtils.getUvLevelText(day.uv_index))
      }
      .width('100%')
      .margin({ top: 10 })

      Row() {
        this.MetricItem('日出', day.sunrise || '—')
        this.MetricItem('日落', day.sunset || '—')
      }
      .width('100%')
      .margin({ top: 10 })

      Row() {
        this.MetricItem('白天风向', (day.wind_dir_day || '—') + ' ' + (day.wind_scale_day || ''))
        this.MetricItem('夜间风向', (day.wind_dir_night || '—') + ' ' + (day.wind_scale_night || ''))
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .padding(16)
    .borderRadius(16)
    .backgroundColor($r('app.color.card_bg'))
    .margin({ top: 12 })
  }

  @Builder
  MetricItem(label: string, value: string) {
    Column() {
      Text(label)
        .fontSize(12)
        .fontColor($r('app.color.text_tertiary'))
      Text(value)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 4 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .layoutWeight(1)
    .padding(12)
    .borderRadius(12)
    .backgroundColor($r('app.color.page_bg'))
  }

  // 穿衣建议（生活规则提示）
  @Builder
  TipCard(day: ForecastItem) {
    Row() {
      SymbolGlyph($r('sys.symbol.square_and_pencil'))
        .fontSize(18)
        .fontColor([$r('app.color.brand_blue')])
        .margin({ right: 10 })
      Column() {
        Text('穿衣建议')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.text_primary'))
        Text(this.getDressTip(day))
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 3 })
          .lineHeight(20)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .padding(16)
    .borderRadius(16)
    .backgroundColor($r('app.color.card_bg'))
    .margin({ top: 12, bottom: 24 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Column() {
      this.Header()
      if (this.day) {
        Scroll() {
          Column() {
            this.SummaryCard(this.day)
            this.MetricsCard(this.day)
            this.TipCard(this.day)
          }
          .padding({ left: 16, right: 16, top: 12 })
          .width('100%')
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      } else {
        Column() {
          Text('暂无该日天气数据')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }
}
