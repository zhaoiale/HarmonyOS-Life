/**
 * CityDb.ets - 关注城市数据库（RelationalStore）
 *
 * 【文件作用】
 * 基于关系型数据库（@kit.ArkData 的 relationalStore）持久化用户关注的多个城市，
 * 解决"单城市模式"问题：关注列表、排序、当前城市全部落库，重启 App 后仍能恢复。
 *
 * 【表结构 favorite_cities】
 * - id:         INTEGER 自增主键
 * - cityName:   TEXT    城市名（如"西安"）
 * - orderIndex: INTEGER 排序（0=第一个）
 * - isCurrent:  INTEGER 1=当前选中的城市，0=否
 * - addTime:    INTEGER 添加时间戳（毫秒）
 *
 * 【为什么用 RelationalStore 而不用 Preferences？】
 * 多个城市是结构化数据，有增删改查和排序需求，用关系型数据库更合适；
 * Preferences 适合存单个键值对（如开关、温度单位）。
 *
 * 【迁移策略】
 * 开发阶段不做数据迁移：建表使用 CREATE TABLE IF NOT EXISTS（幂等），
 * 表结构变更时直接卸载重装或手动清理数据库即可。
 *
 * 【零警告说明】
 * RelationalStore 的 API 大多标注 @throws，ArkTS 编译器要求调用点处于
 * try 块内，否则报 "Function may throw exceptions" WARN。
 * 本文件每个对外方法体均用 try/catch 包裹（catch 内回滚再用内层 try），
 * 保证编译零警告的同时，把底层异常统一包装为 Error 向上抛出。
 */

import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Constants } from '../common/Constants';

// 关注城市数据模型
export interface City {
  id: number;
  cityName: string;
  orderIndex: number;
  isCurrent: number; // 1=当前城市，0=普通关注
  addTime: number;
}

export class CityDb {
  private static readonly DB_NAME: string = 'harmony_life_city.db';
  private static readonly TABLE_NAME: string = 'favorite_cities';

  private static readonly CREATE_TABLE_SQL: string =
    'CREATE TABLE IF NOT EXISTS favorite_cities (' +
    'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
    'cityName TEXT NOT NULL, ' +
    'orderIndex INTEGER NOT NULL DEFAULT 0, ' +
    'isCurrent INTEGER NOT NULL DEFAULT 0, ' +
    'addTime INTEGER NOT NULL)';

  private static readonly COLUMNS: string[] = ['id', 'cityName', 'orderIndex', 'isCurrent', 'addTime'];

  // 数据库连接单例（整个应用共用一个连接，避免重复打开）
  private static store: relationalStore.RdbStore | null = null;

  /**
   * 初始化数据库（应用启动 / 页面加载时调用，幂等）
   * 1. 获取（或创建）RdbStore
   * 2. 建表（IF NOT EXISTS，开发阶段不做迁移）
   * 3. 首次打开：表为空时自动插入默认城市并设为当前城市
   *
   * @param context 应用上下文
   */
  static async initDb(context: common.Context): Promise<void> {
    if (CityDb.store !== null) {
      return;
    }
    try {
      const config: relationalStore.StoreConfig = {
        name: CityDb.DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1
      };
      const store = await relationalStore.getRdbStore(context, config);
      CityDb.store = store;
      await store.executeSql(CityDb.CREATE_TABLE_SQL);

      // 首次初始化：表为空时插入默认城市（isCurrent=1）
      const count: number = await CityDb.getCityCount();
      if (count === 0) {
        const values: relationalStore.ValuesBucket = {
          cityName: Constants.DEFAULT_CITY,
          orderIndex: 0,
          isCurrent: 1,
          addTime: Date.now()
        };
        await store.insert(CityDb.TABLE_NAME, values);
      }
    } catch (e) {
      throw new Error((e as Error).message || 'init city db failed');
    }
  }

  /**
   * 查询全部关注城市（按 orderIndex 升序）
   * @returns 城市列表
   */
  static async getAllCities(): Promise<City[]> {
    const store = CityDb.requireStore();
    try {
      const predicates = new relationalStore.RdbPredicates(CityDb.TABLE_NAME);
      predicates.orderByAsc('orderIndex');
      const resultSet = await store.query(predicates, CityDb.COLUMNS);
      const list: City[] = [];
      while (resultSet.goToNextRow()) {
        list.push(CityDb.readCity(resultSet));
      }
      resultSet.close();
      return list;
    } catch (e) {
      throw new Error((e as Error).message || 'query cities failed');
    }
  }

  /**
   * 获取当前选中的城市（isCurrent=1）；没有则返回 null
   */
  static async getCurrentCity(): Promise<City | null> {
    const store = CityDb.requireStore();
    try {
      const predicates = new relationalStore.RdbPredicates(CityDb.TABLE_NAME);
      predicates.equalTo('isCurrent', 1).limitAs(1);
      const resultSet = await store.query(predicates, CityDb.COLUMNS);
      let city: City | null = null;
      if (resultSet.goToNextRow()) {
        city = CityDb.readCity(resultSet);
      }
      resultSet.close();
      return city;
    } catch (e) {
      throw new Error((e as Error).message || 'query current city failed');
    }
  }

