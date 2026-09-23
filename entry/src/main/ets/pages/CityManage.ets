/**
 * CityManage.ets - 城市管理页面
 *
 * 【页面功能】
 * 1. 搜索城市并添加关注（复用热门城市列表，点搜索结果直接加入关注列表）
 * 2. 关注城市列表：List + ForEach 渲染，当前城市带"当前"标记
 * 3. 左滑删除：ListItem.swipeAction 滑出删除按钮
 * 4. 长按拖拽排序：长按 + 垂直滑动组合手势（官方 FAQ 方案），松手落库
 * 5. 点击切换：点城市设为当前城市并返回首页，首页自动刷新
 *
 * 【数据流】
 * 所有操作直接调用 CityDb 完成数据库读写：
 * addCity / deleteCity / setCurrentCity / updateOrder。
 * 每次变更后自增 AppStorage['cityListVersion']，首页通过
 * @StorageProp + @Watch 感知变化并重新加载，保证两页数据一致。
 */

import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { Constants } from '../common/Constants';
import { PreferencesHelper } from '../common/PreferencesHelper';
import { CityDb, City } from '../db/CityDb';

@Entry
@Component
struct CityManage {
  @State cities: City[] = [];
  @State searchText: string = '';
  @State showSuggestions: boolean = false;
  @State showHistory: boolean = false;
  @State history: string[] = [];
  @State loading: boolean = true;

  // 拖拽排序状态
  @State draggingId: number = -1; // 当前拖拽中的城市 id，-1 表示未拖拽
  @State dragOffsetY: number = 0; // 拖拽项的纵向位移
  private readonly ROW_STEP: number = 72; // 行高 60 + 列表间距 12

  aboutToAppear(): void {
    this.loadCities();
    this.loadHistory();
  }

  // ---------- 数据加载与同步 ----------

