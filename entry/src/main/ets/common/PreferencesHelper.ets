/**
 * PreferencesHelper.ets - 首选项持久化工具类
 *
 * 【文件作用】
 * 封装 HarmonyOS Preferences 轻量级键值对存储，用于保存用户设置（开关、选择项等）。
 * 同时负责与 AppStorage 全局状态同步，确保设置变更后所有页面立即生效。
 *
 * 【数据流向】
 * 应用启动 → init() 初始化 → seedAppStorage() 从磁盘读取设置 → 灌入 AppStorage → 页面通过 @StorageLink 读取
 * 用户修改设置 → updateBool/updateString → 写入 Preferences(磁盘) + 更新 AppStorage(内存) → 页面自动刷新
 *
 * 【为什么需要两层存储？】
 * - Preferences：持久化到磁盘，应用重启后数据不丢失
 * - AppStorage：内存中的全局状态，跨页面共享，变化时自动触发 UI 刷新
 * 两者配合：AppStorage 负责实时响应，Preferences 负责持久保存
 */

import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Constants } from './Constants';

export class PreferencesHelper {
  // Preferences 实例（单例，整个应用共用一个）
  private static prefs: preferences.Preferences | null = null;

  /**
   * 初始化 Preferences（应用启动时调用一次）
   * @param context 应用上下文
   */
  static async init(context: common.Context): Promise<void> {
    if (PreferencesHelper.prefs === null) {
      try {
        // getPreferences：获取或创建指定名称的首选项文件
        PreferencesHelper.prefs = await preferences.getPreferences(context, Constants.PREFS_NAME);
      } catch (e) {
        // 初始化失败时保持 null，后续读写走默认值
      }
    }
  }

  // 获取 Preferences 实例，未初始化则抛错
  private static requirePrefs(): preferences.Preferences {
    if (PreferencesHelper.prefs === null) {
      throw new Error('PreferencesHelper not initialized');
    }
    return PreferencesHelper.prefs;
  }

  // ============================================================
  // 读取方法
  // ============================================================

  /**
   * 读取布尔值设置
   * @param key 存储键名
   * @param def 默认值（读取失败时返回）
   */
  static async getBool(key: string, def: boolean): Promise<boolean> {
    try {
      const val = await PreferencesHelper.requirePrefs().get(key, def);
      return val as boolean;
    } catch (e) {
      return def;
    }
  }

  /**
   * 读取字符串设置
   * @param key 存储键名
   * @param def 默认值
   */
  static async getString(key: string, def: string): Promise<string> {
    try {
      const val = await PreferencesHelper.requirePrefs().get(key, def);
      return (val as string) || def;
    } catch (e) {
      return def;
    }
  }

  // ============================================================
  // 写入方法（立即持久化到磁盘）
  // ============================================================

  /**
   * 写入布尔值设置
   * put + flush：put 是写入内存缓存，flush 才是真正写入磁盘
   */
  static async setBool(key: string, value: boolean): Promise<void> {
    try {
      const p = PreferencesHelper.requirePrefs();
      await p.put(key, value);
      await p.flush(); // 持久化到磁盘
    } catch (e) {
      // 忽略写入失败
    }
  }

  /**
   * 写入字符串设置
   */
  static async setString(key: string, value: string): Promise<void> {
    try {
      const p = PreferencesHelper.requirePrefs();
      await p.put(key, value);
      await p.flush();
    } catch (e) {
      // 忽略写入失败
    }
  }

  // ============================================================
  // 启动初始化：把磁盘中的设置全部灌入 AppStorage
  // ============================================================

  /**
   * 应用启动时调用：从 Preferences 读取所有设置，写入 AppStorage
   * 这样页面通过 @StorageLink 就能直接读到用户上次保存的设置
   */
  static async seedAppStorage(): Promise<void> {
    // 从磁盘读取
    const voiceInput = await PreferencesHelper.getBool(Constants.KEY_VOICE_INPUT, true);
    const autoSpeak = await PreferencesHelper.getBool(Constants.KEY_AUTO_SPEAK, false);
    const voiceSpeak = await PreferencesHelper.getBool(Constants.KEY_VOICE_SPEAK, true);
    const alertNotify = await PreferencesHelper.getBool(Constants.KEY_ALERT_NOTIFY, true);
    const aiMode = await PreferencesHelper.getString(Constants.KEY_AI_MODE, 'concise');
    const tempUnit = await PreferencesHelper.getString(Constants.KEY_TEMP_UNIT, 'c');
    const themeMode = await PreferencesHelper.getString(Constants.KEY_THEME, Constants.THEME_AUTO);

    // 灌入 AppStorage（页面通过 @StorageLink 绑定这些 key）
    AppStorage.setOrCreate(Constants.STORAGE_VOICE_INPUT, voiceInput);
    AppStorage.setOrCreate(Constants.STORAGE_AUTO_SPEAK, autoSpeak);
    AppStorage.setOrCreate(Constants.STORAGE_VOICE_SPEAK, voiceSpeak);
    AppStorage.setOrCreate(Constants.STORAGE_ALERT_NOTIFY, alertNotify);
    AppStorage.setOrCreate(Constants.STORAGE_AI_MODE, aiMode);
    AppStorage.setOrCreate(Constants.STORAGE_TEMP_UNIT, tempUnit);
    AppStorage.setOrCreate(Constants.STORAGE_THEME, themeMode);
  }

  // ============================================================
  // 设置页变更：同时更新 Preferences(磁盘) + AppStorage(内存)
  // ============================================================

  /**
   * 更新布尔设置（设置页开关切换时调用）
   * @param key Preferences 的键名
   * @param appKey AppStorage 的键名
   * @param value 新值
   */
  static async updateBool(key: string, appKey: string, value: boolean): Promise<void> {
    await PreferencesHelper.setBool(key, value);  // 写入磁盘
    AppStorage.setOrCreate(appKey, value);         // 更新内存，触发UI刷新
  }

  /**
   * 更新字符串设置（设置页选择项切换时调用）
   */
  static async updateString(key: string, appKey: string, value: string): Promise<void> {
    await PreferencesHelper.setString(key, value);
    AppStorage.setOrCreate(appKey, value);
  }
}
