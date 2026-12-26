# 文明 6 联机优化 Mod 整合项目（Civ 6 Multiplayer QoL Pack）

本仓库用于管理《文明 6（Civilization VI）》多人联机优化整合包 **`MP_QoL_Pack`**（含《海克斯大乱斗》联机失步修复版、房主一键跳水及 10 个常用体验增强 Mod 的防 Desync/OOS 重写版本）及其 Windows 发布脚本。

---

## 目录结构

| 目录 / 文件 | 说明 |
| :--- | :--- |
| `MP_QoL_Pack/` | **整合包主体**：十一合一联机优化整合包（含海克斯大乱斗联机修复版 + 房主一键跳水，UUID `c8d4f2a1-9e3b-4c7d-a512-6f0e8b3c1d49`，`v1.2`，`AffectsSavedGames=1`） |
| `assets/workshop_preview.jpg` | Steam 创意工坊 16:9 封面预览图（`1280×720`，`< 1 MB`，发布脚本自动读取） |
| `scripts/publish_steam.ps1` | Windows Steam 创意工坊发布脚本（支持 `steamcmd` 自动检测/下载、`.modinfo` 完整性校验、离线 ZIP 打包与本地 Mods 目录安装） |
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
- [x] **阶段 3：十一合一整合包合并与跨模块深度加固（`MP_QoL_Pack/`）**
  - 合并 10 个优化后的 Mod、房主一键跳水与修复联机失步的《海克斯大乱斗》为统一整合包，分配全新唯一 UUID，完成共享缓存引擎、事件驱动小地图联动、统一防冲突快捷键及建房规则开关。
- [ ] **阶段 4：Steam 创意工坊正式发布与多人联机实测**
  - 已在 Steam 创意工坊创建条目（`PublishedFileID = 3863402268`），并补充了 Windows 一键发布脚本 `scripts/publish_steam.ps1` / `scripts/publish_steam.bat`。
  - **待办**：在 Windows 上确认 Steam 创意工坊法律协议后运行发布脚本更新条目（或使用 `-SkipUpload -PackageZip` 打包离线分发给联机队友），并在多人对局中实测验证长回合稳定性。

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
   - 新增 `Config/MPPack_LobbyConfig.sql`：在创建联机房间的高级设置中提供**可收获全资源与移除泛滥平原/礁石**开关（默认开启，房主可按需关闭）。
6. **新增：联机房主一键跳水（`modules/mp_remap/`，v1.1）**
   - **纯 UI 架构（零 Gameplay 脚本、零数据库修改、零空闲轮询）**：
     - `InGameTopOptionsMenu_MPPack.lua`：增量 Hook 原版 Esc 菜单，仅在网络联机（非云端联机）中向**房主**解锁原版 `RestartButton` 为「一键跳水（重开新图）」，单机/热座/客机保持原版不变，无需覆盖 `InGameTopOptionsMenu.xml`。
     - `MPPack_RemapPanel.xml` / `.lua`：提供简洁确认弹窗（展示当前地图/游戏种子，留空自动生成全新 32 位随机种子或手动填入自定义种子，默认勾选“重开后保持暂停”）。采用两段式同步协议：房主写入新种子与一次性跨重开标记并调用 `Network.RestartGame()`；新局第 1 回合加载完成后清除标记并通过隐藏聊天协议 `.mppack_remap_snap` 通知客机自动调用 `Network.RequestSnapshot()` 拉取新图，无需退房重建。
     - `ChatPanel_MPPack.lua`：增量 Hook `ChatPanel`，自动屏蔽 `.mppack_` 内部信令消息的聊天显示与提示音。
