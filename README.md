# 文明 6 联机优化 Mod 整合项目（Civ 6 Multiplayer QoL Pack）

本仓库用于管理《文明 6（Civilization VI）》多人联机优化整合包 **`MP_QoL_Pack`（v1.3）**（含《海克斯大乱斗》联机失步修复版、军事工程师批量自动铺铁路、吸血鬼状态与共享劳动力恢复、灌溉清区域下泛滥平原、原版 P0-P1 无争议 Bug 修复集、跨平台性能优化、房主一键跳水及 10 个常用体验增强 Mod 的防 Desync/OOS 重写版本）及其 macOS / Windows 创意工坊发布脚本。

---

## 目录结构

| 目录 / 文件 | 说明 |
| :--- | :--- |
| `MP_QoL_Pack/` | **整合包主体**：联机防重载功能整合包（UUID `c8d4f2a1-9e3b-4c7d-a512-6f0e8b3c1d49`，`v1.3`，`AffectsSavedGames=1`） |
| `WORKSHOP_DESCRIPTION.md` | Steam 创意工坊网页端介绍页 BBCode 完整文案（可直接粘贴到创意工坊编辑页；命令行上传也可使用 `--sync-metadata` 从 `.modinfo` 自动同步纯文本简介） |
| `CHANGELOG.md` | 全量变更日志（精确到分钟，含每次修改内容、原因与联机影响） |
| `AGENTS.md` | 仓库开发、联机防重载红线与独立 Agent 合并审核规范 |
| `assets/workshop_preview.jpg` | Steam 创意工坊 16:9 封面预览图（`1280×720`，`< 1 MB`，默认不自动上传；加 `-WithPreview` / `--with-preview` 时读取） |
| `scripts/publish_steam.ps1` | Windows Steam 创意工坊发布脚本（支持 `steamcmd` 自动检测/下载、`.modinfo` 完整性校验、离线 ZIP 打包与本地 Mods 目录安装，默认不覆盖工坊封面） |
| `scripts/publish_steam.sh` | macOS Steam 创意工坊发布脚本（`.modinfo` 完整性校验、`steamcmd` 自动探测、`--dry-run` 预览、离线 ZIP 打包与本地 Mods 目录安装，默认不覆盖工坊封面） |
| `scripts/publish_steam.bat` | `publish_steam.ps1` 的双击/CMD 快捷启动入口（自动绕过 PowerShell ExecutionPolicy） |
| `Logs/`（已忽略） | 本地联机排障日志目录，已加入 `.gitignore`，不纳入 Git 追踪 |

---

## 一、修改目的

### 1.1 背景与目标

在多人联机游玩《文明 6》（配合《海克斯大乱斗》与 10 个常用体验增强 Mod）时，对局中频繁触发**重新加载（Reloading / Desync / OOS）**，严重影响联机体验。

本项目旨在：
- 系统梳理并遵循《文明 6》多人联机 Mod 底层编程规范；
- 在**完整保留原有功能不变**的前提下，重写除《海克斯大乱斗》以外的全部 **10 个 Mod**，彻底消除 UI 侧触发联机同步异常的隐患；
- 将重写后的 10 个 Mod 合并为一个统一、零运行时报错、跨模块性能优化的整合包 `MP_QoL_Pack`，降低联机房间的订阅与版本同步成本。

### 1.2 文明 6 联机防重载（防 Desync）核心编程规则

文明 6 联机采用**确定性锁步（Deterministic Lockstep）架构**：房主与所有客机在本地独立运行同一份 Gameplay 模拟并在关键节点校验游戏状态哈希。任意一端的模拟状态、配置同步或网络指令队列出现偏差，都会强制触发全员重新加载。

本次改造严格遵守以下 **6 条红线**：

1. **严禁在联机局中从 UI 修改 `GameConfiguration` / 滥用 `PlayerConfigurations` + `Network.BroadcastPlayerInfo()`**
   - 纯本地 UI 偏好与计算缓存必须留在本地内存，禁止污染跨网同步的配置表或高频大包广播。
2. **`AffectsSavedGames=0` 的纯 UI Mod 严禁侵入 Gameplay 数据库与脚本**
   - 纯 UI 功能不得挂载 `<AddGameplayScripts>` 或向核心表（`Types`、`Notifications`、`GlobalParameters`、`Colors` 等）执行 `<UpdateDatabase>`。
