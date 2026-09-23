# HarmonyOS Life 天气生活助手

一款基于 **HarmonyOS NEXT（ArkTS + ArkUI）** 开发的天气生活助手应用，集实时天气、多城市管理、AI 智能问答、语音交互、天气预警、桌面服务卡片、深浅色主题、天气卡片分享于一体。

> 详细设计文档：[项目开发文档.md](./项目开发文档.md) ｜ 项目报告：[项目报告.md](./项目报告.md)

---

## ✨ 功能特性

| 模块 | 功能说明 |
|------|---------|
| 天气展示 | 实时天气大卡片、24 小时逐小时预报、未来 7 天预报、AQI 空气质量+紫外线卡片（五色等级）、单日天气详情页（日出日落/湿度/紫外线/穿衣建议）、下拉刷新 + 失败一键重试；Canvas 粒子动态背景（晴天太阳光晕 / 雨滴 / 雪花 / 雾），`@ohos.animator` 帧驱动，页面不可见自动暂停 |
| 多城市管理 | 关注城市持久化（RelationalStore），搜索添加、左滑删除、长按拖拽排序、一键切换当前城市，启动自动恢复上次城市；历史搜索记录（LRU 10 条、长按删除、清空） |
| 天气预警 | 全国预警数据接入，分级彩色横幅（红/橙/黄/蓝），点击查看发布单位与防御指南，通知栏推送且按预警 ID 去重 |
| AI 对话 | 接入 Moonshot Kimi 大模型，自动注入当前城市天气与未来预报作为上下文，简洁/详细双回答模式 |
| 语音交互 | ASR 语音输入、TTS 语音播报、自动播报开关（受设置控制） |
| 定位服务 | 系统定位 + 逆地理编码，自动定位当前城市 |
| 桌面服务卡片 | 2×2 桌面卡片展示当前城市实时温度与天气，支持卡片内刷新、每小时定时更新、App 内推数据 |
| 深色模式 | 三态切换（跟随系统/浅色/深色），`resources/dark` 限定词自动换肤，设置持久化、启动即生效 |
| 分享天气卡片 | 一键把当前天气卡片截图保存到系统相册（componentSnapshot + photoAccessHelper） |
| 设置中心 | 语音输入/自动播报/语音播报/预警通知开关、AI 回答模式、温度单位（℃/℉）、深色模式 |

---

## 🛠 技术栈

- **开发语言**：ArkTS（TypeScript 超集，严格类型检查）
- **UI 框架**：ArkUI 声明式开发范式（`@Component` / `@Builder` / `@StorageProp` / `@Watch`）
- **系统能力**：Ability Kit（UIAbility / 服务卡片 FormExtensionAbility）、Location Kit（定位+逆地理编码）、Media Library Kit（相册写入）、Image Kit（图片编码）、Core File Kit（文件读写）
- **数据存储**：Preferences（设置持久化）+ RelationalStore（城市关注表）+ AppStorage（跨页全局状态）
- **网络请求**：`@kit.NetworkKit` 的 http 模块
- **AI 接口**：Moonshot Kimi（OpenAI 兼容 `/chat/completions`）
- **天气接口**：uapis 天气 API（实况+24h / 7 天预报）+ 独立预警接口

---

## 📁 项目结构

