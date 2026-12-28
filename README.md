# 心境调色盘（MoodPalette）

基于 HarmonyOS Stage 模型与 ArkTS 开发的情绪手账应用：用调色盘的方式记录每日心情——在日历上按情绪颜色查看一个月的状态，按天新增、补记或编辑手账并配图，查看月度情绪统计与连续打卡，并支持把数据导出为 JSON / CSV 备份或从备份恢复。

手账、图片和统计数据全部保存在本机 SQLite 与应用沙箱中，不上传任何用户数据；仅「每日一句」会在联网时向公共接口发起一次只读 GET 请求，断网时自动回退到内置的 100 条本地语录，应用仍可完整使用。

## 功能特性

- **情绪日历**：按月展示，支持上/下月切换、日期选择器跳转、回到今天。当天有一种情绪时整格着色，多种情绪时按等面积分格绘制（2 种左右各半、3 种 Y 形三分、4 种四宫格、5 种上 2 下 3、6 种六宫格）；今天与选中日期有高亮边框。
- **新增 / 编辑 / 补记手账**：选择 6 种情绪之一、填写文字、从相册选择最多 3 张图片；今天新增为「记录今日心情」，往日新增为「补记手账」，未来的日期只能查看不能新增（日历上置灰，点击提示“这一天还没到，暂时不能记手账”），编辑已有手账时心情锁定为原心情。
- **图片转存沙箱**：选图时仅把相册临时 URI 作为过渡，保存时复制到应用沙箱 `filesDir/images/`，数据库只保存沙箱路径，避免授权失效后图片打不开。
- **当日详情**：查看某一天的全部手账，点击图片全屏预览，支持编辑、删除与继续新增/补记。
- **删除二次确认**：详情页与编辑页的删除操作都会弹出确认框，展示情绪标签、内容摘要并提示「删除后无法恢复」。
- **月度统计**：主要情绪（并列时全部展示，如「😄开心/😴疲惫」）与激励语、各情绪占比（按条数计占比、按日去重计天数）、情绪画像（出现过的情绪、最常记录的星期、字数、带图手账）、按周趋势（色条显示每周情绪构成）、星期分布柱状图、累计总览（累计天数/手账/当前连续/最长连续/最常记录的情绪）。
- **连续打卡**：日历页展示当前连续天数、累计天数、最长连续天数与徽章（💤 等待第一次打卡 → 🌱 初来乍到 → 🌿 小有坚持 → ⭐ 一周达人 → 🏆 满月打卡 等），并显示距离下一枚徽章还差几天。
- **每日一句（联网优先，离线可用）**&#8203;：`QuoteService` 通过 `@kit.NetworkKit` 的 `http` 模块向一言公共接口（`https://v1.hitokoto.cn/?c=d&c=i&encode=json`）请求当天一句，设置 4 秒连接/读取超时；成功时展示句子及出处，失败（断网、超时、非 200、字段缺失或超长）静默回退到 `QuoteUtil` 内置的 100 条本地语录，不弹错误提示；同一会话内同一天只请求一次，点「换一句」则改为从本地语录随机抽取。
- **空状态引导**：新用户没有任何手账时，日历页与统计页显示引导卡片，一键跳转去记录第一笔。
- **数据导出与备份**：
  - 导出 JSON（可再次导入恢复）与 CSV（可用 Excel / WPS 查看）；
  - 恢复备份支持「合并恢复」（保留现有手账、按指纹自动跳过重复记录）与「覆盖恢复」（先清空当前数据再写入）；
  - 恢复操作使用数据库事务，任一步失败自动回滚并提示「恢复失败，请重试」。
- **深色模式与安全区**：语义化颜色资源在 `base/` 与 `dark/` 各有一份，跟随系统深浅模式自动切换；五个页面根容器均使用 `expandSafeArea` 避让顶部状态栏与底部手势条。
- **无障碍**：纯图标按钮（翻月 `<` / `>`、图片删除 `×`）提供 `accessibilityText` 读屏文案，日历格子朗读「日期 + 今天 + 已记录情绪」，情绪按钮朗读选中状态；日历格子与图片删除按钮的点击区不小于 44vp。

## 情绪说明