3. **规范处理外交与交易异步网络指令（`DiplomacyManager` / `DealManager`）**
   - 必须使用串行状态机、可取消的带 Token 超时机制、握手完成校验、`deal:Validate()` 成交前验证，以及切回合强制安全中止与会话关闭。
4. **Gameplay 确定性与 UI/Gameplay 严格分离**
   - Gameplay 层禁止依赖 `Game.GetLocalPlayer()` 或用遍历顺序不确定的 `pairs()` 触发状态变更；UI 层禁止调用 `Game.GetRandNum` 消耗全局同步随机流。
5. **杜绝硬编码玩家 ID（`0`）与旧版核心 UI 整文件硬覆盖**
   - 统一使用 `Game.GetLocalPlayer()`；尽量采用 `ReplaceUIScript`（`include` 原版后增量 Hook）或独立 UI Context，避免抹掉官方后续多人补丁。
6. **完善的生命周期清理与高频性能控制**
   - 完整监听 `Events.LocalPlayerChanged`，在 `OnShutdown` 中彻底反注册事件、清理 `ExposedMembers` 与跨父节点挂载控件；消除每帧轮询和重复全量扫描 `GameEffects.GetModifiers()`。

---

## 二、当前进度

- [x] **阶段 1：全量源码审计与风险分级**
  - 完成全部 11 个 Mod（含《海克斯大乱斗》）的代码排查、联机红线定位与重写方案确认。
- [x] **阶段 2：10 个单 Mod 联机优化重写（已完成并归档至整合包）**
  - 完成除《海克斯大乱斗》外全部 10 个 Mod 的独立重写与静态/实库校验（77 个 XML/modinfo、48 个 Lua、SQLite 实库测试均为 0 错误），现已全部整合进 `MP_QoL_Pack/` 并清理旧参考目录。
- [x] **阶段 3：整合包深度加固与 v1.3 体验扩展（`MP_QoL_Pack/`）**
  - 完成 10 个优化 Mod、房主一键跳水与修复联机失步的《海克斯大乱斗》统一整合；并在 `v1.3` 新增**跨平台性能优化**、**原版无争议 P0-P1 Bug 修复集**、**吸血鬼战力显示与帝国共享劳动力恢复**、**灌溉清除区域下泛滥平原与科技树动态说明**及**军事工程师批量自动铺设铁路**，全部通过独立审核 Agent 的联机防重载红线与边界复审。
- [x] **阶段 4：Steam 创意工坊发布流程就绪与持续维护**
  - 已在 Steam 创意工坊发布条目（`PublishedFileID = 3863402268`），并配备 macOS（`scripts/publish_steam.sh`）与 Windows（`scripts/publish_steam.ps1` / `.bat`）一键校验、同步简介、打包与发布脚本。

---

## 三、修改实施方案

### 3.1 全部 11 个 Mod 风险总览