```
entry/src/main/ets/
├── entryability/
│   ├── EntryAbility.ets        # 应用入口：灌入设置、按主题设置 ColorMode
│   └── EntryFormAbility.ets    # 桌面服务卡片 Ability（注册/定时更新/卡片事件）
├── entrybackupability/
│   └── EntryBackupAbility.ets  # 备份能力（系统生成）
├── pages/
│   ├── Index.ets               # 主页面：底部 Tab 导航（首页 / AI交互 / 设置）
│   ├── HomePage.ets            # 首页：天气大卡片、24h/7天、预警横幅、城市切换弹窗、分享
│   ├── ChatPage.ets            # AI 交互页：天气横幅、对话、语音输入/播报
│   ├── SettingsPage.ets        # 设置页：开关、AI 模式、温度单位、深色模式
│   ├── CityManage.ets          # 城市管理页：搜索添加、左滑删除、长按排序、切换
│   ├── DayDetail.ets           # 单日天气详情页：日出日落/湿度/紫外线/穿衣建议（路由传参）
│   └── test.ets                # 遗留布局测试页（未注册使用，可忽略）
├── components/
│   ├── AqiCard.ets              # AQI 空气质量 + 紫外线卡片（五色等级映射，无数据自动隐藏）
│   ├── CurrentWeatherCard.ets   # 天气大卡片：动图/渐变背景 + 粒子层 + 温度/三指标（含截图 id）
│   ├── HourlySection.ets        # 24 小时逐小时预报（横向滑动）
│   ├── DailySection.ets         # 未来 7 天预报（行点击回调 → 详情页）
│   ├── MessageBubble.ets        # 聊天消息气泡组件（用户/AI 双样式）
│   └── WeatherParticleLayer.ets # 天气粒子动画层（Canvas + Animator 帧驱动）
├── api/
│   ├── WeatherApi.ets          # 天气实况+24小时 / 7天预报
│   └── AlarmApi.ets            # 天气预警（独立接口）
├── service/
│   ├── KimiApi.ets             # Kimi 大模型（Bearer 认证）
│   ├── VoiceService.ets        # 语音服务（ASR 识别 + TTS 合成）
│   └── NotificationService.ets # 通知栏预警推送
├── db/
│   └── CityDb.ets              # RelationalStore 封装：关注城市表 CRUD + 事务
├── model/
│   ├── WeatherModels.ets       # 天气/预警/快照数据模型
│   └── ChatModel.ets           # 聊天数据模型
├── utils/
│   ├── WeatherUtils.ets        # 天气图标/背景映射、温度换算、AQI 等级色
│   └── LocationHelper.ets      # 定位权限 + 逆地理编码
├── common/
│   ├── Constants.ets           # 全局常量 + API Key（⚠️ 需替换为你的 Key）
│   ├── PreferencesHelper.ets   # Preferences 封装（磁盘 + AppStorage 双写）
│   └── WidgetManager.ets       # 服务卡片数据管理与 formId 登记
└── widget/
    └── WidgetCard.ets          # 2×2 桌面卡片 UI

entry/src/main/resources/
├── base/
│   ├── element/                # color.json（语义色）/ string.json（文案）
│   ├── media/                  # 应用图标
│   ├── profile/                # main_pages.json / form_config.json（卡片配置）
│   └── rawfile/                # 天气背景 GIF、天气图标、Tab 图标等
└── dark/
    └── element/color.json      # 深色模式配色覆盖（与 base 同名资源自动切换）
```

---

## 🚀 快速开始

### 环境要求

- DevEco Studio（HarmonyOS NEXT 版本，API 12+）
- HarmonyOS 真机或模拟器（服务卡片 / 定位 / 语音需要真机体验最佳）

### 构建运行

1. 用 DevEco Studio 打开项目根目录，等待工程 Sync 完成（首次会自动下载依赖）。
2. 配置 API Key（见下文「配置说明」）。
3. 选择 `entry` 模块，点击 Run 部署到模拟器/真机。

### 配置说明

⚠️ **替换 API Key**：所有 Key 集中在 `entry/src/main/ets/common/Constants.ets`：

| 常量 | 说明 |
|------|------|
| `WEATHER_API_KEY` / `WEATHER_API_BASE_URL` | uapis 天气接口（实况/24h/7天/预警） |
| `KIMI_API_KEY` / `KIMI_BASE_URL` | Moonshot Kimi 大模型接口 |
| `DEFAULT_CITY` | 首次启动默认城市（当前为「西安」） |

> 建议申请自己的 Key 后替换，避免占用共享额度。正式发布前应将 Key 迁移到服务端代理，避免泄露。

### 权限清单（module.json5）

