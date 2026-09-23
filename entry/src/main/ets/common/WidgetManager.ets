/**
 * WidgetManager.ets - 服务卡片数据管理（主进程与卡片扩展共用）
 *
 * 【职责】
 * 1. 维护已添加的卡片 formId 列表（FormExtensionAbility 在 onAddForm/onRemoveForm 中登记/注销）
 * 2. 缓存主进程最新天气快照，卡片刚添加时先用缓存快速渲染
 * 3. 主进程天气更新后（首页加载/切换/刷新完成），统一推送到所有卡片：
 *    formProvider.updateForm(formId, formBindingData) —— 主动推送（不是 postCardAction）
 *
 * 【说明】postCardAction 是卡片→App 的单向动作（打开应用/触发刷新），
 * App→卡片 的数据推送必须走 formProvider.updateForm。
 */

import { formBindingData, formProvider } from '@kit.FormKit';
import { WeatherSnapshot } from '../model/WeatherModels';
import { WeatherUtils } from '../utils/WeatherUtils';

// 卡片展示数据结构（ArkTS 要求对象字面量必须对应显式声明的接口）
export interface WidgetFormData {
  city: string;
  temp: string;
  weather: string;
  icon: string;
}

export class WidgetManager {
  // 已添加卡片 id 列表（同一进程内共享）
  private static formIds: string[] = [];
  // 最新天气快照（主进程每次天气更新后写入）
  static lastSnapshot: WeatherSnapshot | null = null;

  static addFormId(formId: string): void {
    if (!formId || formId.length === 0) {
      return;
    }
    if (WidgetManager.formIds.indexOf(formId) >= 0) {
      return;
    }
    WidgetManager.formIds.push(formId);
  }

  static removeFormId(formId: string): void {
    const index: number = WidgetManager.formIds.indexOf(formId);
    if (index >= 0) {
      WidgetManager.formIds.splice(index, 1);
    }
  }

  /**
   * 由天气快照构建卡片展示数据
   * @param snap 天气快照，null 表示暂无数据（显示占位）
   */
  static buildFormData(snap: WeatherSnapshot | null): WidgetFormData {
    if (!snap) {
      const empty: WidgetFormData = {
        city: '--',
        temp: '--',
        weather: '加载中',
        icon: ''
      };
      return empty;
    }
    const data: WidgetFormData = {
      city: snap.city,
      temp: WeatherUtils.formatTemp(snap.temperature, 'c'),
      weather: snap.weather || '--',
      icon: WeatherUtils.getWeatherImagePath(snap.weatherIcon)
    };
    return data;
  }

  /**
   * 主进程天气更新后调用：把最新数据推送到所有已添加的卡片
   * 单张卡片推送失败不影响其他卡片
   */
  static async pushWeather(snap: WeatherSnapshot | null): Promise<void> {
    WidgetManager.lastSnapshot = snap;
    const data: WidgetFormData = WidgetManager.buildFormData(snap);
    const bindingData = formBindingData.createFormBindingData(data);
    for (let i = 0; i < WidgetManager.formIds.length; i++) {
      try {
        await formProvider.updateForm(WidgetManager.formIds[i], bindingData);
      } catch (e) {
        // 单张卡片失败（如卡片已被移除）不影响整体
      }
    }
  }
}