| 风险等级 | 原目录 | Mod 名称 | 核心联机隐患 | 处理方式 |
| :--- | :--- | :--- | :--- | :--- |
| 🔴 **极高** | `2460661464` | **Quick Deals（快捷交易）** | 高频外交网络包 + 1 秒假超时计时器未停止 + 未等握手直接发 `ACCEPTED` + 多余 `GameplayScript`/`UpdateDatabase` | 重写并并入整合包 |
| 🔴 **极高** | `2428969051` | **Detailed Map Tacks（详细地图钉）** | 每回合/每次地形建筑变化都将全部图钉数据序列化写入 `PlayerConfigurations` 并调用 `Network.BroadcastPlayerInfo()` | 重写并并入整合包 |
| 🟠 **高** | `871712879` | **More Lenses（更多滤镜）** | 局内调 `GameConfiguration.SetValue()`、往 `PlayerConfigurations` 塞代码串并 `loadstring`、3 处改库却标 `AffectsSavedGames=0`、硬覆盖旧版 `minimappanel` | 重写并并入整合包 |
| 🟠 **中高** | `2266952591` | **Extended Policy Cards（扩展政策卡）** | 硬编码玩家 ID 为 `0`（联机客机 Bug）、整文件硬覆盖 2018 年旧版 `GovernmentScreen.lua` | 重写并并入整合包 |
| 🟡 **中** | `1312585482` | **Better Report Screen（更好报告界面）** | `AffectsSavedGames=0` 却写 `GlobalParameters` 并建 `RLLReports` 表；`ExposedMembers.RMA` 无清理；缺少 `LocalPlayerChanged` 与事件去重 | 重写并并入整合包 |
| 🟡 **中低** | `970270416` | **Removable Resources and Features（可收获全资源）** | 暴力 `DELETE FROM Resource_Harvests`、缺少幂等去重、英文硬覆写 `Technologies.Description` 破坏中文、缺少 `AffectsSavedGames=1` | 重写并并入整合包 |
| 🟢 **低** | `3736676129` | **AWASE0530_RANGE_DISPLAY（放置辐射范围）** | 未响应 `LocalPlayerChanged`、每帧轮询、全量扫 `GameEffects.GetModifiers()`、卸载未清理控件 | 重写并并入整合包 |
| 🟢 **低** | `3776752523` | **AWASE0728_RANGE_DISPLAY2（已建辐射范围）** | `OnShutdown` 漏反注册事件且未回收挂到小地图的控件（重载会叠影/双倍触发）、未监听 `LocalPlayerChanged` | 重写并并入整合包 |
| 🟢 **低** | `3799786043` | **AWASE0912_SHOWDISTRICTICONS（区域图标显示）** | `OnShutdown` 漏反注册事件且未回收控件、`OnInit(isReload)` 时序隐患、未监听 `LocalPlayerChanged` | 重写并并入整合包 |
| 🟢 **极低** | `2849470540` | **Better Builder Charges Tracking（工人劳动力助手）** | 纯 UI Hook 结构健康，仅缺少边界空值保护与 0 劳动力隐藏 | 轻量加固并并入整合包 |
| 🔴 **高（联机实测确认）** | `3751996207` | **海克斯大乱斗 V1.0.3** | 开启 AI 海克斯时 `Haikesi_GamePlay_Script.lua` 第 312 行使用 `pairs(param.AIChoices)` 按非确定性哈希顺序挂载 Modifier，导致 `DynamicModifier` 自增 ID 跨端错位并触发第 10 回合起每回合连环重载；传送与入口按钮缺少 `OnShutdown` 清理 | **已修复并并入整合包（v1.2）** |

### 3.2 各模块核心重写摘要

1. **`2460661464` — Quick Deals（快捷交易）**
   - 移除 `AddGameplayScripts`（`qd_cachemanager.lua`）与 `UpdateDatabase`（`qd_notifications.xml`），彻底改造为 **100% 纯 UI Mod**。
   - 使用**顶部按钮角标红点 + 悬浮交易摘要 Tooltip** 替代系统通知，彻底移除 `GameConfiguration.SetValue` 和 `NotificationManager.SendNotification`。
   - 重写 `qd_offerautomator.lua` / `.xml`：实现带 Token 校验的可取消超时器（延长至约 3 秒适配联机延迟）、修复 `ContinueAIOfferAccept` 未等外交握手就发 `ACCEPTED` 的竞态、修复 `ContinueMultiTurnGoldUpdate` 漏参及队列入参 Bug、在 `LocalPlayerTurnEnd` / `LocalPlayerChanged` 强制安全中止并关闭外交会话。

2. **`2428969051` — Detailed Map Tacks（详细地图钉）**
   - 重写 `dmt_mappinsubjectmanager.lua` 并移除未使用的 `dmt_serialize.lua`：图钉产出与可放置信息改为纯本地内存缓存，**彻底消除 `PlayerConfigurations:SetValue` 大包写入与高频 `Network.BroadcastPlayerInfo()` 广播**，改为纯本地 `LuaEvents.DMT_RefreshMapPins` 即时刷新。
   - 自动删图钉偏好移至本地 UI 状态，联机下仅在本地玩家回合激活时执行自动删图钉，队友共享图钉也在本地自动计算展示。