| key | 标签 | 颜色 |
| --- | --- | --- |
| happy | 😄开心 | `#FFD54F` |
| calm | 😌平静 | `#81C784` |
| anxious | 😰焦虑 | `#9575CD` |
| tired | 😴疲惫 | `#64B5F6` |
| angry | 😠生气 | `#EF5350` |
| sad | 😢伤心 | `#78909C` |

情绪色为数据语义颜色，不随浅色 / 深色模式变化；彩色底上的文字固定用深色（`on_mood`），保证对比度。

## 技术栈

- HarmonyOS Stage 模型 / ArkTS（DevEco Studio 6.0.2，SDK API 22）
- ArkData `relationalStore` 本地关系型数据库（`MoodPalette.db`，表 `MoodRecord`）
- `@kit.NetworkKit` 的 `http` 模块：每日一句 GET 请求（`INTERNET` 权限）+ 超时与失败回退
- `router` 多页面跳转与参数传递
- `photoAccessHelper.PhotoViewPicker` 选图 + `READ_IMAGEVIDEO` 动态权限
- `fileIo` 沙箱图片复制与 `fileUri` 文件的读取/写入
- `AlertDialog` 确认框、`promptAction` 提示、`Canvas` 绘制情绪分格
- 资源限定词（`base` / `dark`）实现深色模式
- `@ohos/hypium` 本地单元测试（8 个用例，覆盖打卡、统计与备份工具类）

## 目录结构

```text
MoodPalette/
├── AppScope/                         应用级配置（名称、图标、包名 com.example.moodpalette）
├── entry/src/
│   ├── main/
│   │   ├── module.json5              模块配置、页面路由与权限声明（相册读取、网络）
│   │   ├── ets/
│   │   │   ├── entryability/EntryAbility.ets          应用入口，启动时初始化数据库
│   │   │   ├── entrybackupability/EntryBackupAbility.ets  备份扩展能力
│   │   │   ├── model/MoodEntity.ets                   MoodRecord 实体、6 种情绪常量与颜色/标签、图片字段拆分
│   │   │   ├── repository/MoodRepository.ets          SQLite 建表与 CRUD、事务、未初始化抛错
│   │   │   ├── service/MoodService.ets                业务服务：增删改查、按日/按月查询、恢复备份（事务 + 去重）、情绪计数
│   │   │   ├── components/EmptyGuide.ets              可复用的空状态引导卡片
│   │   │   ├── pages/
│   │   │   │   ├── CalendarPage.ets                   日历页（情绪分格、连续打卡、每日一句）
│   │   │   │   ├── EditMoodPage.ets                   新增 / 补记 / 编辑手账页
│   │   │   │   ├── StatDetailPage.ets                 当日手账详情页（预览、编辑、删除）
│   │   │   │   ├── StatMonthPage.ets                  月度统计页
│   │   │   │   └── DataPage.ets                       数据导出与备份恢复页
│   │   │   └── utils/
│   │   │       ├── BackupUtil.ets                     JSON / CSV 生成与备份解析校验
│   │   │       ├── FileUtil.ets                       文件保存与选择 JSON 读取
│   │   │       ├── ImageUtil.ets                      相册临时 URI 转存应用沙箱
│   │   │       ├── PermissionUtil.ets                 相册读取权限申请
│   │   │       ├── QuoteService.ets                   每日一句网络请求与离线回退
│   │   │       ├── QuoteUtil.ets                      本地 100 条每日一句
│   │   │       ├── StatsUtil.ets                      月度统计：占比、打卡率、周趋势、星期分布、字数、累计总览
│   │   │       ├── StreakUtil.ets                     连续打卡天数与徽章计算
│   │   │       └── Theme.ets                          Canvas 等场景读取当前模式颜色字符串
│   │   └── resources/
│   │       ├── base/element/color.json、string.json   浅色语义色与文案
│   │       ├── dark/element/color.json               深色语义色
│   │       ├── base/media/                           background / foreground / startIcon 应用图标
│   │       └── base/profile/main_pages.json          5 个页面路由注册
│   └── test/LocalUnit.test.ets       本地单元测试（StatsUtil / StreakUtil / BackupUtil）
└── README.md