  /**
   * 添加关注城市
   * - 同名城市已存在：忽略（幂等，不重复添加）
   * - 表为空时：新城市自动成为当前城市（保证始终有 current）
   * - 排序：追加到列表末尾（orderIndex = 当前最大值 + 1）
   *
   * @param cityName 城市名
   */
  static async addCity(cityName: string): Promise<void> {
    const store = CityDb.requireStore();
    const name: string = cityName.trim();
    if (name.length === 0) {
      return;
    }
    try {
      // 查重：已存在直接返回
      const exists: City | null = await CityDb.findByName(name);
      if (exists) {
        return;
      }
      const count: number = await CityDb.getCityCount();
      const maxOrder: number = await CityDb.getMaxOrderIndex();
      const values: relationalStore.ValuesBucket = {
        cityName: name,
        orderIndex: maxOrder + 1,
        isCurrent: count === 0 ? 1 : 0,
        addTime: Date.now()
      };
      await store.insert(CityDb.TABLE_NAME, values);
    } catch (e) {
      throw new Error((e as Error).message || 'add city failed');
    }
  }

  /**
   * 删除关注城市
   * @param id 城市记录 id
   */
  static async deleteCity(id: number): Promise<void> {
    const store = CityDb.requireStore();
    try {
      const predicates = new relationalStore.RdbPredicates(CityDb.TABLE_NAME);
      predicates.equalTo('id', id);
      await store.delete(predicates);
    } catch (e) {
      throw new Error((e as Error).message || 'delete city failed');
    }
  }

  /**
   * 设为当前城市（事务保证表中只有一条 isCurrent=1）
   * 步骤：先把所有城市 isCurrent 置 0，再把目标城市置 1
   * @param id 要设为当前的城市 id
   */
  static async setCurrentCity(id: number): Promise<void> {
    const store = CityDb.requireStore();
    try {
      await store.beginTransaction();
      try {
        const clearValues: relationalStore.ValuesBucket = { isCurrent: 0 };
        const clearPredicates = new relationalStore.RdbPredicates(CityDb.TABLE_NAME);
        clearPredicates.equalTo('isCurrent', 1);
        await store.update(clearValues, clearPredicates);

        const setValues: relationalStore.ValuesBucket = { isCurrent: 1 };
        const setPredicates = new relationalStore.RdbPredicates(CityDb.TABLE_NAME);
        setPredicates.equalTo('id', id);
        await store.update(setValues, setPredicates);

        await store.commit();
      } catch (e) {
        try {
          await store.rollBack();
        } catch (e2) {
          // 回滚失败不掩盖原始错误
        }
        // ArkTS 限制：throw 只能抛 Error 类型，这里把原始异常包装后再抛出
        throw new Error((e as Error).message || 'transaction failed');
      }
    } catch (e) {
      throw new Error((e as Error).message || 'set current city failed');
    }
  }

  /**
   * 批量更新排序（拖拽排序完成后调用）
   * @param list 排序后的城市列表，orderIndex 按数组位置 0..n-1 批量写入
   */
  static async updateOrder(list: City[]): Promise<void> {
    const store = CityDb.requireStore();
    try {
      await store.beginTransaction();
      try {
        for (let i = 0; i < list.length; i++) {
          const values: relationalStore.ValuesBucket = { orderIndex: i };
          const predicates = new relationalStore.RdbPredicates(CityDb.TABLE_NAME);
          predicates.equalTo('id', list[i].id);
          await store.update(values, predicates);
        }
        await store.commit();
      } catch (e) {
        try {
          await store.rollBack();
        } catch (e2) {
          // 回滚失败不掩盖原始错误
        }
        throw new Error((e as Error).message || 'transaction failed');
      }
    } catch (e) {
      throw new Error((e as Error).message || 'update order failed');
    }
  }

  // ============================================================
  // 内部工具方法
  // ============================================================

  private static requireStore(): relationalStore.RdbStore {
    if (CityDb.store === null) {
      throw new Error('CityDb not initialized, call initDb first');
    }
    return CityDb.store;
  }

  private static readCity(rs: relationalStore.ResultSet): City {
    try {
      return {
        id: rs.getLong(rs.getColumnIndex('id')),
        cityName: rs.getString(rs.getColumnIndex('cityName')),
        orderIndex: rs.getLong(rs.getColumnIndex('orderIndex')),
        isCurrent: rs.getLong(rs.getColumnIndex('isCurrent')),
        addTime: rs.getLong(rs.getColumnIndex('addTime'))
      };
    } catch (e) {
      throw new Error((e as Error).message || 'read city row failed');
    }
  }

  private static async getCityCount(): Promise<number> {
    const store = CityDb.requireStore();
    try {
      const rs = await store.querySql('SELECT COUNT(*) AS cnt FROM ' + CityDb.TABLE_NAME);
      let count: number = 0;
      if (rs.goToNextRow()) {
        count = rs.getLong(rs.getColumnIndex('cnt'));
      }
      rs.close();
      return count;
    } catch (e) {
      throw new Error((e as Error).message || 'count cities failed');
    }
  }

  private static async getMaxOrderIndex(): Promise<number> {
    const store = CityDb.requireStore();
    try {
      const rs = await store.querySql('SELECT MAX(orderIndex) AS mx FROM ' + CityDb.TABLE_NAME);
      let max: number = 0;
      if (rs.goToNextRow()) {
        max = rs.getLong(rs.getColumnIndex('mx'));
      }
      rs.close();
      return max;
    } catch (e) {
      throw new Error((e as Error).message || 'query max order failed');
    }
  }

  private static async findByName(cityName: string): Promise<City | null> {
    const store = CityDb.requireStore();
    try {
      const predicates = new relationalStore.RdbPredicates(CityDb.TABLE_NAME);
      predicates.equalTo('cityName', cityName).limitAs(1);
      const rs = await store.query(predicates, CityDb.COLUMNS);
      let city: City | null = null;
      if (rs.goToNextRow()) {
        city = CityDb.readCity(rs);
      }
      rs.close();
      return city;
    } catch (e) {
      throw new Error((e as Error).message || 'find city failed');
    }
  }
}