3. **`871712879` — More Lenses（更多滤镜）**
   - 移除全部 3 个 SQL 文件（`ml_settingsschema.sql`、`ml_settings.sql`、`morelenses_colors.sql`），新增纯 Lua 模块 `ML_Common.lua` 统一管理本地设置、资源过滤缓存与全部滤镜颜色（零数据库侵入）。
   - 重写 `ml_settingspanel.lua` 与 `ModLens_Resource.lua`，彻底移除 `GameConfiguration.SetValue`、`PlayerConfigurations:SetValue` 与 `loadstring`。
   - 修复 `LensSupport.lua` 中 `ipairs(PlayerManager.GetAliveMinorIDs())` 少写 `_,` 导致城邦 ID 取错的 Bug，补全 `minimappanel.lua` / `modallenspanel.lua` 的 `OnShutdown` 清理，修复 `ModLens_Resource.xml` 重复属性。

4. **`2266952591` — Extended Policy Cards（扩展政策卡）**
   - 删除 2869 行的 2018 年旧版 `GovernmentScreen.lua` 整文件硬覆盖，改为轻量级 `ReplaceUIScript` Hook（`GovernmentScreen_EPC.lua`），自动继承官方最新多人补丁。
   - 修复硬编码玩家 ID `0` 的联机客机 Bug，改为正确传入 `Game.GetLocalPlayer()`。

5. **`1312585482` — Better Report Screen（更好报告界面）**
   - 移除 `BetterReportScreen_Database.sql` 与 `RLL/ReportsListLoader.sql`，将版本号与报告列表移入纯 Lua，实现零局内数据库写入。
   - 强化 `RealModifierAnalysis.lua`：去重 `GovernorAssigned` / `GovernorPromoted` 事件、补充 `LocalPlayerChanged` 缓存失效与 `OnShutdown` 清理（含 `ExposedMembers.RMA = nil`）；修复 `reportscreen.xml` 与 `FontIconsRMI.xml` 的 XML 语法瑕疵。

6. **`970270416` — Removable Resources and Features（可收获全资源）**
   - 按需求严格维持原规则范围（保留 `FEATURE_FLOODPLAINS` 与 `FEATURE_REEF`，不额外补齐 GS 草原/平原泛滥平原），删除废弃的 `HarvestableResources.xml`。
   - 显式设置 `AffectsSavedGames=1`；重写 `TCHarvestableResources.sql` 使用 `TEMP` 表、按资源确定性去重、`COALESCE(RevealedEra, 1)` 空值保护及 `INSERT OR REPLACE`，不再用错误英文覆盖游戏科技中文描述。

7. **`2849470540`、`3736676129`、`3776752523`、`3799786043` — 工人劳动力与 Awase 3 个辅助 UI**
   - `UnitFlagManager_BuilderCharges.lua`：增加空值保护，劳动力归零时显式隐藏角标。
   - Awase 3 个脚本：补全 `LocalPlayerChanged` 同步、`OnShutdown` 全事件反注册与挂载控件销毁，并缓存城邦辐射范围加成以避免高频全量扫描 `GameEffects.GetModifiers()`。

### 3.3 十合一合并阶段的跨模块深度优化（`MP_QoL_Pack/`）

在单 Mod 重写的基础上，合并整合包进一步消除了多 Mod 并存时的冗余与竞态：

1. **共享辐射范围计算引擎（`modules/range_display/RangeDisplay_Common.lua`）**
   - 合并原 `AWASE0530`（建造预览范围）与 `AWASE0728`（已建区域/奇观范围）重复的 `DistrictReplaces` 查询、建筑范围查询、格子计算和城邦加成扫描为单一共享缓存，大幅降低海克斯大乱斗后期海量 Modifier 场景的卡顿风险。
2. **事件驱动小地图面板协同（零空闲轮询）**
   - 在 `minimappanel.lua` 与 `AWASE0728_RANGE_DISPLAY2.lua` 之间建立 `MPPack_MinimapFlyoutOpened` / `MPPack_CloseMinimapFlyouts` 事件联动，彻底移除打开面板时每帧轮询 `GameCoreEventPublishComplete` 的开销。
3. **直连 RMA，解除跨 Mod UUID 耦合**
   - `GovernmentScreen_EPC.lua` 不再检测旧版 BRS UUID，直接调用整合包内置的 `ExposedMembers.RMA` 并传入 `Game.GetLocalPlayer()`；`RealModifierAnalysis.lua` 统一按 `playerID` 刷新玩家与地块缓存。