7. **合并并修复：《海克斯大乱斗 V1.0.3》（`modules/haikesi/` + 根目录 `ArtDefs/` / `Platforms/` / `MP_QoL_Pack.dep`，v1.2）**
   - **根治开启 AI 海克斯时的连环重载（Desync）**：根据实测联机日志定位，原版 `Haikesi_GamePlay_Script.lua` 第 312 行 `for aiIDStr, aiRelic in pairs(param.AIChoices)` 在房主与客机端遍历顺序不同，导致第 10 回合批量创建的 18 个 `DynamicModifier` 自增 ID 全部跨端错位，进而在第 11～14 回合触发连环全量重载。已改为严格按 `aiID = 0..63` 升序遍历，并补充 `EnsureRelicModifierMap()` 懒加载保护。
   - **UI 安全与重载生命周期加固**：修复 `Haikesi_Panel.lua` 在 `Open()` 提前返回时未重置 `m_IsOpening` 及先查 `PlayerConfigurations` 再判 `PlayerTypes.NONE` 的顺序隐患；为 `Haikesi_Teleport.lua` 补充切回合/切换玩家自动退出传送模式与 `OnShutdown` 清理；为 `Haikesi_Tracker_EntryButton.lua` 补充 `OnShutdown` 回收 LaunchBar 按钮防重影。
   - **美术与 DLC 条件完整迁移**：将 `ArtDefs/`、`Platforms/Windows/BLPs/UI/Icons.blp` 与绑定整合包 UUID 的 `MP_QoL_Pack.dep` 置于整合包根目录，并完整保留全部 7 项 DLC 兼容 `Criteria` 与 3 项房间模式配置（`NW_HAIKESI_MODE`、`NW_HAIKESI_AI_RELIC`、`NW_HAIKESI_COSPLAY_MODE`）。

---

## 四、安装、发布与使用注意事项

1. **切勿与旧版或原版《海克斯大乱斗》重复启用**：使用 `MP_QoL_Pack` v1.2 整合包时，请确保所有联机玩家**取消勾选或取消订阅原先的 10 个单独 Mod 以及原版《海克斯大乱斗》V1.0.3**，房间内**仅勾选「文明6 联机优化功能整合包（含海克斯大乱斗）」这一个 Mod** 即可。
2. **本地手动安装路径**：将 `MP_QoL_Pack` 文件夹完整复制到文明 6 本地 `Mods` 目录（macOS 常见路径为 `~/Library/Application Support/Sid Meier's Civilization VI/Mods/`，Windows 为 `Documents\My Games\Sid Meier's Civilization VI\Mods\`），保证所有联机玩家目录内容完全一致。
3. **macOS 发布到 Steam 创意工坊（`scripts/publish_steam.sh`）**：
   - 首次发布前请先用发布账号在浏览器确认 Steam 创意工坊法律协议：`https://steamcommunity.com/sharedfiles/workshoplegalagreement`。
   - **交互式直接发布**（默认更新 `PublishedFileID = 3863402268`，**默认不上传封面图**以保留工坊现有封面，自动探测 `/opt/homebrew/bin/steamcmd` 或引导安装）：
     ```bash
     ./scripts/publish_steam.sh -u "你的Steam登录账号" -m "v1.2: 修复海克斯文本与逻辑 Bug"
     ```
   - **如需同时上传封面图**（`assets/workshop_preview.jpg` 或自定义图片）：
     ```bash
     ./scripts/publish_steam.sh -u "你的Steam登录账号" --with-preview -m "v1.2: 更新封面"
     ```
   - **仅校验文件与预览 VDF（不上传）**：
     ```bash
     ./scripts/publish_steam.sh --dry-run
     ```
   - **不上传 Steam，仅生成离线分发 ZIP 并安装到本地文明 6 Mods 目录**：
     ```bash
     ./scripts/publish_steam.sh --skip-upload --package-zip --install-local
     ```
4. **Windows 发布到 Steam 创意工坊（`scripts/publish_steam.ps1` / `publish_steam.bat`）**：
   - 首次发布前请先用发布账号在浏览器确认 Steam 创意工坊法律协议：`https://steamcommunity.com/sharedfiles/workshoplegalagreement`。
   - **交互式直接发布**（默认更新 `PublishedFileID = 3863402268`，若本机无 `steamcmd.exe` 会提示自动下载到 `steam_publish\steamcmd\`）：
     - 直接双击 `scripts\publish_steam.bat`，或在 PowerShell 中运行：
       ```powershell
       .\scripts\publish_steam.ps1 -SteamUser "你的Steam登录账号" -ChangeNote "v1.2: 合并海克斯大乱斗并修复AI海克斯联机重载"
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
     - `-PreviewFile "C:\path\to\cover.png"`：覆盖默认封面图（默认自动使用 `assets\workshop_preview.jpg`，须为 PNG/JPG/GIF 且 `< 1 MB`）
     - `-NoPreview`：跳过封面图上传（保留创意工坊现有封面；若遇 `LegacyCloud` 报错可使用此开关，再在网页端手动上传 `assets\workshop_preview.jpg`）
     - `-SyncMetadata`：更新已有条目时，同步用 `MP_QoL_Pack.modinfo` 的中文标题与简介覆盖创意工坊页面文案
     - `-Visibility 0|1|2`：设置可见性（`0` 公开、`1` 仅好友、`2` 隐藏）
