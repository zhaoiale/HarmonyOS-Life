/**
 * AqiCard.ets - AQI 空气质量 + 紫外线卡片（纯展示组件）
 *
 * 【数据来源】实时天气接口扩展字段（aqi / uv / aqi_primary）
 * 【隐藏规则】aqi 与 uv 均为 -1（无数据）时整卡不渲染
 */

import { WeatherUtils } from '../utils/WeatherUtils';

@Component
export struct AqiCard {
  @Prop aqi: number = -1;          // AQI 指数，-1 表示无数据
  @Prop uv: number = -1;           // 紫外线指数，-1 表示无数据
  @Prop aqiPrimary: string = '';   // 首要污染物

  build() {
    if (this.aqi >= 0 || this.uv >= 0) {
      Column() {
        Row() {
          Text('空气质量')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
          if (this.aqi >= 0) {
            Circle()
              .width(10)
              .height(10)
              .fill(WeatherUtils.getAqiColor(this.aqi))
              .margin({ left: 10 })
            Text(WeatherUtils.getAqiText(this.aqi))
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(WeatherUtils.getAqiColor(this.aqi))
              .margin({ left: 6 })
            Text(this.aqi.toString())
              .fontSize(14)
              .fontColor($r('app.color.text_secondary'))
              .margin({ left: 6 })
          } else {
            Text('—')
              .fontSize(14)
              .fontColor($r('app.color.text_tertiary'))
              .margin({ left: 10 })
          }
          Blank()
          if (this.uv >= 0) {
            Text('紫外线 ' + this.uv + ' ' + WeatherUtils.getUvLevelText(this.uv))
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (this.aqiPrimary && this.aqiPrimary.length > 0) {
          Divider()
            .color($r('app.color.divider'))
            .strokeWidth(1)
            .margin({ top: 10, bottom: 10 })
          Row() {
            Text('首要污染物')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
            Text(this.aqiPrimary)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .margin({ left: 8 })
          }
        }
      }
      .width('100%')
      .padding(16)
      .borderRadius(16)
      .backgroundColor($r('app.color.card_bg'))
      .margin({ top: 12 })
    }
  }
}
