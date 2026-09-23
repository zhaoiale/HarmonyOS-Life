/**
 * EntryBackupAbility.ets - 应用备份扩展能力
 *
 * 【文件作用】
 * HarmonyOS 系统自动生成的备份扩展 Ability，用于支持应用数据的备份和恢复。
 * 当用户在系统设置中进行应用数据备份/恢复时，系统会调用此 Ability 的回调。
 *
 * 【当前状态】
 * 使用系统默认实现，没有自定义备份逻辑。
 * 如果需要备份应用数据（如用户设置、聊天记录等），可以在 onBackup 中实现备份逻辑，
 * 在 onRestore 中实现恢复逻辑。
 *
 * 【生命周期回调】
 * - onBackup：应用数据备份时调用
 * - onRestore：应用数据恢复时调用，传入旧版本号用于兼容性处理
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { BackupExtensionAbility, BundleVersion } from '@kit.CoreFileKit';

const DOMAIN = 0x0000;

export default class EntryBackupAbility extends BackupExtensionAbility {
  /**
   * 备份回调：系统备份应用数据时调用
   */
  async onBackup() {
    hilog.info(DOMAIN, 'testTag', 'onBackup ok');
    await Promise.resolve();
  }

  /**
   * 恢复回调：系统恢复应用数据时调用
   * @param bundleVersion 备份时的应用版本号（用于版本兼容性处理）
   */
  async onRestore(bundleVersion: BundleVersion) {
    hilog.info(DOMAIN, 'testTag', 'onRestore ok %{public}s', JSON.stringify(bundleVersion));
    await Promise.resolve();
  }
}