4. **严格 LoadOrder 与零运行时报错防线**
   - `MP_QoL_Pack.modinfo` 中所有 `<ImportFiles>` 严格先于 `<AddUserInterfaces>` 加载，零 `AddGameplayScripts`，`AffectsSavedGames=1` 确保联机房间强制全员同步同一整合包。
   - `qd_offerautomator.lua` 发送 `DealProposalAction.ACCEPTED` 前新增 `deal:Validate() == DealValidationResult.VALID` 校验，防止联机他方先交易导致发出无效成交包；补全 `dmt_yieldcalculator.lua` 与 `mappinpopup_dmt.lua` 事件索引空值保护；修复 `ModLens_CityOverlap.lua` 大小写变量拼写 Bug（`m_CurrentCursorPlotID`）并补全 `ModLens_CityOverlap.lua` / `ModLens_Resource.lua` 的 `OnShutdown` 反注册。
5. **统一防冲突快捷键与房间高级选项开关**
   - 统一为单一 `Config/MPPack_InputConfig.xml`（全部 7 个快捷键无冲突：`F8`、`D`、`H`、`J`、`Shift+A/D/S`）。
   - `Config/MPPack_LobbyConfig.sql` 在创建联机房间的高级设置中提供 **4 项独立开关**（均默认开启，房主可按需单独关闭）：
     - **可收获奢侈品资源**（`MPPACK_HARVEST_LUXURY`）
     - **可收获战略资源与文物**（`MPPACK_HARVEST_STRATEGIC`）
     - **可移除特殊地貌（泛滥平原、礁石）**（`MPPACK_REMOVE_FEATURES`）
     - **原版 Bug 修复（无争议 P0-P1 修复集）**（`MPPACK_VANILLA_BUGFIXES`）
6. **新增：联机房主一键跳水（`modules/mp_remap/`，v1.1）**
   - **纯 UI 架构（零 Gameplay 脚本、零数据库修改、零空闲轮询）**：
     - `InGameTopOptionsMenu_MPPack.lua`：增量 Hook 原版 Esc 菜单，仅在网络联机（非云端联机）中向**房主**解锁原版 `RestartButton` 为「一键跳水（重开新图）」，单机/热座/客机保持原版不变，无需覆盖 `InGameTopOptionsMenu.xml`。
     - `MPPack_RemapPanel.xml` / `.lua`：提供简洁确认弹窗（展示当前地图/游戏种子，留空自动生成全新 32 位随机种子或手动填入自定义种子，默认勾选“重开后保持暂停”）。采用两段式同步协议：房主写入新种子与一次性跨重开标记并调用 `Network.RestartGame()`；新局第 1 回合加载完成后清除标记并通过隐藏聊天协议 `.mppack_remap_snap` 通知客机自动调用 `Network.RequestSnapshot()` 拉取新图，无需退房重建。
     - `ChatPanel_MPPack.lua`：增量 Hook `ChatPanel`，自动屏蔽 `.mppack_` 内部信令消息的聊天显示与提示音。
7. **合并并修复：《海克斯大乱斗 V1.0.3》（`modules/haikesi/` + 根目录 `ArtDefs/` / `Platforms/` / `MP_QoL_Pack.dep`，v1.2）**
   - **根治开启 AI 海克斯时的连环重载（Desync）**：根据实测联机日志定位，原版 `Haikesi_GamePlay_Script.lua` 第 312 行 `for aiIDStr, aiRelic in pairs(param.AIChoices)` 在房主与客机端遍历顺序不同，导致第 10 回合批量创建的 18 个 `DynamicModifier` 自增 ID 全部跨端错位，进而在第 11～14 回合触发连环全量重载。已改为严格按 `aiID = 0..63` 升序遍历，并补充 `EnsureRelicModifierMap()` 懒加载保护。
   - **UI 安全与重载生命周期加固**：修复 `Haikesi_Panel.lua` 在 `Open()` 提前返回时未重置 `m_IsOpening` 及先查 `PlayerConfigurations` 再判 `PlayerTypes.NONE` 的顺序隐患；为 `Haikesi_Teleport.lua` 补充切回合/切换玩家自动退出传送模式、与其他 `WB_SELECT_PLOT` 选格模式互斥切换及 `OnShutdown` 清理；为 `Haikesi_Tracker_EntryButton.lua` 补充 `OnShutdown` 回收 LaunchBar 按钮防重影。
   - **美术与 DLC 条件完整迁移**：将 `ArtDefs/`、`Platforms/Windows/BLPs/UI/Icons.blp` 与绑定整合包 UUID 的 `MP_QoL_Pack.dep` 置于整合包根目录，并完整保留全部 7 项 DLC 兼容 `Criteria` 与 3 项房间模式配置（`NW_HAIKESI_MODE`、`NW_HAIKESI_AI_RELIC`、`NW_HAIKESI_COSPLAY_MODE`）。