  // 统一提示（getPromptAction().showToast 标注 @throws，包一层避免编译警告）
  private toast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (e) {
      // toast 失败不影响主流程，忽略
    }
  }

  private async loadCities(): Promise<void> {
    try {
      // 数据库已在 EntryAbility.onCreate 用 this.context 初始化（可靠性兜底），
      // 这里仅在极端情况（未初始化）下补充初始化。
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (ctx) {
        await CityDb.initDb(ctx);
      }
      this.cities = await CityDb.getAllCities();
    } catch (e) {
      this.toast('加载城市失败');
    } finally {
      this.loading = false;
    }
  }

  // 通知首页：城市列表 / 当前城市已变化
  private bumpVersion(): void {
    const version = AppStorage.get<number>(Constants.STORAGE_CITY_LIST_VERSION) ?? 0;
    AppStorage.setOrCreate(Constants.STORAGE_CITY_LIST_VERSION, version + 1);
  }

  // ---------- 历史搜索记录（Preferences 存 JSON 数组，最多 10 条，最新在前） ----------

  private async loadHistory(): Promise<void> {
    try {
      const raw: string = await PreferencesHelper.getString(Constants.KEY_SEARCH_HISTORY, '[]');
      const list: string[] = JSON.parse(raw) as string[];
      this.history = Array.isArray(list) ? list : [];
    } catch (e) {
      this.history = [];
    }
  }

  // LRU：去重后放最前，超过 10 条删最旧
  private recordHistory(name: string): void {
    if (!name || name.trim().length === 0) {
      return;
    }
    const clean: string = name.trim();
    const list: string[] = this.history.filter((h: string) => h !== clean);
    list.unshift(clean);
    this.history = list.slice(0, 10);
    PreferencesHelper.setString(Constants.KEY_SEARCH_HISTORY, JSON.stringify(this.history));
  }

  private removeHistory(name: string): void {
    this.history = this.history.filter((h: string) => h !== name);
    PreferencesHelper.setString(Constants.KEY_SEARCH_HISTORY, JSON.stringify(this.history));
  }

  private clearHistory(): void {
    this.history = [];
    PreferencesHelper.setString(Constants.KEY_SEARCH_HISTORY, '[]');
  }

  // ---------- 搜索添加 ----------

  private getSuggestions(): string[] {
    if (this.searchText.length === 0) {
      return [];
    }
    const result: string[] = [];
    for (let i = 0; i < Constants.HOT_CITY_LIST.length; i++) {
      if (Constants.HOT_CITY_LIST[i].indexOf(this.searchText) >= 0) {
        result.push(Constants.HOT_CITY_LIST[i]);
        if (result.length >= 8) {
          break;
        }
      }
    }
    return result;
  }

  private isAdded(cityName: string): boolean {
    for (let i = 0; i < this.cities.length; i++) {
      if (this.cities[i].cityName === cityName) {
        return true;
      }
    }
    return false;
  }

  private async addCityByName(cityName: string): Promise<void> {
    if (!cityName || cityName.trim().length === 0) {
      return;
    }
    const name: string = cityName.trim();
    if (this.isAdded(name)) {
      this.toast('该城市已添加');
    } else {
      try {
        await CityDb.addCity(name);
        this.cities = await CityDb.getAllCities();
        this.bumpVersion();
        this.toast('已添加 ' + name);
      } catch (e) {
        this.toast('添加失败，请重试');
      }
    }
    // 无论是否已添加，都记入"最近搜索"（最多 10 条，最新在前）
    this.recordHistory(name);
    this.searchText = '';
    this.showSuggestions = false;
    this.showHistory = false;
  }

  // ---------- 删除 ----------

  private async removeCity(city: City): Promise<void> {
    try {
      await CityDb.deleteCity(city.id);
      // 删的是当前城市：把第一个剩余城市设为当前；全部删光则补回默认城市
      if (city.isCurrent === 1) {
        const rest: City[] = await CityDb.getAllCities();
        if (rest.length > 0) {
          await CityDb.setCurrentCity(rest[0].id);
        } else {
          await CityDb.addCity(Constants.DEFAULT_CITY);
          const all: City[] = await CityDb.getAllCities();
          if (all.length > 0) {
            await CityDb.setCurrentCity(all[0].id);
          }
        }
      }
      this.cities = await CityDb.getAllCities();
      this.bumpVersion();
    } catch (e) {
      this.toast('删除失败，请重试');
    }
  }

  // ---------- 点击切换 ----------

  private async switchCity(city: City): Promise<void> {
    try {
      await CityDb.setCurrentCity(city.id);
      this.bumpVersion();
      this.getUIContext().getRouter().back(); // 返回首页，首页监听版本变化自动刷新
    } catch (e) {
      this.toast('切换失败，请重试');
    }
  }

  // ---------- 长按拖拽排序 ----------

  private moveItem(from: number, to: number): void {
    const moved: City = this.cities.splice(from, 1)[0];
    this.cities.splice(to, 0, moved);
  }

  private async persistOrder(): Promise<void> {
    try {
      await CityDb.updateOrder(this.cities);
      this.bumpVersion();
    } catch (e) {
      this.toast('排序保存失败');
    }
  }

  // ============ UI ============

  build() {
    Column() {
      this.Header();
      this.SearchBar();
      this.CityList();
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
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

      Text('城市管理')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
        .textAlign(TextAlign.Start)

      Text('长按拖动排序')
        .fontSize(11)
        .fontColor($r('app.color.text_tertiary'))
        .margin({ right: 16 })
    }
    .width('100%')
    .height(52)
    .padding({ left: 8 })
    .backgroundColor($r('app.color.card_bg'))
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  SearchBar() {
    Column() {
      Row() {
        TextInput({ placeholder: '搜索城市（如：上海）', text: this.searchText })
          .layoutWeight(1)
          .height(38)
          .fontSize(14)
          .backgroundColor($r('app.color.input_bg'))
          .borderRadius(19)
          .padding({ left: 16, right: 16 })
          .onChange((value: string) => {
            this.searchText = value;
            this.showSuggestions = value.length > 0;
            if (value.length > 0) {
              this.showHistory = false;
            }
          })
          .onSubmit(() => {
            if (this.searchText.trim().length > 0) {
              this.addCityByName(this.searchText);
            }
          })
          .onFocus(() => {
            // 无输入时点击搜索框：优先显示最近搜索
            if (this.searchText.length === 0) {
              this.showHistory = true;
              this.showSuggestions = false;
            }
          })
          .onClick(() => {
            if (this.searchText.length === 0) {
              this.showHistory = true;
              this.showSuggestions = false;
            }
          })
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(18)
          .fontColor([$r('app.color.text_secondary')])
          .margin({ left: 10 })
          .onClick(() => {
            if (this.searchText.trim().length > 0) {
              this.addCityByName(this.searchText);
            }
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 6 })

      // 最近搜索（无输入时点击搜索框显示，最多 10 条）
      if (this.showHistory && this.searchText.length === 0 && this.history.length > 0) {
        Column() {
          Row() {
            Text('最近搜索')
              .fontSize(12)
              .fontColor($r('app.color.text_tertiary'))
              .layoutWeight(1)
            Text('清空')
              .fontSize(12)
              .fontColor($r('app.color.brand_blue'))
              .onClick(() => {
                this.clearHistory();
                this.showHistory = false;
              })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 10, bottom: 6 })
          .alignItems(VerticalAlign.Center)

          ForEach(this.history, (name: string) => {
            Row() {
              SymbolGlyph($r('sys.symbol.clock'))
                .fontSize(15)
                .fontColor([$r('app.color.text_tertiary')])
                .margin({ right: 10 })
              Text(name)
                .fontSize(14)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              Text('长按删除')
                .fontSize(10)
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              this.addCityByName(name);
              this.showHistory = false;
            })
            .gesture(
              LongPressGesture().onAction(() => {
                this.removeHistory(name);
                this.toast('已删除「' + name + '」搜索记录');
              })
            )
          }, (name: string) => name)
        }
        .width('92%')
        .backgroundColor($r('app.color.card_bg'))
        .borderRadius(12)
        .margin({ top: 4, bottom: 6 })
      }

      // 搜索建议列表
      if (this.showSuggestions && this.getSuggestions().length > 0) {
        Column() {
          ForEach(this.getSuggestions(), (item: string) => {
            Row() {
              Text(item)
                .fontSize(14)
                .fontColor($r('app.color.text_primary'))
                .layoutWeight(1)
              if (this.isAdded(item)) {
                Text('已添加')
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
              }
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 12, bottom: 12 })
            .alignItems(VerticalAlign.Center)
            .onClick(() => {
              this.addCityByName(item);
            })
          }, (item: string) => item)
        }
        .width('92%')
        .backgroundColor($r('app.color.card_bg'))
        .borderRadius(12)
        .margin({ top: 4, bottom: 6 })
      }
    }
    .width('100%')
  }

  @Builder
  CityList() {
    if (this.loading) {
      Column() {
        LoadingProgress()
          .width(40)
          .height(40)
          .color($r('app.color.brand_blue'))
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
    } else if (this.cities.length === 0) {
      Column() {
        Text('还没有关注城市')
          .fontSize(15)
          .fontColor($r('app.color.text_secondary'))
        Text('在上方搜索城市，点击即可添加')
          .fontSize(12)
          .fontColor($r('app.color.text_tertiary'))
          .margin({ top: 6 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    } else {
      List({ space: 12 }) {
        ForEach(this.cities, (city: City) => {
          ListItem() {
            Row() {
              Image($rawfile('image/定位 .png'))
                .width(16)
                .height(16)
                .objectFit(ImageFit.Contain)
                .margin({ right: 10 })
                .opacity(city.isCurrent === 1 ? 1 : 0.45)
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
              SymbolGlyph($r('sys.symbol.chevron_right'))
                .fontSize(13)
                .fontColor([$r('app.color.text_tertiary')])
                .margin({ left: 6 })
            }
            .width('100%')
            .height(60)
            .padding({ left: 20, right: 20 })
            .alignItems(VerticalAlign.Center)
            .backgroundColor($r('app.color.card_bg'))
            .borderRadius(14)
            .onClick(() => {
              this.switchCity(city);
            })
          }
          .swipeAction({
            end: () => {
              this.DeleteButton(city);
            }
          })
          .translate(this.draggingId === city.id ? { y: this.dragOffsetY } : { y: 0 })
          .zIndex(this.draggingId === city.id ? 1 : 0)
          .gesture(
            // 顺序识别组合手势：长按成功后开始识别垂直拖动
            GestureGroup(GestureMode.Sequence,
              LongPressGesture(),
              PanGesture({ fingers: 1, direction: PanDirection.Vertical, distance: 0 })
                .onActionStart(() => {
                  this.draggingId = city.id;
                  this.dragOffsetY = 0;
                })
                .onActionUpdate((event: GestureEvent) => {
                  if (this.draggingId !== city.id) {
                    return;
                  }
                  this.dragOffsetY = event.offsetY;
                  const index: number = this.cities.findIndex((c: City) => c.id === city.id);
                  if (index < 0) {
                    return;
                  }
                  // 超过半个行高即交换位置，并补偿位移保持跟手
                  if (this.dragOffsetY > this.ROW_STEP / 2 && index < this.cities.length - 1) {
                    this.getUIContext().animateTo({ curve: Curve.Friction, duration: 200 }, () => {
                      this.moveItem(index, index + 1);
                      this.dragOffsetY -= this.ROW_STEP;
                    });
                  } else if (this.dragOffsetY < -this.ROW_STEP / 2 && index > 0) {
                    this.getUIContext().animateTo({ curve: Curve.Friction, duration: 200 }, () => {
                      this.moveItem(index, index - 1);
                      this.dragOffsetY += this.ROW_STEP;
                    });
                  }
                })
                .onActionEnd(() => {
                  this.draggingId = -1;
                  this.dragOffsetY = 0;
                  this.persistOrder();
                })
            )
          )
        }, (city: City) => city.id.toString())
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .padding({ left: 16, right: 16, top: 8, bottom: 24 })
    }
  }

  // 左滑删除按钮
  @Builder
  DeleteButton(city: City) {
    Button('删除')
      .width(76)
      .height(60)
      .borderRadius(14)
      .backgroundColor('#F5222D')
      .fontColor('#FFFFFF')
      .fontSize(15)
      .onClick(() => {
        this.removeCity(city);
      })
  }
}
