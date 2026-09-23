/**
 * EntryFormAbility.ets - 天气服务卡片扩展（桌面卡片）
 *
 * 【生命周期】
 * - onAddForm:    用户在桌面添加卡片 → 登记 formId，先用主进程缓存数据渲染，随后异步刷新
 * - onUpdateForm: 系统定时刷新（form_config 配置每小时）→ 拉取当前城市最新天气并推送
 * - onFormEvent:  卡片内点"刷新"（message 动作）→ 立即刷新
 * - onRemoveForm: 移除卡片 → 注销 formId
 *
 * 【数据来源】
 * 1. 主进程首页每次天气更新 → WidgetManager.pushWeather() 主动推送（优先路径）
 * 2. 卡片自刷新：读取 CityDb 当前城市 → WeatherApi 拉取 → 推送到对应卡片（兜底路径）
 */

import { formBindingData, FormExtensionAbility, formProvider, formInfo } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { WidgetManager, WidgetFormData } from '../common/WidgetManager';
import { CityDb } from '../db/CityDb';
import { Constants } from '../common/Constants';
import { WeatherApi } from '../api/WeatherApi';
import { WeatherUtils } from '../utils/WeatherUtils';
import { WeatherResponse } from '../model/WeatherModels';

export default class EntryFormAbility extends FormExtensionAbility {

  // 添加卡片：登记 formId，返回缓存数据（随后异步拉取最新数据推送）
  onAddForm(want: Want): formBindingData.FormBindingData {
    let formId: string = '';
    const params = want.parameters;
    if (params && params['ohos.extra.param.key.form_identity']) {
      formId = params['ohos.extra.param.key.form_identity'] as string;
    }
    if (formId) {
      WidgetManager.addFormId(formId);
    }
    this.refreshAndPush(formId);
    return formBindingData.createFormBindingData(WidgetManager.buildFormData(WidgetManager.lastSnapshot));
  }

  // 系统定时刷新：重新拉取当前城市天气并推送
  onUpdateForm(formId: string): void {
    if (formId) {
      WidgetManager.addFormId(formId);
    }
    this.refreshAndPush(formId);
  }

  // 卡片内"刷新"点击（postCardAction message 动作）
  onFormEvent(formId: string, message: string): void {
    this.refreshAndPush(formId);
  }

  // 卡片移除
  onRemoveForm(formId: string): void {
    WidgetManager.removeFormId(formId);
  }

  // 卡片在桌面上可见
  onCastToForm(formId: string): void {
    WidgetManager.addFormId(formId);
  }

  onAcquireFormState(want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }

  /**
   * 拉取当前城市天气并推送到指定卡片
   * 城市来源：CityDb 当前城市 → 失败/为空用默认城市
   */
  private async refreshAndPush(formId: string): Promise<void> {
    if (!formId || formId.length === 0) {
      return;
    }
    try {
      let city: string = Constants.DEFAULT_CITY;
      try {
        await CityDb.initDb(this.context);
        const current = await CityDb.getCurrentCity();
        if (current) {
          city = current.cityName;
        }
      } catch (e) {
        // 数据库不可用则使用默认城市
      }
      const resp: WeatherResponse = await WeatherApi.getRealtimeWithHourly(city);
      const data: WidgetFormData = {
        city: city,
        temp: WeatherUtils.formatTemp(resp.temperature || 0, 'c'),
        weather: resp.weather || '--',
        icon: WeatherUtils.getWeatherImagePath(resp.weather_icon || '104')
      };
      await formProvider.updateForm(formId, formBindingData.createFormBindingData(data));
    } catch (e) {
      // 刷新失败：保留卡片原有数据，等下一次定时刷新
    }
  }
}