8. **新增：跨平台性能优化模块（`modules/perf/`，v1.3）**
   - **加载期临时 SQL 外键索引**：`MPPack_Perf_CreateIndexes.sql`（`LoadOrder=-100000`）与 `MPPack_Perf_DropIndexes.sql`（`LoadOrder=100000000`）在内容更新事务前后建立并彻底删除 6 张核心表的 8 个非唯一外键索引，显著降低多 Mod 与海克斯大乱斗开局/读档耗时，最终表结构与行序与原版完全一致。
   - **存读档界面缓存（`LoadSaveMenu_Shared.lua`）**：缓存已安装 Mod 名称、依赖校验与排序结果，消除点选存档卡顿，修复缺 Mod 存档点“加载”报空参异常无响应的问题，默认静默日志且跨平台兼容。
   - **面板延迟悬浮提示（`UnitPanel_MPPack_Perf.lua`、`ProductionPanel_MPPack_Perf.lua`）**：纯增量 `ReplaceUIScript` Hook，将建造者/军事工程师改良失败原因及城市生产面板长文本 Tooltip 延迟至首次鼠标悬停时按需生成并缓存，消除中后期选工人与开城建卡顿；检测到 `Civ6 Performance` / `Civ6 Optimization Max` / `CQUI` / `和而不同` 时通过 `ActionCriteria` 自动让出。
9. **新增：原版无争议 P0-P1 Bug 修复集（`modules/bugfixes/`，v1.3）**
   - 通过建房开关 `MPPACK_VANILLA_BUGFIXES` 控制（默认开启），检测到 `BBG` 时自动让出全部玩法 SQL 与文本修改以避免冲突。
   - **P0 联机漏洞与核心规则修复**：修复卫城与外交区（支持跨城紧邻任意己方市中心）掠夺修复无限刷使者、日本电子厂（+4 文化）与机库/机场（+1 飞机槽）掠夺修复无限叠加、那烂陀反复宗主刷科技、法国间谍切城重复获赠晋升（自建 `ABILITY_CLASS` 一次性能力，同时兼容凯瑟琳城堡免费间谍且防占城继承）、战略空军不加成现代/原子能飞机、伊本·赫勒敦宜居度减半（2/4→4/8）、圣索菲亚给非宗教单位加次数、法西斯（-15%）与背刺紧急事件目标胜利（-50%）厌战度符号写反、德川家康 6 格特色区域旅游判定、远程「炮台」晋升失效。
   - **P1 规则、标签与 AI 拼写修复**：修复吉塔迦宗教单位免费上下船泄露、丹下健三、世界议会贸易政策 A 方向写反、高卢矿山旅游双算、保护区缺 `CityStrengthModifier=2`、棉花堡对跑马场/街头狂欢节无效、箭雨/劫掠误作用于区域、骑射缺马厩/兵工厂/军校经验、大将军 `CLASS_ALL_ERAS` 光环（武僧/尼杭/吸血鬼）、巴比伦 DLC 大艺术家/大作家巨作产出、堤坝掠夺回血及多项原版 AI 列表拼写错误。
   - **纯 UI 修复与双语文本修正**：`MPPack_CityBannerFix_UI.lua`（沿用原版 include 链，兼容蛮族部落与资料片，市民调配/砍树/改良变化即时刷新城市横幅）、`DiplomacyActionView_SecretSocietyRow.lua`（修复秘密结社外交泄露）、`ChooseArtifact_MPPack_Fix.lua`（跨时代文物红字提示）、`Espionage{Chooser,Overview,Popup}_MPPack_Fix.lua`（修复 5 级以上间谍显示为新兵）及中英文事实描述修正。
