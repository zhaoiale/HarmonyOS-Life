/**
 * EntryAbility.ets - 应用入口 Ability
 *
 * 【文件作用】
 * HarmonyOS 应用的入口类，继承自 UIAbility。
 * 负责应用的生命周期管理：创建、窗口创建、前后台切换、销毁。
 *
 * 【生命周期回调】
 * - onCreate：应用创建时调用（初始化数据、读取设置）
 * - onWindowStageCreate：窗口创建时调用（加载首页）
 * - onForeground：应用进入前台
 * - onBackground：应用进入后台
 * - onWindowStageDestroy：窗口销毁
 * - onDestroy：应用销毁
 *
 * 【启动时做的事】
 * 1. 初始化 Preferences（读取用户设置）
 * 2. 把设置灌入 AppStorage（全局状态，供各页面使用）
 * 3. 加载首页 pages/Index
 */

import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { PreferencesHelper } from '../common/PreferencesHelper';
import { Constants } from '../common/Constants';
import { CityDb } from '../db/CityDb';

const DOMAIN = 0x0000;
const TAG = 'EntryAbility';

export default class EntryAbility extends UIAbility {
  /**
   * 应用创建时调用
   * 【执行步骤】
   * 1. 初始化 Preferences 持久化存储
   * 2. 从磁盘读取用户设置，灌入 AppStorage 全局状态
   * 3. 按用户设置的颜色模式（跟随系统/浅色/深色）设置应用配色
   */
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    // 初始化首选项，并把所有设置读取到 AppStorage（全局状态）
    PreferencesHelper.init(this.context).then(() => {
      return PreferencesHelper.seedAppStorage();
    }).then(() => {
      // 设置颜色模式：auto=跟随系统，light=强制浅色，dark=强制深色
      this.applyThemeMode();
    }).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'init prefs failed: %{public}s', err.message);
    });
    // 提前初始化关注城市数据库（this.context 是 UIAbility 上下文，绝对可靠）。
    // 此前页面里用 getContext(this)（FA 遗留 API）拿不到正确上下文，导致
    // 城市管理页添加/删除全部失败——改为在入口统一初始化，页面直接用。
    CityDb.initDb(this.context).catch((err: Error) => {
      hilog.error(DOMAIN, TAG, 'init city db failed: %{public}s', err.message);
    });
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onCreate');
  }

  /**
   * 按用户持久化的主题设置应用颜色模式
   * 深色/浅色资源（resources/dark 等限定词目录）会随 ColorMode 自动切换
   */
  private applyThemeMode(): void {
    const theme: string = AppStorage.get<string>(Constants.STORAGE_THEME) ?? Constants.THEME_AUTO;
    let mode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    if (theme === Constants.THEME_LIGHT) {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    } else if (theme === Constants.THEME_DARK) {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    try {
      this.context.getApplicationContext().setColorMode(mode);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
  }

  /**
   * 应用销毁时调用
   */
  onDestroy(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onDestroy');
  }

  /**
   * 窗口创建时调用
   * 加载首页 pages/Index（Index 是底部 Tab 容器，包含首页/AI/设置三个页面）
   */
  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, TAG, 'Succeeded in loading the content.');
    });
  }

  /**
   * 窗口销毁时调用
   */
  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onWindowStageDestroy');
  }

  /**
   * 应用进入前台时调用
   */
  onForeground(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onForeground');
  }

  /**
   * 应用进入后台时调用
   */
  onBackground(): void {
    hilog.info(DOMAIN, TAG, '%{public}s', 'Ability onBackground');
  }
}