| 权限 | 用途 |
|------|------|
| `ohos.permission.INTERNET` | 网络请求 |
| `ohos.permission.APPROXIMATELY_LOCATION` / `LOCATION` | 定位 + 逆地理编码 |
| `ohos.permission.MICROPHONE` | 语音输入（ASR） |
| `ohos.permission.WRITE_IMAGEVIDEO` | 分享天气卡片保存到相册（user_grant，首次使用弹窗授权） |

---

## 🧠 核心设计

### 多城市管理（RelationalStore）

- 表 `favorite_cities`：`id`（自增主键）/ `cityName` / `orderIndex`（排序）/ `isCurrent`（当前城市标记）/ `addTime`。
- `CityDb.ets` 单例封装全部 CRUD：`initDb`（幂等建表）/ `getAllCities` / `addCity`（同名去重）/ `deleteCity` / `setCurrentCity`（事务内先清全部 `isCurrent` 再置目标，保证唯一当前城市）/ `updateOrder`（批量写排序）。
- 跨页同步：城市管理页每次变更自增 `AppStorage['cityListVersion']`，首页 `@StorageProp` + `@Watch` 自动刷新。
- 首页启动：`initDb → getCurrentCity → loadCity`，无记录则用默认城市，重启不丢上次选择。

### 桌面服务卡片

- `EntryFormAbility`（type=form，2×2，`updateDuration: 1h` 定时刷新）。
- App → 卡片：`formProvider.updateForm` 批量推送（单卡片失败不影响整体）；卡片 → App：`postCardAction`（跳转首页 / 点击刷新）。
- 首页天气刷新成功后经 `WidgetManager.pushWeather(snap)` 同步推送到已登记卡片。

### 深色模式

- 三态：跟随系统 / 浅色 / 深色，设置页选择后立即生效并持久化。
- `ApplicationContext.setColorMode()`（`COLOR_MODE_NOT_SET/LIGHT/DARK`）驱动 `resources/dark` 限定词资源自动切换，页面颜色全部走 `$r('app.color.*')`，无需代码判断深浅。

### 分享天气卡片

- 天气大卡片 `id='weatherShareCard'`，右上角「分享」按钮为外层兄弟节点（截图不含按钮）。
- 链路：`WRITE_IMAGEVIDEO` 动态授权 → `componentSnapshot.get()` 截图 → `imagePacker.packToFile` 编码 JPEG → `photoAccessHelper.createAsset` 写入系统相册。

---

## 📦 版本记录

| 版本 | 内容 |
|------|------|
| v1.0 | 基础版：天气展示、AI 对话、语音、定位、预警通知、设置 |
| v1.1 | 多城市管理：数据库持久化、搜索添加、左滑删除、长按排序、城市切换 |
| v1.2 | 桌面服务卡片：2×2 卡片、定时刷新、卡片内刷新、App 推数据 |
| v1.3 | 深色模式三态切换 + 全页面颜色资源化；天气卡片分享保存相册 |
| v1.4 | 天气粒子动画：Canvas 粒子系统（晴日光晕/雨滴/雪花/雾），`@ohos.animator` 帧驱动，按天气自动切换、页面不可见即暂停 |
| v1.4.1 | 修复数据库初始化：`getContext(this)`（FA 遗留 API）→ `EntryAbility.onCreate` 的 `this.context` + 页面 `getUIContext()`，修复城市增删失效；新增历史搜索记录（Preferences JSON + LRU，10 条上限、长按删除、清空） |
| v1.5 | AQI 空气质量 + 紫外线卡片（五色等级映射、首要污染物）；单日天气详情页（路由传参）；首页下拉刷新（Refresh）+ 错误一键重试 |
| v1.6 | 工程治理：编译零警告（79→0，Deprecated API 全迁移 getPromptAction/getRouter/getComponentSnapshot/createAnimator + CityDb @throws 全部 try/catch）；HomePage 拆组件（1209→892 行）：AqiCard/CurrentWeatherCard/HourlySection/DailySection 独立化，回调解耦 |

---

## 📄 其他

- 开发文档：[项目开发文档.md](./项目开发文档.md)（架构、原理、关键代码）
- 项目报告：[项目报告.md](./项目报告.md)（项目背景、技术方案、测试结论）
