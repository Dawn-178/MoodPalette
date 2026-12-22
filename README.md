# MoodPalette（心境调色盘）

基于 HarmonyOS Stage 模型与 ArkTS 开发的本地情绪手账应用：按月查看情绪日历、按天记录心情与配图、查看月度情绪统计。

## 技术栈
- HarmonyOS 6.0+ / ArkTS / Stage 应用模型
- ArkData relationalStore 本地关系型数据库，应用重启数据不丢失
- router 多页面跳转与参数传递
- PhotoViewPicker 选图 + READ_IMAGEVIDEO 动态权限申请

## 功能清单
- 情绪日历：按月份展示，有记录的日期按情绪着色，支持切换月份
- 新增/编辑手账：选择 4 种情绪、填写文字、从相册选图、保存
- 详情与统计：查看当日记录、删除记录、查看本月各情绪天数统计

## 目录结构
entry/src/main/ets/
├── entryability/  应用入口，启动初始化数据库
├── model/         实体类与情绪配置
├── repository/    数据库 CRUD 封装
├── service/       业务服务与统计逻辑
├── pages/         三个业务页面
└── utils/         权限工具类

## 运行方式
使用 DevEco Studio 打开工程，等待 Sync 完成后运行 entry 模块（模拟器或真机）。

## Git 提交规范
feat / fix / docs / chore 前缀，按功能模块小步提交。
