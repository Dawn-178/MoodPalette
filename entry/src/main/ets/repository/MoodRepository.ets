import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { MoodRecord } from '../model/MoodEntity';

const STORE_CONFIG: relationalStore.StoreConfig = {
  name: 'MoodPalette.db',
  securityLevel: relationalStore.SecurityLevel.S1
};

const CREATE_TABLE_SQL = 'CREATE TABLE IF NOT EXISTS MoodRecord (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
  'dateStr TEXT, ' +
  'moodType TEXT, ' +
  'content TEXT, ' +
  'imageUri TEXT, ' +
  'createTime INTEGER)';

export class MoodRepository {
  private static store: relationalStore.RdbStore | null = null;
  private static initPromise: Promise<void> | null = null;

  static initDB(context: common.UIAbilityContext): Promise<void> {
    if (MoodRepository.initPromise === null) {
      const p: Promise<void> = MoodRepository.doInit(context);
      MoodRepository.initPromise = p;
      // 初始化失败时清空缓存，下一次调用可以重试
      p.catch((err: Error) => {
        console.error('initDB failed: ' + JSON.stringify(err));
        if (MoodRepository.initPromise === p) {
          MoodRepository.initPromise = null;
        }
      });
    }
    return MoodRepository.initPromise as Promise<void>;
  }

  private static async doInit(context: common.UIAbilityContext): Promise<void> {
    const store = await relationalStore.getRdbStore(context, STORE_CONFIG);
    await store.executeSql(CREATE_TABLE_SQL);
    MoodRepository.store = store;
  }

  // 取数据库实例：未初始化直接抛错，避免写操作静默失败
  private static getStore(): relationalStore.RdbStore {
    const store = MoodRepository.store;
    if (store === null) {
      throw new Error('数据库尚未初始化');
    }
    return store;
  }

  // 开启事务；未初始化时抛错
  static beginTransaction(): void {
    MoodRepository.getStore().beginTransaction();
  }

  static commitTransaction(): void {
    MoodRepository.getStore().commit();
  }

  static rollbackTransaction(): void {
    MoodRepository.getStore().rollBack();
  }

  static async addRecord(record: MoodRecord): Promise<void> {
    const store = MoodRepository.getStore();
    const sql = 'INSERT INTO MoodRecord (dateStr, moodType, content, imageUri, createTime) VALUES (?, ?, ?, ?, ?)';
    const args: Array<relationalStore.ValueType> = [
      record.dateStr,
      record.moodType,
      record.content,
      record.imageUri,
      record.createTime
    ];
    await store.executeSql(sql, args);
  }

  static async updateRecord(record: MoodRecord): Promise<void> {
    const store = MoodRepository.getStore();
    const sql = 'UPDATE MoodRecord SET moodType = ?, content = ?, imageUri = ? WHERE id = ?';
    const args: Array<relationalStore.ValueType> = [
      record.moodType,
      record.content,
      record.imageUri,
      record.id
    ];
    await store.executeSql(sql, args);
  }

  private static readAll(resultSet: relationalStore.ResultSet): MoodRecord[] {
    const idIdx = resultSet.getColumnIndex('id');
    const dateIdx = resultSet.getColumnIndex('dateStr');
    const moodIdx = resultSet.getColumnIndex('moodType');
    const contentIdx = resultSet.getColumnIndex('content');
    const imageIdx = resultSet.getColumnIndex('imageUri');
    const timeIdx = resultSet.getColumnIndex('createTime');
    const list: MoodRecord[] = [];
    while (resultSet.goToNextRow()) {
      list.push(new MoodRecord(
        resultSet.getLong(idIdx),
        resultSet.getString(dateIdx),
        resultSet.getString(moodIdx),
        resultSet.getString(contentIdx),
        resultSet.getString(imageIdx),
        resultSet.getLong(timeIdx)
      ));
    }
    return list;
  }

  static async queryByDate(dateStr: string): Promise<MoodRecord[]> {
    const store = MoodRepository.store;
    if (store === null) {
      return [];
    }
    const predicates = new relationalStore.RdbPredicates('MoodRecord');
    predicates.equalTo('dateStr', dateStr);
    const resultSet = await store.query(predicates);
    const list = MoodRepository.readAll(resultSet);
    resultSet.close();
    return list;
  }

  static async queryMonth(startDate: string, endDate: string): Promise<MoodRecord[]> {
    const store = MoodRepository.store;
    if (store === null) {
      return [];
    }
    const predicates = new relationalStore.RdbPredicates('MoodRecord');
    predicates.between('dateStr', startDate, endDate);
    const resultSet = await store.query(predicates);
    const list = MoodRepository.readAll(resultSet);
    resultSet.close();
    return list;
  }

  // 查询全部记录，用于连续打卡天数统计
  static async queryAllRecords(): Promise<MoodRecord[]> {
    const store = MoodRepository.store;
    if (store === null) {
      return [];
    }
    const predicates = new relationalStore.RdbPredicates('MoodRecord');
    const resultSet = await store.query(predicates);
    const list = MoodRepository.readAll(resultSet);
    resultSet.close();
    return list;
  }

  static async deleteRecord(id: number): Promise<void> {
    const store = MoodRepository.getStore();
    const predicates = new relationalStore.RdbPredicates('MoodRecord');
    predicates.equalTo('id', id);
    await store.delete(predicates);
  }

  // 清空全部记录，用于「覆盖恢复」；在事务中执行时随事务一起提交或回滚
  static async clearAllRecords(): Promise<void> {
    const store = MoodRepository.getStore();
    await store.executeSql('DELETE FROM MoodRecord');
  }
}