10. **新增：吸血鬼体验优化与灌溉清除泛滥平原（`modules/vampire_qol/`、`modules/harvestable/`、`modules/builder_charges/`，v1.3）**
    - **吸血鬼战力与状态可视化（纯 UI）**：`UnitFlagManager_BuilderCharges.lua` 在大地图旗帜上为 `UNIT_VAMPIRE` 常驻显示已吸收相邻死亡战力角标（含 `0`）并追加悬浮摘要（维护 `O(1)` 活跃吸血鬼注册表，支持濒死撤回首都防漏追踪）；`MPPack_VampireStatus.xml` / `.lua` 挂载至 `/InGame/UnitPanel` 根节点，选中己方吸血鬼时紧贴右下角显示「已吸收战力 / 剩余劳动力 / 帝国共享恢复进度」，并自动跟随全屏界面显隐。
    - **吸血鬼劳动力帝国共享恢复（确定性 Gameplay）**：解锁吸血鬼城堡（血色契约二阶）后自动激活（多源判定 + 持久锁存，0 劳绝不回退）。全帝国共享进度：每在未掠夺己方/无主吸血鬼城堡累计驻守 **10 回合**（标准速度，随游戏速度缩放；每回合最多 +1）或由吸血鬼累计击败 **5 个单位**，所有当前劳动力低于 3 点的吸血鬼同步恢复 **+1 劳动力**（单只封顶 3 点，城堡总数上限不变；采用 96 槽位单位级一次性永久能力 + 实效校验，零跨单位污染）。无秘密结社模式时自动跳过零报错。
    - **灌溉清除泛滥平原（含区域下）与科技树动态说明**：将沙漠/草原/平原泛滥平原清除前置科技提前至「灌溉（`TECH_IRRIGATION`）」（礁石保留「工程学」）。受 `EnableRemoveFeatures` 开关控制，建造者站在己方非堤坝、非泛滥依赖奇观（Fail-Closed 自动保护堤坝及替换区、大浴场、埃特曼安吉神庙与建造中奇观）的区域泛滥平原上时，在 `UnitPanel` 动作栏显示原版风格「清除区域下的泛滥平原」按钮，点击通过 `PlayerOperations.EXECUTE_SCRIPT` 联机同步清除并验证扣除 1 点劳动力与剩余移动力。3 项收获/移除建房开关各自独立在科技树/人文树动态追加中英文说明，关闭对应开关时完全不显示。
11. **新增：军事工程师批量自动铺设铁路（`modules/auto_railroad/`，v1.3）**
    - **100% 纯 UI 联机安全架构**（零 Gameplay 脚本、零数据库与配置写入、零空闲轮询）：解锁蒸汽动力后紧邻原版「铺设铁路」按钮展示（兼容 CQUI 兜底挂载至 `StandardActionsStack`）。
    - **两点选格与 A\* 最小移动力路线预览**：左键选起点 A → 悬停实时高亮最小移动力路线（综合地形、地貌、跨河与既有道路桥梁/铁路复用权重，O(1) 跨大陆剪枝，排除水域/山脉/迷雾/无通行权领土与他国市中心），并展示新铺格数、铁煤消耗与预计回合数 → 左键选终点 B 确认（右键回退/取消，ESC 安全退出且不误清原版移动范围高亮）。
    - **加固联机状态机与边界防护**：自动选择离工程师较近的未铺端开铺，自动跳过首尾已有铁路并在铺完最后一个未铺格时提前完工；沿途遇到已掠夺铁路优先免费执行 `REPAIR` 修复；采用串行异步状态机 + 4.0s 防抖动看门狗 + 延迟回包吸收，完整遵守 1UPT 堆叠规则（防与己方建造者/伟人强制换位、放行非交战外国宗教/空中/间谍单位），支持赶路绕障防震荡、登船/山脉隧道兼容与中途闭关动态重寻路；施工中途移动力不足自动 `SKIP_TURN` 免打扰、跨回合自动续铺；铺设完成或资源不足/受阻暂停后立即退出自动化回归原版待机提醒；手动移动/操作自动取消，支持多工程师并行管理。

---

## 四、安装、发布与使用注意事项

