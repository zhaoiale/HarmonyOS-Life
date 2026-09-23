/**
 * LocationHelper.ets - 定位辅助工具类
 *
 * 【文件作用】
 * 封装定位相关的所有操作，包括：
 * 1. 定位权限检查与申请
 * 2. 获取当前经纬度（实时定位 + 缓存兜底）
 * 3. 逆地理编码（经纬度 → 城市名）
 *
 * 【实现流程】
 * requestLocation() → 检查权限 → 无权限则申请 → 实时定位 → 失败则用上次缓存
 * reverseGeocodeCity() → 经纬度 → 调用系统逆地理编码 → 提取城市名
 *
 * 【使用的系统能力】
 * - abilityAccessCtrl：权限管理（检查/申请权限）
 * - geoLocationManager：位置服务（获取定位、逆地理编码）
 */

import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';

/**
 * 定位结果：经纬度
 */
export interface LocResult {
  latitude: number;
  longitude: number;
}

// 需要申请的定位权限（模糊定位 + 精确定位）
const LOC_PERMS: Array<Permissions> = [
  'ohos.permission.APPROXIMATELY_LOCATION', // 模糊定位权限
  'ohos.permission.LOCATION'                  // 精确定位权限
];

export class LocationHelper {
  /**
   * 获取当前位置的经纬度
   *
   * 【执行步骤】
   * 1. 检查是否已有定位权限
   * 2. 没有权限则弹窗申请用户授权
   * 3. 用户授权后，调用 getCurrentLocation 获取实时定位
   * 4. 实时定位失败时，用 getLastLocation 获取上次缓存的位置兜底
   * 5. 都失败则抛出错误
   *
   * @param context UIAbility 上下文（用于权限申请）
   * @returns 经纬度对象
   * @throws 定位失败时抛出 Error
   */
  static async requestLocation(context: common.UIAbilityContext): Promise<LocResult> {
    // ---------- 第一步：检查权限 ----------
    const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    const tokenId: number = context.applicationInfo.accessTokenId;

    let hasPermission: boolean = false;
    try {
      // 检查模糊定位权限是否已授予
      const grant: abilityAccessCtrl.GrantStatus = await atManager.checkAccessToken(
        tokenId, 'ohos.permission.APPROXIMATELY_LOCATION' as Permissions);
      hasPermission = (grant === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED);
    } catch (e) {
      hasPermission = false;
    }

    // ---------- 第二步：没有权限则申请 ----------
    if (!hasPermission) {
      try {
        // 弹窗申请权限，用户选择允许/拒绝
        const data = await atManager.requestPermissionsFromUser(context, LOC_PERMS);
        const results: number[] = data.authResults;
        let granted: boolean = false;
        for (let i = 0; i < results.length; i++) {
          if (results[i] === 0) { // 0 表示授权成功
            granted = true;
            break;
          }
        }
        if (!granted) {
          throw new Error('定位权限被拒绝');
        }
      } catch (err) {
        throw new Error('定位权限申请失败');
      }
    }

    // ---------- 第三步：实时定位 ----------
    try {
      const request: geoLocationManager.SingleLocationRequest = {
        locatingPriority: geoLocationManager.LocatingPriority.PRIORITY_LOCATING_SPEED, // 优先速度
        locatingTimeoutMs: 10000 // 10秒超时
      };
      const loc = await geoLocationManager.getCurrentLocation(request);
      if (loc) {
        const lat: number = loc.latitude as number;
        const lon: number = loc.longitude as number;
        if (lat && lon) {
          return { latitude: lat, longitude: lon };
        }
      }
    } catch (e) {
      // 实时定位失败，继续尝试缓存
    }

    // ---------- 第四步：缓存兜底 ----------
    try {
      // 获取上次定位结果（不需要GPS，立即返回）
      const last = geoLocationManager.getLastLocation();
      if (last) {
        const lat: number = last.latitude as number;
        const lon: number = last.longitude as number;
        if (lat && lon) {
          return { latitude: lat, longitude: lon };
        }
      }
    } catch (e) {
      // 无缓存
    }

    // 全部失败
    throw new Error('定位失败：请检查定位设置或网络环境');
  }

  /**
   * 逆地理编码：经纬度 → 城市名
   *
   * 【原理】调用系统位置服务的逆地理编码接口，
   * 把经纬度转换成可读的地址文本，再从中提取城市名。
   *
   * @param loc 经纬度
   * @returns 城市名，如"西安市"；失败返回空字符串
   */
  static async reverseGeocodeCity(loc: LocResult): Promise<string> {
    let placeName: string = '';
    try {
      const request: geoLocationManager.ReverseGeoCodeRequest = {
        latitude: loc.latitude,
        longitude: loc.longitude,
        locale: 'zh',      // 中文结果
        maxItems: 1        // 只取最匹配的1条
      };
      // 调用系统逆地理编码
      const result = await geoLocationManager.getAddressesFromLocation(request);
      const raw: string | undefined = result && result.length > 0 ? result[0].placeName : undefined;
      if (raw && raw.length > 0) {
        placeName = raw;
      }
    } catch (e) {
      placeName = '';
    }
    if (placeName.length === 0) {
      return '';
    }
    // 从完整地址中提取城市名
    return LocationHelper.extractCityName(placeName);
  }

  /**
   * 从完整地名中提取城市名
   *
   * 【处理逻辑】
   * 1. 直辖市特殊处理（北京/上海/天津/重庆）
   * 2. 正则匹配"XX市"
   * 3. 正则匹配"XX区"
   * 4. 都匹配不到则返回原字符串
   *
   * @param placeName 完整地名，如"陕西省西安市雁塔区"
   * @returns 城市名，如"西安市"
   */
  static extractCityName(placeName: string): string {
    if (!placeName) return '';
    // 直辖市直接返回
    const directCities: string[] = ['北京', '上海', '天津', '重庆'];
    for (let i = 0; i < directCities.length; i++) {
      if (placeName.startsWith(directCities[i])) {
        return directCities[i];
      }
    }
    // 匹配"XX市"
    const cityMatch = placeName.match(/^([^市区县]+市)/);
    if (cityMatch) return cityMatch[1];
    // 匹配"XX区"
    const districtMatch = placeName.match(/^([^市区县]+区)/);
    if (districtMatch) return districtMatch[1];
    return placeName;
  }
}
