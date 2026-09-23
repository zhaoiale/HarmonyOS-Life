/**
 * DailySection.ets - 未来 7 天预报（纯展示组件）
 *
 * 【交互】每行点击通过 onDayClick 回调抛给父页面（HomePage 路由跳详情页）
 */

import { WeatherUtils } from '../utils/WeatherUtils';
import { ForecastItem } from '../model/WeatherModels';

@Component
export struct DailySection {
  @Prop dailyList: ForecastItem[] = [];
  @Prop tempUnit: string = 'c';
  // 行点击回调（由父页面注入，路由跳转 DayDetail）
  onDayClick: (item: ForecastItem) => void = () => {
  };

  build() {
    Column() {
      Text('未来7天')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .alignSelf(ItemAlign.Start)
        .margin({ bottom: 10 })

      Column() {
        ForEach(this.dailyList, (item: ForecastItem, index: number) => {
          Row() {
            Text(WeatherUtils.isToday(item.date) ? '今天' : WeatherUtils.getWeekdayFromDate(item.date))
              .fontSize(14)
              .fontWeight(WeatherUtils.isToday(item.date) ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(WeatherUtils.isToday(item.date) ? $r('app.color.brand_blue') : $r('app.color.text_primary'))
            Text(item.date ? item.date.substring(5) : '')
              .fontSize(11)
              .fontColor($r('app.color.text_tertiary'))
              .margin({ left: 10,right:10 })

            Image($rawfile(WeatherUtils.getWeatherImageByDesc(item.weather_day)))
              .width(32)
              .height(32)
              .objectFit(ImageFit.Contain)
              .margin({ right: 10 })

            Text(item.weather_day || '')
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Row() {
              Text(WeatherUtils.formatTemp(item.temp_min, this.tempUnit))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_primary'))
              Text(' / ')
                .fontSize(14)
                .fontColor($r('app.color.text_tertiary'))
              Text(WeatherUtils.formatTemp(item.temp_max, this.tempUnit))
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor('#ffee8b8b')
            }
          }
          .width('100%')
          .padding({ top: 11, bottom: 11 })
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            this.onDayClick(item);
          })

          if (index < this.dailyList.length - 1) {
            Divider()
              .color($r('app.color.divider'))
              .strokeWidth(1)
          }
        }, (item: ForecastItem, index: number) => item.date + '_' + index)
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .borderRadius(18)
      .backgroundColor($r('app.color.card_bg'))
    }
    .width('100%')
    .margin({ top: 16 })
  }
}
