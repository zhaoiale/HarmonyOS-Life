/**
 * HourlySection.ets - 24 小时逐小时预报（横向滑动，纯展示组件）
 */

import { WeatherUtils } from '../utils/WeatherUtils';
import { HourlyForecastItem } from '../model/WeatherModels';

@Component
export struct HourlySection {
  @Prop hourlyList: HourlyForecastItem[] = [];
  @Prop tempUnit: string = 'c';

  build() {
    Column() {
      Text('逐小时预报')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 10 })

      Scroll() {
        Row() {
          ForEach(this.hourlyList, (item: HourlyForecastItem, index: number) => {
            Column() {
              Text(index === 0 ? '现在' : WeatherUtils.formatHourlyHour(item.time))
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
              Image($rawfile(WeatherUtils.getWeatherImageByDesc(item.weather)))
                .width(34)
                .height(34)
                .objectFit(ImageFit.Contain)
                .margin({ top: 6, bottom: 4 })
              Text(item.weather || '')
                .fontSize(10)
                .fontColor($r('app.color.text_tertiary'))
                .maxLines(1)
                .margin({ bottom: 4 })
              Text(WeatherUtils.formatTemp(item.temperature, this.tempUnit))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
            }
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .width(64)
            .padding({ top: 12, bottom: 12 })
            .margin({ right: 8 })
            .borderRadius(14)
            .backgroundColor($r('app.color.card_bg'))
          }, (item: HourlyForecastItem, index: number) => item.time + '_' + index)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
    }
    .width('100%')
    .margin({ top: 16 })
  }
}
