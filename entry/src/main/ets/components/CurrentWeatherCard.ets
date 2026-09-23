/**
 * CurrentWeatherCard.ets - 顶部天气大卡片（纯展示组件）
 *
 * 【结构】动图/渐变背景 + 粒子动画层 + 温度/天气描述/三指标
 * 【分享截图】根 Stack 保留 id='weatherShareCard'，componentSnapshot 按此截图
 *   （分享按钮是外层兄弟节点，不参与截图，由 HomePage 放置）
 */

import { WeatherUtils } from '../utils/WeatherUtils';
import { WeatherResponse } from '../model/WeatherModels';
import { WeatherParticleLayer } from './WeatherParticleLayer';

@Component
export struct CurrentWeatherCard {
  @Prop weather: WeatherResponse | null = null;
  @Prop tempUnit: string = 'c';

  @Builder
  MetricItem(label: string, icon: Resource, value: string) {
    Row({ space: 8 }) {
      Image(icon)
        .width(20)
        .height(20)
        .objectFit(ImageFit.Contain)

      Text(label)
        .fontSize(10)
        .fontColor($r('app.color.weather_card_metric'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .flexShrink(1)

      Text(value)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.weather_card_temp'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .flexShrink(1)
    }
    .alignItems(VerticalAlign.Center)
    .justifyContent(FlexAlign.Center)
    .layoutWeight(1)
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      // 背景层：晴/雨/阴用动图，其他天气用渐变
      if (this.weather && WeatherUtils.getWeatherBackgroundGif(this.weather.weather_icon) !== '') {
        // 动图背景（绝对定位，不参与高度计算）
        Image($rawfile(WeatherUtils.getWeatherBackgroundGif(this.weather.weather_icon)))
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .position({ x: 0, y: 0 })
        // 半透明遮罩，让文字更清晰（深浅色模式下自动切换深浅遮罩）
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor($r('app.color.weather_card_mask'))
          .position({ x: 0, y: 0 })
      } else {
        // 默认渐变背景（绝对定位，不参与高度计算）
        Column()
          .width('100%')
          .height('100%')
          .linearGradient({
            angle: 135,
            colors: [
              [$r('app.color.weather_card_grad_start'), 0.0],
              [$r('app.color.weather_card_grad_end'), 1.0]
            ]
          })
          .position({ x: 0, y: 0 })
      }

      // 粒子动画层：Canvas + Animator，按天气渲染雨/雪/雾/光晕
      WeatherParticleLayer({ weatherIcon: this.weather ? this.weather.weather_icon : '' })
        .width('100%')
        .height('100%')
        .position({ x: 0, y: 0 })
        .hitTestBehavior(HitTestMode.None)

      Column() {
        Row() {
          // 左侧：温度 + 天气描述
          Column() {
            Row() {
              Text(this.weather ? (this.tempUnit === 'f'
                ? Math.round(WeatherUtils.celsiusToFahrenheit(this.weather.temperature)).toString()
                : Math.round(this.weather.temperature).toString()) : '--')
                .fontSize(64)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.weather_card_temp'))
              Text(this.tempUnit === 'f' ? '°F' : '°C')
                .fontSize(28)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.weather_card_temp'))
                .margin({ top: 10 })
            }
            .alignItems(VerticalAlign.Top)
            Text(this.weather ? (this.weather.weather || '') : '')
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.weather_card_text'))
              .margin({ top: 4 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Image($rawfile(this.weather ? WeatherUtils.getWeatherImagePath(this.weather.weather_icon) : 'image/天气-多云.png'))
            .width(100)
            .height(100)
            .objectFit(ImageFit.Contain)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        // 底部三指标带图标，指标之间用竖线分隔
        Row() {
          this.MetricItem('体感', $rawfile('image/温度.png'),
            this.weather ? WeatherUtils.formatTemp(this.weather.feels_like !== undefined ? this.weather.feels_like : this.weather.temperature, this.tempUnit) : '--')
          Divider()
            .vertical(true)
            .strokeWidth(1)
            .height(12)
            .color($r('app.color.weather_card_divider'))

          this.MetricItem('湿度', $rawfile('image/湿度.png'),
            this.weather ? (this.weather.humidity + '%') : '--')
          Divider()
            .vertical(true)
            .strokeWidth(1)
            .height(12)
            .color($r('app.color.weather_card_divider'))

          this.MetricItem('风力', $rawfile('image/风向.png'),
            this.weather ? (this.weather.wind_power || '--') : '--')
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 16 })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 20, bottom: 18 })
    }
    .width('100%')
    .height(200)
    .borderRadius(22)
    .clip(true)
    // 分享截图目标：componentSnapshot 按此 id 截取卡片本体（不含外层分享按钮）
    .id('weatherShareCard')
  }
}