1. **切勿与旧版或原版《海克斯大乱斗》重复启用**：使用 `MP_QoL_Pack` v1.3 整合包时，请确保所有联机玩家**取消勾选或取消订阅原先的 10 个单独 Mod 以及原版《海克斯大乱斗》V1.0.3**，房间内**仅勾选「文明6 联机优化功能整合包（含海克斯大乱斗）」这一个 Mod** 即可；每次版本升级后需全员同步更新至同一版本。
2. **本地手动安装路径**：将 `MP_QoL_Pack` 文件夹完整复制到文明 6 本地 `Mods` 目录（macOS 常见路径为 `~/Library/Application Support/Sid Meier's Civilization VI/Mods/`，Windows 为 `Documents\My Games\Sid Meier's Civilization VI\Mods\`），保证所有联机玩家目录内容完全一致。
3. **macOS 发布到 Steam 创意工坊（`scripts/publish_steam.sh`）**：
   - 首次发布前请先用发布账号在浏览器确认 Steam 创意工坊法律协议：`https://steamcommunity.com/sharedfiles/workshoplegalagreement`。
   - **交互式直接发布并同步更新工坊介绍页**（默认更新 `PublishedFileID = 3863402268`，**默认不上传封面图**以保留工坊现有封面；加上 `--sync-metadata` 会同步用 `MP_QoL_Pack.modinfo` 的最新中文标题与简介更新工坊页面；若希望保留富文本 BBCode 排版，可在网页端直接粘贴 [WORKSHOP_DESCRIPTION.md](./WORKSHOP_DESCRIPTION.md)）：
     ```bash
     ./scripts/publish_steam.sh -u "你的Steam登录账号" --sync-metadata -m "v1.3: 新增批量自动铺铁路、吸血鬼体验优化、灌溉清区域下泛滥平原、原版P0-P1 Bug修复与性能优化"
     ```
   - **如需同时上传封面图**（`assets/workshop_preview.jpg` 或自定义图片）：
     ```bash
     ./scripts/publish_steam.sh -u "你的Steam登录账号" --with-preview -m "v1.3: 更新封面"
     ```
   - **仅校验文件与预览 VDF（不上传）**：
     ```bash
     ./scripts/publish_steam.sh --dry-run --sync-metadata
     ```
   - **不上传 Steam，仅生成离线分发 ZIP 并安装到本地文明 6 Mods 目录**：
     ```bash
     ./scripts/publish_steam.sh --skip-upload --package-zip --install-local
     ```
4. **Windows 发布到 Steam 创意工坊（`scripts/publish_steam.ps1` / `publish_steam.bat`）**：
   - 首次发布前请先用发布账号在浏览器确认 Steam 创意工坊法律协议：`https://steamcommunity.com/sharedfiles/workshoplegalagreement`。
   - **交互式直接发布**（默认更新 `PublishedFileID = 3863402268`，**默认不上传封面图**以保留工坊现有封面；若本机无 `steamcmd.exe` 会提示自动下载到 `steam_publish\steamcmd\`）：
     - 直接双击 `scripts\publish_steam.bat`，或在 PowerShell 中运行：
       ```powershell
       .\scripts\publish_steam.ps1 -SteamUser "你的Steam登录账号" -SyncMetadata -ChangeNote "v1.3: 新增批量自动铺铁路、吸血鬼体验优化、灌溉清区域下泛滥平原、原版P0-P1 Bug修复与性能优化"
       ```
   - **仅校验文件与预览 VDF（不上传）**：
     ```powershell
     .\scripts\publish_steam.ps1 -DryRun
     ```
   - **不上传 Steam，仅生成离线分发 ZIP 并安装到本地文明 6 Mods 目录**：
     ```powershell
     .\scripts\publish_steam.ps1 -SkipUpload -PackageZip -InstallLocal
     ```
   - **可选参数**：
     - `-PublishedFileId 0`：创建全新创意工坊条目（而非更新 `3863402268`）
     - `-WithPreview`：显式上传默认封面图 `assets\workshop_preview.jpg`（默认不上传，避免 SteamCMD `LegacyCloud` 报错）
     - `-PreviewFile "C:\path\to\cover.png"`：指定并上传自定义封面图（须为 PNG/JPG/GIF 且 `< 1 MB`）
     - `-NoPreview`：不上传封面图（现为默认行为，保留参数以兼容旧命令）
     - `-SyncMetadata`：更新已有条目时，同步用 `MP_QoL_Pack.modinfo` 的中文标题与简介覆盖创意工坊页面文案
     - `-Visibility 0|1|2`：设置可见性（`0` 公开、`1` 仅好友、`2` 隐藏）
