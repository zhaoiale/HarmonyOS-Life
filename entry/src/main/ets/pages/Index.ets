import { HomePage } from './HomePage';
import { ChatPage } from './ChatPage';
import { SettingsPage } from './SettingsPage';

@Entry
@Component
struct Index {
  @State currentIndex: number = 0;

  @Builder
  TabItem(index: number, label: string, iconUnselected: Resource, iconSelected: Resource) {
    Column() {
      Image(this.currentIndex === index ? iconSelected : iconUnselected)
        .width(24)
        .height(24)
        .objectFit(ImageFit.Contain)
      Text(label)
        .fontSize(10)
        .fontColor(this.currentIndex === index ? $r('app.color.brand_blue') : $r('app.color.tab_inactive'))
        .margin({ top: 2 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    Tabs({ barPosition: BarPosition.End, index: this.currentIndex }) {
      TabContent() {
        HomePage()
      }
      .tabBar(this.TabItem(0, '首页', $rawfile('image/首页1未选中.png'), $rawfile('image/首页1.png')))
      TabContent() {
        ChatPage({
          onBack: () => {
            this.currentIndex = 0;
          }
        })
      }
      .tabBar(this.TabItem(1, 'AI交互', $rawfile('image/AI un.png'), $rawfile('image/AI.png')))
      TabContent() {
        SettingsPage()
      }
      .tabBar(this.TabItem(2, '设置', $rawfile('image/设置1un.png'), $rawfile('image/设置1.png')))
    }
    .scrollable(true)
    .barHeight(58)
    .barBackgroundColor($r('app.color.tab_bar_bg'))
    .onChange((index: number) => {
      this.currentIndex = index;
    })
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }
}
