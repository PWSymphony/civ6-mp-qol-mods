# 修改日志（CHANGELOG）

记录规则见 [AGENTS.md](./AGENTS.md) 第 2 节。新记录追加在最上方。

---

## 2027-01-02 17:42 — 全面代码审查与日志诊断缺陷修复（API 纠错、吸血鬼城堡硬上限、海克斯与体验模块加固）

- **修改内容**：
  - **批量自动铺铁路（`modules/auto_railroad/`）**：
    - `MPPack_AutoRailroad.lua`：修复被掠夺铁路误调 `UNITOPERATION_REPAIR`（修复改良设施）的问题，改为调用 `GameInfo.UnitOperations["UNITOPERATION_REPAIR_ROUTE"].Hash`（`UNITOPERATION_REPAIR_ROUTE`），满移动力无法修复时回退尝试重建铁路；`IsPlotBlockedByUnit` 补充 `not other:IsDead()` 校验；预览消耗改读 `resourceBuildCount`（免费修复的被掠夺铁路不再重复计入铁/煤消耗）。
    - `MPPack_AutoRailroad_Pathfinder.lua`：修正 `pPlot.GetAreaId` 拼写为 `pPlot.GetAreaID`（保留回退）；`EstimatePathStats` 区分付费新建与免费修复并输出 `resourceBuildCount`。
  - **吸血鬼体验优化与城堡硬上限（`modules/vampire_qol/`、`modules/builder_charges/`、`Text/MPPack_Text.xml`）**：
    - `UnitFlagManager_BuilderCharges.lua` & `MPPack_VampireStatus.lua`：吸收战力统计补齐蛮族击杀属性 `COMBAT_STRENGTH_FOR_VAMPIRISM_BARB`（按原版上限 `+10` 封顶累加），修复前期吸满蛮族战力仍显示 `0` 的问题；`UnitFlag.UpdateName` 将不存在的 `FlagButton` 修正为 `UnitIcon`，使吸血鬼大地图旗帜悬浮摘要正常渲染。
    - `MPPack_Vampire_Charges.sql` & `MPPack_Vampire_Charges_GP.lua`：在机制上新增**吸血鬼城堡总数硬上限**——动态扫描并按血色契约各阶晋升累加 `PROP_MPPACK_VAMP_CASTLE_CAP`（二/三/四阶对应 2/3/4 座，并配合单调锁存属性 `PROP_MPPACK_VAMP_CASTLE_CAP_LATCHED` 兼容旧存档拆堡解锁），新增可逆非永久单位能力 `ABILITY_MPPACK_VAMP_CASTLE_CAP_LOCK`（`Amount=-100`，`RunOnce=0`，`Permanent=0`）；实时监听 `ImprovementAddedToMap` / `ImprovementRemovedFromMap` / `UnitAddedToMap` / `GovernorPromoted` 及回合开始，已建城堡达上限时立即锁定全员建造次数为 `0`（拆除城堡或升阶时即时解锁），同时将劳动力恢复上限收敛至 `min(3, max(0, castleCap - ownedCastles))`；清理 GP 侧无效的 UI-only `GetGovernorList()` 死代码并修正 SQL 注释（32→96 槽位）。
    - `MPPack_VampireStatus.lua` & `Text/MPPack_Text.xml`：新增 `LOC_MPPACK_VAMP_PANEL_PROGRESS_CAP`，城堡达上限时清晰提示「城堡数量已达上限（N/M）· 暂停恢复」并监听改良增删即时刷新。
  - **海克斯大乱斗（`modules/haikesi/`）**：
    - `Haikesi_GamePlay_Script.lua`：修复 `DUALWIELDRUNE`（迦太基 U 型港）无参调用 `GiveFreeTokenToPlayer()` 导致 0 使者且烧掉标记的问题，改为 `pInf:ChangeTokensToGive(1)` 并先验方法再写标记；`MAYABUPGRADERUNE` 拆出至 `GameEvents.CityBuilt`（仅新建城赠建造者，彻底消除读档重复触发）；服务端 `HaikesiSelectRelic` 封堵 `DICEMANIACRUNE` 超限舍弃白嫖附赠卡漏洞；`NW_Haikesi_Teleport` 补全服务端移动力、己方市中心起终点、海陆域及 1UPT `FormationClass` 校验；邻格生成单位搜索半径由 `1` 放宽至 `2`。
    - `Haikesi_Teleport.lua` / `.xml`：修复海军单位（`DOMAIN_SEA`）要求市中心 `IsWater()` 导致永远无法传送的缺陷，改为 `IsCoastalLand()`；补齐旧存档 `PROP_NW_HAIKESI_RELICS` 回退；`g_HaikesiTeleportLens` 改为 `local`；按钮容器默认 `Hidden="1"`。
    - `Haikesi_Discard_Panel.xml` / `.lua`：移除静态 `<Label ID="DiscardTitle">` 上的带参 `String="LOC_HAIKESI_DISCARD_TITLE"`，彻底消除 `Localization.log` 每次进局的 `Missing argument 1` 报错；UI 侧同步锁定携带附赠卡的 `DICEMANIACRUNE` 本体。
    - `Haikesi_Panel.lua` / `Haikesi_Tracker_EntryButton.lua` / `Haikesi_Tracker_Panel.lua` / `Haikesi_Ability_Panel.*` / `Haikesi_Tribute_Panel.*`：补齐 3 处旧存档回退；修复联机 `OnInit` 时 `LocalPlayer == -1` 永久丢失入口按钮的问题；`Ability`/`Tribute` 面板补 `Hidden="1"` 并监听 `Haikesi_DiscardConfirmed` 清理失效 `m_PendingChoices`；`Tracker` 面板在 `OnShutdown` 重置全部 `InstanceManager` 并监听 `LocalPlayerChanged`；`Haikesi_Panel` 日志打印转义 `%` 并按 `HAIKESI_DEBUG_PREREQS` 控制调试输出。
  - **快捷交易、滤镜、地图钉、报告与扩展政策卡、范围与区域图标（`modules/qd/`, `more_lenses/`, `dmt/`, `brs/`, `epc/`, `range_display/`, `district_icons/`）**：
    - `qd_dealpopup.lua` / `diplomacyactionview_qd.lua` / `qd_offerautomator.lua` / `qd_popuptab_{sale,purchase,exchange}.lua` / `qd_utils.lua`：修复回合倒计时结束静默关闭 Quick Deals 后 `m_QDPopupShowing` 卡死吞掉后续原版交易界面的问题；补注册 `diplomacyactionview_qd.lua` 的 `ContextPtr:SetShutdown`；为 `INSPECT`/`EQUALIZE` 增加异常响应回退与最大步数上限防死循环，成交失败/超时回传 `bSuccess=false` 避免误删报价与误播音效；修复空输入框 `tonumber("")` 崩溃、汇率除零与 `LocalPlayer == -1` 跳过 `CreatePanels()` 问题；`CloseAllDiplomacySessions` 改遍历全体存活主要文明。
    - `ModLens_CityOverlap.lua` / `ModLens_Resource.lua` / `ModLens_{Builder,Archaeologist,Scout}.lua` / `minimappanel.lua`：修正局部表声明在 `OnLoadScreenClose` 之后的 Lua 词法作用域问题并移除未定义的 `OnInputHandler`；修复 `OnUnitCaptured` 未定义 `playerID`/`unitID` 错误；为全部子滤镜补齐 `Shutdown` 并在 `minimappanel.lua:OnShutdown` 统一反注册 11 个事件，`ModLens_Resource` 增加 `LocalPlayerChanged` 清理。
    - `dmt_modifierrequirementchecker.lua` / `dmt_modifiercalculator.lua` / `dmt_yieldcalculator.lua`：修复 `religion ~= -1` 拼写错误为 `religionId ~= -1`、补全 DB 查表与 `PlayersVisibility` 判空、重置切玩家残留的 `m_NoSpecialtyDistrictNearCity`。
    - `BRSPage_Units.lua` / `reportscreen.lua` / `RealModifierAnalysis.lua` / `GovernmentScreen_EPC.lua`：消除 `Events.UnitUpgraded` 匿名闭包泄漏；为 `TradeRouteRemovedFromMap` / `GovernorAssigned` / `GovernorPromoted` 增加判空与资料片守卫；EPC 隐藏效果容器时清空复用卡片的残留文本与提示。
    - `AWASE0530_RANGE_DISPLAY.lua` / `AWASE0728_RANGE_DISPLAY2.lua` / `AWASE0912_SHOWDISTRICTICONS.lua` / `RangeDisplay_Common.lua`：将 `SetInitHandler`/`SetShutdown` 提前至顶层注册；`SHOWDISTRICTICONS` 的 `OnGameCorePublishComplete` 改为单次刷新即卸载，消除常驻每帧回调；挂载路径优先 `/InGame/MinimapPanel/OptionsStack`；`RangeDisplay_Common` 检查 `GetModifierActive` 并防地图东西接缝尺寸跳变。
  - **性能、联机跳水、原版 Bug 修复、安全俘获、资源收获与美术依赖（`modules/perf/`, `mp_remap/`, `bugfixes/`, `safe_capture/`, `harvestable/`, `MP_QoL_Pack.dep`, `.modinfo`）**：
    - `UnitPanel_MPPack_Perf.lua`：移除恒为 false 的 `if BASE_OnShutdown ~= nil` 包装，使 `LocalPlayerChanged`、`MPPack_AutoRailroad_Ready` 与 `OnShutdown` 真正生效。
    - `MPPack_RemapPanel.lua`：启动即清零 `MPPACK_HOST_REMAP_PENDING` 并跳过已保存存档，避免 `AutoSave_0001` 残留标记误触发快照重载；取消他人暂停时改为 `Network.BroadcastPlayerInfo(pausePlayerID)`。
    - `MPPack_SafeCivilianCapture_GP.lua`：`CanEnterOwnerTerritory` 补充 Gameplay 可用的 `pDiplo:HasAllied(plotOwnerID)` 判定。
    - `MPPack_Harvest_Luxury.sql`：使用关联子查询确保多改良奢侈品（如琥珀）的 `ImprovementType` 与 `PrereqTech` 来自同一行。
    - `MPPack_Bugfixes_XP1.sql`：`AiFavoredItems` 更新改为 `UPDATE OR IGNORE` + `DELETE` 避免与其他 Mod 主键冲突；移除无效的 `EspionageChooser_MPPack_Fix.lua` 及其 `.modinfo` 注册；`ChooseArtifact_MPPack_Fix.lua` 清空提示提前至 `MPPack_BaseOnOpen` 之前；`MPPack_CityBannerFix_UI.lua` 补挂 `Events.ImprovementChanged`。
    - `MP_QoL_Pack.dep`：清理 9 个不存在的 `.blp` 引用（彻底消除 `ArtDef.log` 全部警告）、7 个不存在的 `.artdef` 引用及 2 处重复 `SystemDependencies`。
- **修改原因**：依据 `code-review-skill` 对 `main` 分支执行全仓库代码审查与最新游戏日志诊断，集中修复 6 项严重 API/功能缺陷、15 项重要边界与生命周期问题及多项日志报错/警告。
- **联机影响**：有（涉及 `MPPack_Vampire_Charges`、`Haikesi_GamePlay_Script`、`MPPack_SafeCivilianCapture_GP`、`MPPack_Harvest_Luxury`、`MPPack_Bugfixes_XP1` 等 Gameplay 脚本与数据库调整，全部严格遵守确定性锁步规范，无新增 OOS 风险；联机需全员同步更新同一版本）。
- **分支 / 提交**：`fix/code-review-issues`

## 2027-01-02 12:55 — 修复城市横幅 include 链加载蛮族部落横幅脚本报错、Gameplay 脚本 `GetUnitType()` 为 nil 报错

- **修改内容**：
  - `modules/bugfixes/ui/CityBannerManager_MPPack_Fix.lua` 重命名为 `MPPack_CityBannerFix_UI.lua`（避免文件名带 `CityBannerManager_` 前缀，被原版 `include("CityBannerManager_", true)` 二次嵌套加载），并把手工回退链恢复为 `include("CityBannerManager")`，由原版末尾的前缀 include 按正确顺序加载蛮族部落等附加脚本；同步更新 `.modinfo`（3 处）与 README 文件名。
  - 旧回退链会在基础脚本尚未加载时直接 `include("CityBannerManager_BarbarianClansMode.lua")`，该文件第 10 行访问 `CityBanner.Initialize`（此时为 nil），每次进局在 `Lua.log` 报 `attempt to index a nil value`（蛮族部落营地横幅逻辑加载顺序被破坏，疑与“清除/掠夺营地后横幅残留、无法交互”有关，需实机验证）。
  - `modules/harvestable/MPPack_ClearDistrictFloodplains_UI.lua`：`Events.PlotOwnershipChanged` 在当前游戏版本中为 nil，导致 `Initialize()` 在第 347 行中断（后续 `LocalPlayerTurnBegin` / `LocalPlayerChanged` 等事件未注册、首次 `Refresh()` 未执行），`OnShutdown` 第 373 行同样报错；改为判空后注册/反注册，缺失时回退到 `CityTileOwnershipChanged`。
  - `modules/vampire_qol/MPPack_Vampire_Charges_GP.lua`：新增 `GetUnitTypeIndex()`（优先 `GetType()`，回退 `GetUnitType()`），替换 `GetSortedVampires()` 与 `OnUnitKilledInCombat()` 中的 `pUnit:GetUnitType()`。
  - `modules/harvestable/MPPack_ClearDistrictFloodplains_GP.lua`：清除洪泛平原请求处理中同样改为先用 `GetType()`（同类潜在错误）。
- **修改原因**：最新对局 `Lua.log` 中 `MPPack_Vampire_Charges_GP.lua:140` 报错 839 次、`:297` 报错 91 次（`function expected instead of nil`）。Gameplay 上下文的 Unit 没有 `GetUnitType()`，导致吸血鬼充能恢复功能（城堡驻守 / 击杀计数）完全失效；洪泛平原 GP 脚本存在同样的调用隐患。
- **联机影响**：有（修改 Gameplay 脚本，`AffectsSavedGames` 行为不变；仅把失败的查询改为正确 API，逻辑确定性不变）。联机需全员更新同一版本。
- **分支 / 提交**：`main`

## 2027-01-02 10:50 — 统一 Mod 标题、补充致谢并写入 AGENTS.md 说明维护规范

- **修改内容**：
  - `MP_QoL_Pack/MP_QoL_Pack.modinfo` 与 `MP_QoL_Pack/Text/MPPack_Text.xml`：中文标题 `LOC_MPPACK_NAME` 统一改为 `文明6 联机优化功能整合包`（保留配色标签），同步更新 `LOC_MPPACK_DESCRIPTION` 中文说明为精简版并追加原 Mod 作者致谢。
  - `WORKSHOP_DESCRIPTION.md`：在 `bbcode` 说明末尾新增 `[h2]致谢[/h2]` 段落（千川白浪、Infixo、Aristos、wltk、DeepLogic、JamieNyanchi、astog、Awase、TC、Greg Miller）。
  - `AGENTS.md`：在第 3 节新增 Mod 说明同步与编写规范（要求每次功能变更同步更新说明、统一标题、精简描述、开头加「针对联机优化」、不写快捷键/Git 仓库/联机风险/使用规则、保留致谢及发布脚本默认约定），并同步纳入第 4 节提交前审核清单。
- **修改原因**：统一游戏内与创意工坊标题和精简描述、补齐原作者致谢，并将后续同步维护 Mod 说明的规则持久化到 `AGENTS.md`。
- **联机影响**：无（仅本地化显示文案、工坊说明与开发规范更新，不涉及玩法逻辑或数据库结构）。
- **分支 / 提交**：`main`

## 2027-01-02 10:48 — 同步更新 Windows 与 macOS Steam 发布脚本（保留窗口反馈、默认更新说明、默认不传图）

- **修改内容**：
  - `scripts/publish_steam.ps1` 与 `scripts/publish_steam.bat`：
    - 统一包装 `try/catch/finally` 退出反馈，发布成功打印 `[成功]`、任何异常或 SteamCMD 非零退出均明确打印 `发布失败` 与 `[失败]` 字样及退出码；
    - 运行结束后默认等待按键（`Read-Host` / `pause`），不再默认自动关闭窗口；从 `.bat` 启动时通过 `PUBLISH_STEAM_FROM_BAT=1` 避免双重暂停，另提供 `-NoPause` 供自动化调用；
    - 默认不上传封面图，默认开启标题与说明同步（保留 `-SyncMetadata` 兼容，新增 `-NoSyncMetadata` 可跳过）；
    - 默认读取 `WORKSHOP_DESCRIPTION.md` 的 `bbcode` 代码块作为创意工坊说明（文件缺失时回退至 `modinfo`）。
  - `scripts/publish_steam.sh`：
    - 同步改为默认 `SYNC_METADATA=1`（新增 `--no-sync-metadata`）、默认不上传封面图、默认读取 `WORKSHOP_DESCRIPTION.md` 的 `bbcode` 代码块作为说明；
    - 统一成功/失败反馈格式，所有失败路径明确保留「失败」字样。
  - `WORKSHOP_DESCRIPTION.md`：更新顶部脚本同步说明。
- **修改原因**：Windows 发布脚本此前运行结束后自动关窗且失败提示不醒目，同时两个脚本默认均未同步精简后的 `WORKSHOP_DESCRIPTION.md` 说明。
- **联机影响**：无（仅发布工具脚本与文档更新）。
- **分支 / 提交**：`main`

## 2027-01-02 10:42 — 精简 Steam 创意工坊介绍页文案

- **修改内容**：
  - `WORKSHOP_DESCRIPTION.md`：大幅精简 BBCode 介绍页文案，开头改为简洁的「针对联机优化」说明，仅保留各功能实现效果摘要；移除快捷键说明、Git 仓库链接、联机风险表述与使用规则提示，避免超出工坊字数上限。
- **修改原因**：原介绍页过于冗长且接近/超出 Steam 创意工坊字数上限，按玩家阅读需求精简。
- **联机影响**：无（仅文档文案更新）。
- **分支 / 提交**：`main`

## 2027-01-02 10:36 — 更新 Steam 创意工坊主页面介绍与整合包中英文简介

- **修改内容**：
  - `WORKSHOP_DESCRIPTION.md`：重写并大幅补全 Steam 创意工坊主页面 BBCode 介绍文案——新增海克斯数量上限/超限舍弃与效果消除/AI 同步舍弃、18 个新增海克斯、编队安全俘获建造者/开拓者的完整说明，并详述原版 Bug 修复集（漏洞修复、规则数值/战斗判定/伟人奇观城邦修正、AI 列表修正、界面与文本修复）与跨平台性能优化（加载期临时索引、存读档缓存、工人/生产面板延迟提示）的改动内容、实现逻辑与实际体验变化；全面移除 `P0`/`P1`/`P2` 内部术语分级标签。
  - `MP_QoL_Pack/MP_QoL_Pack.modinfo` 与 `MP_QoL_Pack/Text/MPPack_Text.xml`：同步更新中英文 `LOC_MPPACK_TEASER`、`LOC_MPPACK_DESCRIPTION` 与建房选项 `LOC_MPPACK_VANILLA_BUGFIXES_NAME`/`_DESC`（移除 `P0-P1` 标注），确保命令行 `--sync-metadata` / `-SyncMetadata` 与游戏内 Mod 列表显示与工坊主页面一致。
- **修改原因**：将近期新增功能以及此前遗漏详述的 Bug 修复与性能优化内容完整补充至 Mod 介绍页面，按通俗直白的玩家向风格说明改了什么、加入了什么逻辑、带来了什么变化。
- **联机影响**：无（仅文档与本地化显示文案更新，不改变任何玩法逻辑或数据库结构）。
- **分支 / 提交**：`main`

## 2027-01-02 10:18 — 新增海克斯数量上限（建房可选、默认 10）、超限舍弃与效果消除及 AI 同步舍弃

- **修改内容**：
  - **建房配置与双语文本**：
    - `MP_QoL_Pack/modules/haikesi/Data/Haikesi_Config_FE.sql` 与新增 `Haikesi_Cap_Text.xml`：新增高级选项 `NW_HAIKESI_MAX_RELICS`（`无上限(0) / 3 / 5 / 6 / 8 / 10(默认) / 12 / 15 / 20`），旧存档参数缺失（`nil`）时自动兼容为无上限（`0`）。
  - **SQL 自动门控层（`Haikesi_Cap_Gate.sql`，`LoadOrder=16810`）**：
    - 注册首都地块属性门控动态修饰符 `MODIFIER_NW_HAIKESI_CAP_GATE`（`COLLECTION_PLAYER_CAPITAL_CITY` + `EFFECT_ATTACH_MODIFIER` + `REQUIREMENT_PLOT_PROPERTY_MATCHES`），经实机验证可当回合即时开启/消除持续性产出、战力、电力及玩家级文化/商路/影响力/政策槽等效果。
    - 自动分类全部海克斯（含基础、DLC、AI 与 18 个新增扩展海克斯）、全部可模仿文明/领袖 `TraitModifiers`（`MIMICRUNE`）与全部进贡城邦宗主国效果（`TRIBUTERUNE`）：一次性即时收益（金币/信仰/单位/人口/使者/总督点/科技/市政）不门控、舍弃保留；Player 级伟人点数自动生成负值对冲修饰符（`COUNTER`）；持续效果全部纳入 `CAP_GATE`，其中所有 `IsRepeatable=1` 持续海克斯生成 20 层阈值门控（`S1..S20`）支持精准单层舍弃。
    - 修复 `SUNDICHORDRUNE`（去掉 `Permanent=1`）、`COMPENSATIONRUNE`（拆分一次性领金与持续 `-3%` 金）、`HASTYSCRIBBLERUNE`/`SINGULARITYAIRUNE`（送伟人标为一次性）；将 7 个事件触发/利息类海克斯（U 型港使者、船坞赠船、卫城赠兵、大科赠科技、伟人赠市政、玛雅布 6 格赠工人、利滚利 4% 利息）移至确定性 Gameplay Lua 监听，杜绝迁都重复刷奖且实现舍弃即停。
  - **Gameplay 逻辑（`Haikesi_GamePlay_Script.lua`）**：
    - 升级槽位持久化（压缩重排并显式清尾、每槽位绑定 `PROP_NW_HAIKESI_RELIC_META_<i>`、独立待选计数器 `PROP_NW_HAIKESI_PENDING_MIMIC`/`PENDING_TRIBUTE`）。
    - 实现单次原子 `HaikesiSelectRelic`（同时校验并处理旧卡舍弃与刚拿新卡舍弃；舍弃刚拿的新卡不触发效果；舍弃旧卡立即消除持续效果并严格按 `IsRepeatable=0` 写入 `PROP_NW_HAIKESI_LOCKED_*` 禁止再刷；舍弃「手快全拿」恢复刷新并保留全队永久锁；服务端 `NW_Haikesi_Teleport` 补全持卡校验）。
    - 实现首都地块属性全生命周期同步（监听 `CityAddedToMap` / `CityConquered` / `CapitalCityChanged` / `CityProjectCompleted` / `PlayerTurnStarted`，解决 Turn 1 坐城前无首都及迁都/被占防串玩家污染）。
    - 实现 AI 确定性超限舍弃（严格按 `aiID=0..63` 升序：优先舍弃纯一次性已兑现卡 → 早期赠建筑卡 → 混合卡 → 最早核心卡，并写入 `LOCKED` 防循环刷金刷兵）。
  - **UI 交互（新增 `Haikesi_Discard_Panel.xml/.lua`，更新 `Haikesi_Panel`、`Haikesi_Tracker_Panel`、`Haikesi_Tracker_EntryButton`、`Haikesi_Teleport`）**：
    - 选牌面板顶部展示当前槽位进度（`X / Y`）与满槽提示；超限时先弹出舍弃面板，支持勾选旧卡（含具体模仿能力/城邦名）或本轮新卡凑满舍弃数后原子提交，支持返回重选新卡与 ESC 挂起恢复，提交后仅对最终保留的 `MIMICRUNE`/`TRIBUTERUNE` 弹出后续能力/城邦窗；追踪面板显示全员（含 AI）`X / Y` 进度与按槽位绑定的能力/城邦提示。
  - 更新 `MP_QoL_Pack/MP_QoL_Pack.modinfo` 注册全部新增文件。
- **修改原因**：满足建房可选海克斯数量上限（默认 10）、超限舍弃并消除持续效果保留既有影响、以及 AI 同步舍弃的玩法需求。
- **联机影响**：有（涉及建房参数、Gameplay 数据库门控与服务端脚本；严格遵循联机锁步红线，零 `Game.GetLocalPlayer()`、零 UI 随机流污染、AI 按 `0..63` 升序确定性执行、选牌与舍弃单次原子 `EXECUTE_SCRIPT` 提交；联机需全员更新）。
- **分支 / 提交**：`feat/haikesi-cap-and-discard`

## 2027-01-02 10:02 — 新增 18 个海克斯补全区域相邻与产出系列

- **修改内容**：
  - 新增 `MP_QoL_Pack/modules/haikesi/Data/Haikesi_Extended_Relics.sql`（`LoadOrder=16809`）与 `MP_QoL_Pack/modules/haikesi/Text/Haikesi_Extended_Text.xml`（中英双语），复用 `Icons.blp` 内 18 个闲置棱彩图标补齐 6 大系列：
    - **全地形相邻加成（4）**：万商云集（商业中心全地形 +1 金）、四海通衢（港口全地形 +1 金）、蒸汽之心（工业区全地形次级 +0.5 锤，`TilesRequired=2`）、缪斯的低语（剧院广场全地形 +1 文）。
    - **相邻加成翻倍（4）**：点金圣手（商业中心）、海权霸主（港口）、双倍涡轮（工业区）、文艺复兴（剧院广场），均采用 `MODIFIER_NW_PLAYER_DISTRICTS_ADJUST_YIELD_BASED_ON_ADJACENCY_BONUS` 防止跨玩家泄露。
    - **相邻加成跨产出镜像（4）**：资本驱动（商业金→锤）、造船工业（港口金→锤）、文化输出（剧院文→金）、产学研一体（学院科→锤）。
    - **区域+建筑固定产出（3，可重复）**：虔诚圣殿（圣地+2/神社+1 信）、百老汇（剧院+2/古罗马剧场+1 文）、钢铁要塞（军营+2/兵营与马厩+1 锤）。
    - **属性叠属性 +5%（2，可重复）**：黄金（+5% 金）、信仰（+5% 信）。
    - **击杀转化 100% 战力（1）**：圣战狂热（击杀敌军获战斗力 100% 信仰）。
  - 更新 `MP_QoL_Pack/MP_QoL_Pack.modinfo` 注册上述新文件。
- **修改原因**：补齐商业中心、港口、工业区、剧院广场、圣地、军营在相邻加成、固定产出、属性叠属性与击杀转化系列中的海克斯缺口。
- **联机影响**：有（新增海克斯玩法数据库条目与文本，100% 确定性纯 SQL，零联机失步风险；联机需全员更新）。
- **分支 / 提交**：`feat/haikesi-new-relics`

## 2027-01-02 09:50 — 新增编队安全俘获建造者/开拓者（默认常驻开启）

- **修改内容**：
  - 新增 `MP_QoL_Pack/modules/safe_capture/MPPack_SafeCivilianCapture.sql`：注册单体作用域动态修饰符（`COLLECTION_OWNER` + `EFFECT_ADJUST_UNIT_BUILD_CHARGES`）与 10 档二进制权重一次性永久 `UnitAbilities`（`+1/+2/+4/+8/+16` 与 `-1/-2/-4/-8/-16`），支持对俘获重放置的建造者（含 `UnitReplaces`）在 `[-31, +31]` 范围内精确双向校准剩余劳动力。
  - 新增 `MP_QoL_Pack/modules/safe_capture/MPPack_SafeCivilianCapture_GP.lua`：纯确定性 Gameplay 脚本，加载期立即注册事件并按 `0..63` 升序建立建造者/开拓者快照；基于实机验证的 `UnitRemovedFromMap → UnitKilledInCombat` 事件序列，当军事单位携带平民/支援编队或同格叠放其他友军单位进攻并踩上敌方/蛮族建造者或开拓者格导致原版 1UPT 碰撞清除时，自动将其俘获归进攻方并按固定 `0..5` 方向 BFS 螺旋搜格（1～5 环优先陆地，精准识别毛利/挪威与登船/制图科技，排除敌方防卫区域/空军等任意外方单位/蛮族营地，失败时回退最近己方城市陆地格重试）放置到临近合法单元格，清空当回合移动力并双向还原建造者剩余劳动力（保底 ≥ 1），进攻方原有编队保持不变；同时修复同回合反抢与重连快照一致性。
  - 更新 `MP_QoL_Pack/MP_QoL_Pack.modinfo` 注册上述两个新文件（默认常驻开启）。
- **修改原因**：修复原版《文明 6》中军事单位处于编队/护送状态进攻建造者或开拓者时因同格层位冲突直接销毁目标单位的糟糕体验。
- **联机影响**：有（新增 Gameplay 脚本与数据库单位能力，严格遵循确定性锁步规范：零 `Game.GetLocalPlayer()`、零 `Game.GetRandNum()`、加载期立即注册、BFS 按固定 `0..5` 方向搜索、城市兜底按距离与 ID 排序；联机需全员更新）。
- **分支 / 提交**：`feat/safe-civilian-capture`

## 2027-01-01 21:06 — Windows Steam 创意工坊发布脚本默认不上传封面图

- **修改内容**：
  - `scripts/publish_steam.ps1`：新增 `-WithPreview` 开关，改为默认不向 `workshop.vdf` 写入 `previewfile`（与 macOS 版 `scripts/publish_steam.sh` 行为一致）；保留 `-NoPreview` 参数兼容并优先跳过封面上传；同步更新脚本示例、终端提示与失败排查说明。
  - `README.md`：同步更新 Windows 发布脚本默认不上传封面图及 `-WithPreview` / `-PreviewFile` / `-NoPreview` 参数说明。
- **修改原因**：在 Windows 端使用 SteamCMD 发布时携带封面图会触发上传失败（LegacyCloud/Preview 错误），默认跳过封面图并保留创意工坊现有封面可避免发布中断。
- **联机影响**：无（仅发布工具脚本与文档，不改动 `MP_QoL_Pack/` 内容）。
- **分支 / 提交**：`main`

## 2026-12-30 14:42 — 合并 dev 至 main 并升级至 v1.3，补全 README 与创意工坊介绍页文案

- **修改内容**：
  - 合并已通过独立审核与最终签收复审的 `dev` 分支（`c3117f0`）至 `main`。
  - `MP_QoL_Pack/MP_QoL_Pack.modinfo` 与 `MP_QoL_Pack/Text/MPPack_Text.xml`：版本号升级至 `v1.3`，全面补充中英文 `LOC_MPPACK_TEASER` 与 `LOC_MPPACK_DESCRIPTION`（覆盖军事工程师批量自动铺铁路、吸血鬼状态显示与帝国共享劳动力恢复、灌溉清除区域下泛滥平原与科技树动态说明、原版无争议 P0-P1 Bug 修复集与跨平台性能优化），支持通过 `publish_steam.sh --sync-metadata` / `publish_steam.ps1 -SyncMetadata` 一键同步至 Steam 创意工坊页面。
  - `README.md`：更新版本号至 `v1.3`、补充 4 项建房开关说明、新增 3.3 节第 8–11 条完整模块文档及发布同步说明。
  - 新增 `WORKSHOP_DESCRIPTION.md`：提供可直接复制到 Steam 创意工坊网页端编辑器的 BBCode 富文本介绍页完整文案。
- **修改原因**：完成 `dev → main` 合并发版并按要求在 README、Mod 描述与 Steam 创意工坊介绍页中补全全部新增功能说明。
- **联机影响**：无新增代码风险（本次仅升级版本号与文档/描述文案；`v1.3` 合并包含玩法与数据库改动，联机需全员同步更新至 `v1.3`）。
- **分支 / 提交**：`main`

## 2026-12-30 14:38 — 修复二轮独立复审发现的 5 处回归与原版兼容问题

- **修改内容**：
  - `MP_QoL_Pack/modules/auto_railroad/MPPack_AutoRailroad_Pathfinder.lua`：新增 `GetPlotAreaId(pPlot)` 提取数值型区域 ID（兼容 `GetAreaId()`、`number` 及 `area:GetID()`），修复此前直接比较 `GetArea()` Lua 代理对象引用导致同大陆寻路误判无路径的问题。
  - `MP_QoL_Pack/modules/auto_railroad/MPPack_AutoRailroad.lua`：在 `StartAutoRailroadTask` 中按工程师初始坐标到目标起点的初始距离一次性计算 `task.maxTravelSteps`，修复长距离（≥21 格）直线赶路因每步重算上限导致提前中止的回归。
  - `MP_QoL_Pack/modules/haikesi/UI/Haikesi_Teleport.lua`：将切 `SELECTION` 释放占用 `WB_SELECT_PLOT` 的逻辑移至 `OnTeleportButtonClicked` 置 `isTeleportActive = true` 之前，避免触发自身 `OnUIModeChange` 将 `isTeleportActive` 清零导致传送选格卡死。
  - `MP_QoL_Pack/modules/bugfixes/sql/MPPack_Bugfixes_Base.sql`：
    - 外交区贴市中心修复改为显式自建 `MPPACK_MODIFIER_PLAYER_DISTRICTS_ATTACH_MODIFIER`（`COLLECTION_PLAYER_DISTRICTS` + `EFFECT_ATTACH_MODIFIER`），并将原版 `DistrictModifiers` 删除移至 `GameModifiers` 插入后且带 `EXISTS` 守卫，彻底避免原版无 `MODIFIER_PLAYER_DISTRICTS_ATTACH_MODIFIER` 导致丢使者。
    - 法国间谍修复在 `Tags` 中显式注册 `('CLASS_MPPACK_SPY', 'ABILITY_CLASS')` 并同时写入 `UNIT_SPY` 与 `ABILITY_MPPACK_FRANCE_SPY_PROMO` 的 `TypeTags`，确保无外部 Mod 时 `MODIFIER_PLAYER_UNITS_GRANT_ABILITY` 正常下发。
- **修改原因**：响应二轮独立合并复审报告，修复 3 项 Blocker 与 2 项 High 回归缺陷。
- **联机影响**：有（补全外交区与法国间谍自包含 SQL 定义及纯 UI 寻路/选格稳定性；保持 100% 确定性与联机防重载红线；联机需全员更新）。
- **分支 / 提交**：`dev`

## 2026-12-30 14:28 — 修复三路独立合并审核发现的全部 9 项 High、12 项 Medium 及多项 Low 边界问题

- **修改内容**：
  - **原版 Bug 修复与 Perf（`modules/bugfixes/`、`modules/perf/`）**：
    - `MPPack_Bugfixes_Base.sql` / `XP2.sql`：修正巴比伦 DLC 巨作匹配条件（按 `GreatPersonIndividualType` 及准确 `GreatWorkType` 前缀匹配 3 位大艺术家与 4 位大作家）；`PatronOfArtsDiscussions` 与 `BaseListTest` 清理补全子表 `Strategy_Priorities` / `AiLists` 删除顺序防外键报错；调整 `STRATEGICAIRFORCE_ATOMIC_NAVALCARRIER_PRODUCTION` 删除顺序；外交区贴市中心改用玩家级永久区域附着（`MODIFIER_PLAYER_DISTRICTS_ATTACH_MODIFIER`, `Permanent=1`）支持贴邻任意己方市中心且防掠夺修复刷取；法国间谍改用一次性永久 `UnitAbility`（`ABILITY_MPPACK_FRANCE_SPY_PROMO`）兼容凯瑟琳城堡免费间谍且防切城重触及敌方继承；补全吉塔迦/卫城存在性守卫、`AiFavoredItems` `UPDATE OR IGNORE` 防主键冲突及 `MPPACK_` 需求前缀。
    - `EspionageChooser/Overview/Popup_MPPack_Fix.lua`：回退加载循环改为 `GetSpyRankNameByLevel ~= nil or Initialize ~= nil`，防止 `local Initialize` 导致双重 `include` 覆盖资料片脚本。
    - `UnitPanel_MPPack_Perf.lua`：`OnAutoRailroadRefreshUnitPanel` 校验 `pcall(Refresh, ...)` 返回值并在失败时回退 `OnRefresh()`。
  - **吸血鬼 QoL、角标与泛滥平原（`modules/vampire_qol/`、`modules/harvestable/`、`modules/builder_charges/`、`Text/MPPack_Text.xml`）**：
    - `MPPack_ClearDistrictFloodplains_GP.lua` / `_UI.lua` / `.sql`：建造中/未识别奇观（`GetWonderType() == -1` 或 `IsWonderComplete() == false`）改为 Fail-Closed 保护，杜绝清掉建造中大浴场/埃特曼安吉神庙地基；显式加入 `DISTRICT_DAM` 及其 `DistrictReplaces` 保护；建造者扣劳槽位扩至 32 并与 UI 同步校验；UI 补全 `Events.WonderCompleted` 监听、按钮悬停音效与 `pcall(DestroyChild)`。
    - `MPPack_Vampire_Charges.sql` / `_GP.lua` / `MPPack_VampireStatus.lua` / `MPPack_Vampire_Text.sql`：吸血鬼恢复槽位扩至 96 且不再回绕，改为校验 `chargesAfter > chargesBefore` 后才扣减进度防吞进度；二阶解锁判定补充 `GovernorPromotions` 显式/嵌套 SQL 绑定、`pPlayer:GetGovernors()` 直接校验及持久锁存键 `PROP_MPPACK_VAMP_CASTLE_UNLOCKED_LATCHED`，确保 0 劳场景永不回退；无主城堡增加 `GetImprovementOwner()` 校验与同回合 `PROP_MPPACK_VAMP_LAST_CASTLE_TURN` 防重入；`MPPack_VampireStatus` 挂载至 `/InGame/UnitPanel` 根节点自动跟随全屏界面显隐并监听 `Events.GovernorPromoted`；对齐单位描述中的速度缩放说明。
    - `UnitFlagManager_BuilderCharges.lua`：吸血鬼濒死撤回首都时仅在 `pUnit == nil or pUnit:IsDead()` 时移出活跃注册表。
    - `Text/MPPack_Text.xml`：修正奢侈品收获提示中的采石场前置科技（砌砖）及区域下清泛滥平原提示补齐埃特曼安吉神庙。
  - **自动铺铁路与海克斯传送交互（`modules/auto_railroad/`、`modules/haikesi/UI/Haikesi_Teleport.lua`）**：
    - `MPPack_AutoRailroad.lua` / `_Pathfinder.lua` / `.xml`：修复 1UPT 堆叠判定（拦己方非宗教平民/支援单位防强制换位、放行非交战外国宗教/空中/间谍单位）；看门狗放宽至 4.0s 并记录超时延迟期望操作/落点，吸收联机高延迟迟到回包防误取消，同时在途窗口校验操作哈希拦截手动干预；为 `PHASE_TRAVEL_TO_START` 引入避障+防回访 A\* 与步数上限消除 `X ↔ C` 震荡，修复跨海登船/登陆 MP 估算与山脉隧道跳格；统一封装 `HasActiveRailroad` 并对沿途已掠夺铁路优先尝试 `REPAIR` 免费修复；支持首尾已有铁路自动跳过/提前完工；寻路与步耗区分 `SupportsBridges` 与高移速跨河（3 MP），并增加 `GetArea()` 跨大陆 O(1) 剪枝；CQUI 兜底按钮改优先挂载 `StandardActionsStack`；修复 ESC 退出选格不误清原版移动范围高亮与无 GS 规则集初始化状态。
    - `Haikesi_Teleport.lua`：进入 `WB_SELECT_PLOT` 前先切 `SELECTION`，消除「自动铺铁路 → 海克斯传送」反向切换双重监听冲突。
- **修改原因**：响应合入 `main` 前 3 个独立审核 Agent 的全面联机与边界审计报告，修复全部 High/Medium 及关键 Low 问题。
- **联机影响**：有（同步修复了 Gameplay SQL/Lua 与纯 UI 联机高延迟/边界逻辑，保持 100% 确定性与联机防重载红线；联机需全员更新）。
- **分支 / 提交**：`dev`

## 2026-12-29 21:29 — 补齐二轮复审发现的自动铺铁路两项边界修复

- **修改内容**：
  - `MP_QoL_Pack/modules/auto_railroad/MPPack_AutoRailroad.lua`：
    - `GetActualStepMP` 在双端均为道路/铁路时改取 `math.max(fromCost, toCost)`，避免「普通道路 → 铁路」穿透返回 `0.25` MP。
    - `OnUnitCommandStarted` 将 `task.expectCancelCmd` 消费判断提前到 `if m_IsIssuingOp` 之前，确保单机同步回包与联机异步回包均能准确归零而不吞掉后续手动取消指令。
- **修改原因**：响应二轮独立合并复审报告，彻底消除剩余 1 项 Medium 与 1 项 Low 边界问题。
- **联机影响**：无新增风险（纯 UI 局部逻辑修正）。
- **分支 / 提交**：`feat/auto-railroad`

## 2026-12-29 21:24 — 修复独立合并审核发现的自动铺铁路模块全部 13 项问题

- **修改内容**：
  - `MP_QoL_Pack/MP_QoL_Pack.modinfo`（Blocker）：移除 `<UpdateText id="MPPack_Text">` 中误插入的 4 个自动铺铁路文件（`.lua`、UI `.xml` 及重复文本），防止本地化数据库解析报错与后续文本加载中断。
  - `MP_QoL_Pack/modules/perf/UnitPanel_MPPack_Perf.lua`（High / Low）：`OnAutoRailroadRefreshUnitPanel` 改为取当前选中单位并按原版签名调用 `Refresh(owner, unitId)`（兜底 `OnRefresh()`），确保启动/取消任务时按钮图标与进度即时刷新；非本地玩家回合下未运行态按钮自动置灰。
  - `MP_QoL_Pack/modules/auto_railroad/MPPack_AutoRailroad.lua`（High / Medium / Low）：
    - 为看门狗 `TryCancelUnitQueue` 增加 `task.expectCancelCmd` 消费计数，防止联机异步回包 `UnitCommandStarted(CANCEL)` 被误判为手动取消；全部 `UnitManager.RequestOperation`/`RequestCommand` 包裹 `pcall` 确保 `m_IsIssuingOp` 绝不卡死。
    - 修复复用 `Hex_Coloring_Great_People` 切选伟人时清掉伟人激活地块高亮的问题（失焦先清层 + 伟人保护）；进入 `WB_SELECT_PLOT` 前先切一次 `SELECTION` 避免与海克斯传送阵模式冲突；回合结束/切玩家/切单位改为 `ExitSelectionMode(true)` 防止界面卡死在选格模式。
    - 修复 `GetActualStepMP` 要求双端均具未掠夺铁路才按 `0.25` MP 计费并校验 `IsRoutePillaged()`；仅当 `GameInfo.Route_ResourceCosts == nil` 时才回退硬编码 1 铁 + 1 煤，兼容免耗平衡 Mod；完善 `IsPlotBlockedByUnit` 拦截非商队外国单位、`OP_MOVE_TO_START` 偏离取消、延迟挂钩栈重排，以及 Toast 弹窗「关闭」按钮文案。
  - `MP_QoL_Pack/modules/auto_railroad/MPPack_AutoRailroad_Pathfinder.lua`（Medium）：`IsPlotValidForRailroad` 排除他国与城邦市中心（防穿城卡死），同步 `IsRoutePillaged()` 校验。
  - `MP_QoL_Pack/modules/auto_railroad/MPPack_AutoRailroad_Text.xml`（Low）：新增 `LOC_MPPACK_AUTORAIL_BTN_DISMISS`（「关闭 / Close」）。
- **修改原因**：响应独立审核 Agent 对 `feat/auto-railroad` 的合并前复审报告，逐项修复 1 项 Blocker、2 项 High、6 项 Medium 与 4 项 Low 问题。
- **联机影响**：无新增风险（消除联机看门狗误取消、回合结束选格残留及 `<UpdateText>` 报错隐患，保持 100% 纯 UI 架构）。
- **分支 / 提交**：`feat/auto-railroad`

## 2026-12-29 16:24 — 新增军事工程师批量自动铺设铁路功能（纯 UI 联机安全架构）

- **修改内容**：
  - 新增 `MP_QoL_Pack/modules/auto_railroad/MPPack_AutoRailroad_Pathfinder.lua`：纯 Lua 确定性 A\* 最小移动力寻路模块（二叉最小堆 + `0.25 × 六角距离` 可采纳启发式 + 按地块 ID 稳定平局打破），综合地形、地貌、跨河惩罚与既有道路/铁路复用权重（类商路风格），严格排除水域、山脉/不可通行格、未探索迷雾与无通行权他国领土。
  - 新增 `MP_QoL_Pack/modules/auto_railroad/MPPack_AutoRailroad.lua` / `.xml` / `_Text.xml`：
    - 仅在解锁铁路（蒸汽动力）后于具备铺设铁路能力的军事工程师上显示按钮，与原版「铺设铁路」一同出现、解锁前隐藏。
    - 实现两点区块选择模式（选起点 A → 悬停实时高亮预览最小移动力路线、新铺格数、铁煤消耗与预计回合数 → 左键选终点 B 确认；右键退回上一步/取消，ESC 安全退出），路线包含起点与终点闭区间并自动从离工程师较近一端开铺，沿途已有铁路自动跳过。
    - 采用纯 UI 串行异步状态机调用官方联机同步操作（`BUILD_ROUTE` / `MOVE_TO` / `SKIP_TURN`），带递增 Token 的 0.2s 节流派发与 2.5s 防卡死看门狗；施工中途移动力不足进入下一格时自动 `SKIP_TURN` 免打扰，跨回合自动续铺；全部铺设完成（或资源不足/路径受阻暂停）后立即退出自动化并释放待机状态，由原版正常提醒需要移动；支持手动移动/指令自动取消与多工程师并行管理。
    - 完整处理 `LocalPlayerTurnEnd` / `LocalPlayerChanged` / `UnitRemovedFromMap` 与 `OnShutdown` 清理（反注册全部事件、清空 `UILens` 与 `ExposedMembers.MPPack_AutoRailroad`、回收兜底控件），零空闲轮询。
  - 修改 `MP_QoL_Pack/modules/perf/UnitPanel_MPPack_Perf.lua`：在 `GetUnitActionsTable` 末尾轻量注入「批量自动铺设铁路 / 取消自动铺设铁路」按钮至 `"BUILD"` 动作栏并紧邻原版 `UNITOPERATION_BUILD_ROUTE`（铺设铁路）按钮同框展示；通过单槽位回调与 `MPPack_AutoRailroad` 协同刷新，未启用本 Hook 时由 `MPPack_AutoRailroad` 自动降级挂载兜底按钮。
  - 更新 `MP_QoL_Pack/MP_QoL_Pack.modinfo` 注册上述 4 个新文件（`<UpdateText>`、`<ImportFiles>`、`<AddUserInterfaces>`、`<Files>`）。
- **修改原因**：解决中后期军事工程师逐格手动铺设铁路繁琐的痛点，实现规划两点后沿最小移动力路线全自动铺设、铺完自动回归待机提醒的体验。
- **联机影响**：无（100% 纯 UI 模块，零 Gameplay 脚本、零数据库修改、零 `GameConfiguration`/`PlayerConfigurations` 写入，所有移动与铺路均通过原版官方 `UnitManager.RequestOperation` 同步队列执行；若对局中途读档/重载，本地内存中的待铺队列会清空且工程师恢复待机，已铺铁路不受影响）。
- **分支 / 提交**：`feat/auto-railroad`

## 2026-12-29 15:52 — 修复独立合并审核发现的吸血鬼与泛滥平原模块全部问题

- **修改内容**：
  - `MP_QoL_Pack/modules/vampire_qol/MPPack_Vampire_Charges.sql` / `_GP.lua`：由玩家级 `COLLECTION_PLAYER_UNITS` 改为单体单位级 `COLLECTION_OWNER` + 32 槽位一次性永久 `UnitAbilities`（杜绝跨吸血鬼串扰与同 ModifierId 去重风险）；新增 `MODIFIER_MPPACK_VAMP_CASTLE_UNLOCKED_PROP` 动态绑定解锁 `IMPROVEMENT_VAMPIRE_CASTLE` 的血色契约二阶晋升，防止一阶远古击杀提前给 0 劳吸血鬼发劳动力。
  - `MP_QoL_Pack/modules/harvestable/MPPack_ClearDistrictFloodplains.sql` / `_GP.lua` / `_UI.lua`：同样改为单体单位级 16 槽位 `UnitAbilities`（`Amount = -1`），多劳建造者**先扣劳并严格校验 `chargesAfter < chargesBefore` 后才执行 `TerrainBuilder.SetFeatureType`**（彻底杜绝免费白嫖）；补全 `Building_ValidFeatures` 与 `BUILDING_GREAT_BATH` / `BUILDING_ETEMENANKI` 显式保护；补全服务端 `IsTurnActive()` 校验、UI 挂栈 `ReprocessAnchoring()`、移动力/切城/拆区/所有权事件与安全的 `OnShutdown` 回收。
  - `MP_QoL_Pack/modules/builder_charges/UnitFlagManager_BuilderCharges.lua`：维护活跃吸血鬼注册表，场上无吸血鬼时 `O(1)` 返回避免战斗高频全图扫描；上限展示改用 `math.max(3, charges)` 防出现 `4/3`。
  - `MP_QoL_Pack/modules/vampire_qol/MPPack_VampireStatus.xml` / `.lua` 与 `MPPack_Text.xml`：改用 `Anchor="R,B"` 静态偏移避免受 `UnitPanelSlide` 滑入动画错位，补充 `SystemUpdateUI`/`InterfaceModeChanged` 与 `UnitPanel` 隐藏跟随，补全二阶解锁前状态提示与 `math.max(3, charges)` 上限显示。
  - 4 个 `*_Text.sql` 与 `MPPack_Harvest_Strategic.sql`：统一使用 `CASE WHEN TRIM(COALESCE(Text, '')) = ''` 防空串前导空格，补齐 `_EXPANSION1_DESCRIPTION` 兼容，并将古迹（`CIVIC_NATURAL_HISTORY`）与沉船（`CIVIC_CULTURAL_HERITAGE`）说明拆分到各自准确的人文条目。
- **修改原因**：响应独立审核 Agent 对 `feat/vampire-qol-and-floodplains-clear` 的审核报告，逐项修复 3 项 Blocker/High、3 项 Medium 及 1 项 Low 级问题。
- **联机影响**：有（进一步提升 Gameplay 扣劳/加劳确定性与防白嫖安全，消除跨单位污染与高频 UI 扫描；联机需全员更新）。
- **分支 / 提交**：`feat/vampire-qol-and-floodplains-clear`

## 2026-12-29 15:35 — 吸血鬼吸收计数显示、劳动力共享恢复机制、灌溉清除泛滥平原与科技树动态说明

- **修改内容**：
  - `MP_QoL_Pack/modules/builder_charges/UnitFlagManager_BuilderCharges.lua`：为 `UNIT_VAMPIRE` 常驻显示吸收附近死亡单位数（含 `0`），复用单位旗帜晋升数字角标并在旗帜悬浮提示追加鲜血汲取与剩余劳动力摘要；补充战斗/死亡/回合/切换玩家刷新事件与 `Unsubscribe()` 完整反注册。
  - 新增 `MP_QoL_Pack/modules/vampire_qol/MPPack_VampireStatus.xml` / `.lua`：选中本地玩家吸血鬼时，紧贴右下角 `UnitPanel` 单位信息区显示「已吸收战力 / 剩余劳动力（含 0/3）/ 帝国共享恢复进度」，不覆盖 `UnitPanel.xml`，支持 `OnShutdown` 清理与 `LocalPlayerChanged`。
  - 新增 `MP_QoL_Pack/modules/vampire_qol/MPPack_Vampire_Charges.sql`、`MPPack_Vampire_Charges_GP.lua`、`MPPack_Vampire_Text.sql`：默认开启的帝国共享吸血鬼劳动力恢复机制——全帝国共享进度，每在未掠夺己方/无主吸血鬼城堡累计驻守 10 回合（标准速度，按游戏速度缩放，每回合最多 +1）或吸血鬼累计击败 5 个单位，所有当前劳动力低于 3 点的吸血鬼同步恢复 +1 劳动力（单只封顶 3 点，不改原版城堡数量上限）；使用临时能力 + 一次性永久 Modifier 精准控上限且无秘密结社模式时自动跳过零报错；同步将规则说明幂等追加至吸血鬼城堡与吸血鬼说明文本。
  - 修改 `MP_QoL_Pack/modules/harvestable/MPPack_Remove_Features.sql`：将泛滥平原（沙漠/草原/平原）清除前置科技提前至「灌溉（`TECH_IRRIGATION`）」，礁石保留「工程学（`TECH_ENGINEERING`）」，保持 `Features_XP2.ValidDistrictPlacement = 1`（建区域不自动清泛滥平原）。
  - 新增 `MP_QoL_Pack/modules/harvestable/MPPack_ClearDistrictFloodplains.sql`、`_GP.lua`、`_UI.xml` / `.lua`（受建房开关 `EnableRemoveFeatures` 控制）：建造者站在己方带有非堤坝/非泛滥依赖奇观区域的泛滥平原上时，在 `UnitPanel` 动作栏显示原版风格「清除区域下的泛滥平原」按钮（未研发灌溉或无移动力时置灰并标红提示门槛），点击经 `PlayerOperations.EXECUTE_SCRIPT` 联机同步清除泛滥平原并消耗 1 点劳动力与剩余移动力。
  - 新增 `MP_QoL_Pack/modules/harvestable/MPPack_Remove_Features_Text.sql`、`MPPack_Harvest_Luxury_Text.sql`、`MPPack_Harvest_Strategic_Text.sql` 并更新 `MPPack_Harvest_Luxury.sql` / `MPPack_Harvest_Strategic.sql`：通过 `.modinfo` 各自独立的 `criteria`（`EnableRemoveFeatures` / `EnableHarvestLuxury` / `EnableHarvestStrategic`），在科技树对应科技与「自然历史」人文说明中按开关动态显示中英文清除/收获说明，关闭对应开关时完全不显示。
  - 更新 `MP_QoL_Pack/Text/MPPack_Text.xml` 与 `MP_QoL_Pack/MP_QoL_Pack.modinfo` 注册全部新增文件、本地化键与动作。
- **修改原因**：优化吸血鬼结社信息可读性与误砍树永久掉劳体验；解决在泛滥平原上建区域后无法再清泛滥平原的痛点，并将泛滥平原清除门槛从工程学提前到更顺手的灌溉；同时在科技树中按开关清晰展示各项清除与收获能力。
- **联机影响**：有（新增吸血鬼劳动力恢复与区域下清除泛滥平原 Gameplay 规则与数据库改动，严格遵循确定性锁步规范，无 `Game.GetLocalPlayer()` 依赖、单位按 ID 升序遍历、加载期即注册 `GameEvents`；联机需全员更新至同一版本整合包）。
- **分支 / 提交**：`feat/vampire-qol-and-floodplains-clear`

## 2026-12-27 09:58 — 修复性能模块合并审核发现的 5 项边界与生命周期问题

- **修改内容**：
  - `MP_QoL_Pack/modules/perf/ProductionPanel_MPPack_Perf.lua`：全部 `ToolTipHelper` 包装改用可变参数 `...` 透传防止截断扩展参数；为 `PopulateList` 增加 `s_inPopulateList` 与 `pcall` 异常保护，在 `PopulateGenericItemData` 非列表路径即时同步解析；在 `GetData()` 返回前递归清理非白名单字段（如英雄模式、当前生产等）中的延迟 Token，彻底杜绝 `\1MPTT:` 泄露；仅在 `BASE_OnShutdown` 可见时才注册 `ContextPtr:SetShutdown` 与 `LocalPlayerChanged`。
  - `MP_QoL_Pack/modules/perf/UnitPanel_MPPack_Perf.lua`：在 `CanStartOperation` 拦截处直接浅拷贝 `tParameters` 标量键值，移除对全局 `GetBuildImprovementParameters` 的强依赖；为 `IsBuildingImprovement` 增加兜底判断；`AddActionToTable` 校验 `#catTable > prevLen` 避免错挂元数据；对 `pPlayer:GetUnits()` 判空；`RecommendedActionButton` 增加可见性与当前提示匹配校验；同样避免在 `BASE_OnShutdown == nil` 时覆盖原版 `local` 关闭回调。
  - `MP_QoL_Pack/modules/perf/LoadSaveMenu_Shared.lua`：移除 `ExposedMembers.AutoCivPerf_LoadScreen` 跨 Context 写入，改为纯 Context 本地会话缓存；关闭默认首开逐帧核验（`ACP_VERIFY_TITLES = false`）；对 `Challenges.IsNullChallengeUuid` 增加跨平台判空保护。
- **修改原因**：根据独立合并审核 Agent 报告修复功能边界、潜在乱码泄露、跨平台判空与热重载清理缺陷。
- **联机影响**：无（进一步加固纯 UI 生命周期安全与跨平台兼容性，零同步状态写入）。
- **分支 / 提交**：`feat/perf-optimization`

## 2026-12-27 01:18 — 修复二轮独立复审发现的资料片 UI 回退链与生产面板延迟键名问题

- **修改内容**：
  - `MP_QoL_Pack/modules/bugfixes/ui/CityBannerManager_MPPack_Fix.lua`：改为按 `CityBannerManager_BarbarianClansMode.lua`（开启蛮族部落模式时）→ `_Expansion2` → `_Expansion1` → `CityBannerManager.lua` 顺序回退加载，防止跳过蛮族部落营地横幅逻辑。
  - `MP_QoL_Pack/modules/bugfixes/ui/EspionageChooser_MPPack_Fix.lua`、`EspionageOverview_MPPack_Fix.lua`、`EspionagePopup_MPPack_Fix.lua`：统一改为 `_Expansion2` → `_Expansion1` → 基础脚本回退加载链，保留迭起兴衰/风云变幻扩展间谍界面功能。
  - `MP_QoL_Pack/modules/perf/ProductionPanel_MPPack_Perf.lua`：修正 `LAZY_LIST_KEYS` 补齐原版 `GetData()` 真实键名（`DistrictItems`/`BuildingItems`/`UnitItems`/`ProjectItems`/`DistrictPurchases`/`BuildingPurchases`/`UnitPurchases`/`Buildings`），在 `ResolveStrayTokens` 中仅跳过条目 `ToolTip` 保持完整延迟求值；新增按 `listIM` 隔离的 `s_imGen` 代际校验防止复用实例时 `inst.Disabled` 串写旧 Tooltip；将 `OnShutdown` 提升为全局函数以支持更高 LoadOrder 的 Mod 链式调用。
  - `MP_QoL_Pack/modules/perf/UnitPanel_MPPack_Perf.lua` 与 `MP_QoL_Pack/modules/bugfixes/ui/ChooseArtifact_MPPack_Fix.lua`：统一定义全局 `function OnShutdown()` 并注册至 `ContextPtr:SetShutdown(OnShutdown)`。
  - `MP_QoL_Pack/modules/bugfixes/sql/MPPack_Bugfixes_Base.sql` 与 `Tokugawa.sql`：补充 `DynamicModifiers` 存在性守卫以兼容标准规则集。
- **修改原因**：响应第二轮独立合并复审发现的 2 项严重问题（资料片/蛮族部落 UI 回退链）、2 项中等问题（生产面板延迟键名与实例代际串写）及 2 项防御性建议。
- **联机影响**：无新增风险（纯 UI 兼容与 SQL 守卫加固，零联机红线触碰）。
- **分支 / 提交**：`dev`

## 2026-12-27 00:55 — 修复 dev 分支独立审核发现的性能优化与 Bug 修复模块问题

- **修改内容**：
  - `MP_QoL_Pack/modules/bugfixes/ui/DiplomacyActionView_SecretSocietyRow.lua`：修正文件名大小写以匹配原版 Ethiopia DLC（防止 Linux / 大小写敏感 macOS VFS 静默未覆盖），并同步更新 `.modinfo`。
  - `MP_QoL_Pack/modules/bugfixes/ui/ChooseArtifact_MPPack_Fix.lua`：链式保存并调用原版 `OnShutdown`（防重载事件泄漏），并对 `Controls.Button2:GetText()` 增加空值兜底。
  - `MP_QoL_Pack/modules/bugfixes/ui/CityBannerManager_MPPack_Fix.lua`：优先调用 `GetCityBanner(playerID, cityID):UpdateStats()` 局部刷新，保留全局 `UpdateStats` 作为兜底。
  - `MP_QoL_Pack/modules/bugfixes/ui/EspionageChooser_MPPack_Fix.lua`：补齐间谍派遣界面的 5 级以上称号显示修复，覆盖全部 3 个间谍界面。
  - `MP_QoL_Pack/modules/bugfixes/sql/MPPack_Bugfixes_Base.sql` / `XP2.sql` / `Tokugawa.sql`：
    - 法国间谍修复 `UNIQUE_LEADER_SPIES_START_PROMOTED` 显式置 `Permanent = 0`，防止法国城市被占领后敌方永久继承间谍免费晋升。
    - 德川家康修复改为自包含定义 `MPPACK_REQUIRES_PLAYER_HAS_FLIGHT` / `MPPACK_PLAYER_HAS_FLIGHT`，并将 `ModifierArguments` 更新与 `ModifierType` 变更做原子守卫，避免空 RequirementSet 或半迁移状态。
    - 那烂陀清理补全 `DELETE FROM ModifierArguments`；高卢矿山删除 `GAUL_MINE_TOURISM` 增加 `Improvement_Tourism` 存在且系数生效守卫；`Theodora*`/`NzingaCivics`/`SuliemanCivics` 增加 `AiListTypes` 外键守卫。
  - `MP_QoL_Pack/modules/perf/ProductionPanel_MPPack_Perf.lua`：未选中城市（`s_activeCityID == -1`）时标准单位 Tooltip 透传原版避免变空；增加 `s_inPopulateList` 与 `ResolveStrayTokens` 兜底彻底杜绝 `\1MPTT:N\2` 原始占位符泄露；`Button` 悬停补回 `UI.PlaySound("Main_Menu_Mouse_Over")`。
  - `MP_QoL_Pack/modules/perf/UnitPanel_MPPack_Perf.lua`：`CanStartOperation` 非拦截路径清空残留状态、`AddActionToTable` 检查列表长度增量后再挂元信息、补回悬停音效并在切回非建造者单位时重置 `RecommendedActionButton` 回调。
  - `MP_QoL_Pack/modules/perf/LoadSaveMenu_Shared.lua`：为 `Challenges.IsNullChallengeUuid` 增加空值兼容防护。
  - `MP_QoL_Pack/MP_QoL_Pack.modinfo`、`Text/MPPack_Text.xml`、`modules/bugfixes/text/MPPack_Bugfixes_Text.xml`：调整 `MPPack_Perf_Panels_Import` `LoadOrder` 为 `490`（早于 `ReplaceUIScript` 的 `500`）；将纯 UI 文本 `LOC_MPPACK_CHOOSE_ARTIFACT_DIFF_ERA` 移至公共文本，并将 `MPPack_Bugfixes_Text` 改为 `EnableVanillaBugfixes_Gameplay` 以在启用 BBG 时自动让出。
- **修改原因**：根据独立合并审核 Agent 对 `main...dev` 的全面审计报告，逐项消除全部 6 项严重问题、5 项中等问题及 2 项边界隐患。
- **联机影响**：无新增风险（修复重载清理链与法国城市易手永久附着问题后联机稳定性进一步提升；联机需全员保持同一版本）。
- **分支 / 提交**：`dev`

## 2026-12-27 00:26 — 新增原版 Bug 修复模块（无争议 P0-P1 修复集，建房开关默认开启）

- **修改内容**：
  - 建房高级选项开关：在 `MP_QoL_Pack/Config/MPPack_LobbyConfig.sql` 与 `MP_QoL_Pack/Text/MPPack_Text.xml` 新增 `MPPACK_VANILLA_BUGFIXES`（「原版 Bug 修复（无争议 P0-P1 修复集）」，默认开启），并通过 `ActionCriteria` 在检测到 `BBG` 时自动让出玩法 SQL 修改以避免冲突。
  - 纯 SQL 核心 Bug 修复（`MP_QoL_Pack/modules/bugfixes/sql/MPPack_Bugfixes_{Base,XP1,XP2,Tokugawa,Saladin}.sql`）：
    - **P0 联机漏洞**：修复卫城与外交区（贴市中心）掠夺修复无限刷使者、日本电子厂（+4 文化）与机库/机场（+1 飞机槽位）掠夺修复无限叠加、那烂陀反复宗主+大佛寺无限白嫖科技、法国间谍切换城市重复获赠晋升。
    - **P0 规则与判定错误**：修复战略空军政策对现代/原子能飞机无效、伊本·赫勒敦宜居度加成减半（2/4→4/8）、圣索菲亚给非宗教单位加次数、法西斯（+20→-15）与背刺紧急事件目标胜利奖励（+50→-50）厌战度符号写反、德川家康 6 格城市特色区域旅游判定（并排除非特色区域/奇观）、远程单位「炮台（Emplacement）」晋升不生效。
    - **P1 规则、标签与 AI 拼写修复**：修复印尼吉塔迦宗教单位免费上下船泄露、丹下健三对新建区域失效与信仰相邻旅游减半、世界议会贸易政策 A 方向写反、拜占庭/网络战/法西斯缺空军/GDR/武僧标签、哥萨克/最辉煌时刻跨边界攻击、北条时宗远程海岸与「驻防（Garrison）」主客体地块写反、高卢矿山 200% 旅游双算、大将军/统帅 `CLASS_ALL_ERAS` 光环（武僧/尼杭/吸血鬼）、保护区缺 `CityStrengthModifier=2`、棉花堡对跑马场/街头狂欢节无效、箭雨/劫掠误作用于区域、反骑兵梯队缺骑射、骑射缺马厩/兵工厂/军校经验与马其顿皇家学院误给攻城经验、大工/大先知缺平民标签、战车/武僧缺马特洪峰高山训练、堤坝掠夺不回血与公共交通残留旧 Modifier、南马都尔排除世界奇观与努比亚金字塔飞行旅游、巴比伦 DLC 巨作产出、领事馆 `CityStatesOnly`、以及恩津加/自然学家/GS 科技胜利列表/萨拉丁议程等原版 AI 拼写与绑定错误。
  - 纯 UI 修复与双语文本修正（`MP_QoL_Pack/modules/bugfixes/ui/` 与 `text/MPPack_Bugfixes_Text.xml`）：
    - `CityBannerManager_MPPack_Fix.lua`（增量 `ReplaceUIScript`）：监听市民调配、地块归属、砍树/收获与改良变化即时刷新本地城市横幅，并在 `OnShutdown` 完整反注册。
    - `diplomacyactionview_secretsocietyrow.lua`（仅秘密结社模式启用）：修复外交面板错查 `pSelectedPlayer:GetGovernors()` 导致的未知结社泄露并补全 `OnShutdown`。
    - `ChooseArtifact_MPPack_Fix.lua`（增量 `ReplaceUIScript`）：跨时代考古文物第二选项增加红字时代提示并补全 `OnShutdown`。
    - `EspionageOverview_MPPack_Fix.lua` / `EspionagePopup_MPPack_Fix.lua`（增量 `ReplaceUIScript`）：修复 4 级以上高阶间谍显示为“新兵”的问题。
    - `MPPack_Bugfixes_Text.xml`：同步修正中英文事实描述错误（梵蒂冈 6 格范围、兵营反骑兵、圣科雷大学、沃林海军能力名等）。
  - 更新 `MP_QoL_Pack/MP_QoL_Pack.modinfo` 注册全部新文件、`ActionCriteria` 与动作。
- **修改原因**：系统修复《文明 6》原版无争议的 P0-P1 级联机漏洞、反向/失效规则、AI 拼写错误及界面显示问题；跳过有争议的平衡性或机制改动（如溢出锤、维克多间谍、蛮族增强等），并支持建房一键开关。
- **联机影响**：有（开启开关时修改玩法数据库，所有语句均为确定性纯 SQL，零 Gameplay Lua、零 UI 配置写入与广播；联机需全员更新至同一版本整合包）。
- **分支 / 提交**：`fix/vanilla-bug-fixes`

## 2026-12-26 23:28 — 新增跨平台性能优化模块（加载 SQL 索引、存读档缓存、工人/生产面板延迟提示）

- **修改内容**：
  - 新增 `MP_QoL_Pack/modules/perf/MPPack_Perf_CreateIndexes.sql`（`LoadOrder=-100000`）与 `MPPack_Perf_DropIndexes.sql`（`LoadOrder=100000000`）：参考 MIT 开源项目 `bingyang1132/civ6-performance`，在数据库内容更新事务前为 6 张核心表建立 8 个不改变行序的临时非唯一外键索引，内容更新完成后全部删除，减少多 Mod / 海克斯大乱斗开局与读档时的 SQLite 全表扫描耗时。
  - 新增 `MP_QoL_Pack/modules/perf/LoadSaveMenu_Shared.lua`：改编自 `bingyang1132/civ6-performance`（基于 1.0.12.74 原版），缓存 `Modding.GetInstalledMods()` 名称表、`CheckRequirements` 与列表排序结果，消除点选存档卡顿并修复缺 Mod 存档点“加载”报 `lIsModCompatible` 空参异常无响应问题；默认静默日志并在 `ACP_OnHide()` 显式调用 `ContextPtr:ClearUpdate()`。
  - 新增 `MP_QoL_Pack/modules/perf/UnitPanel_MPPack_Perf.lua`：纯增量 `ReplaceUIScript`（`UnitPanel`），在 `GetUnitActionsTable` 遍历改良时将 `UnitManager.CanStartOperation(..., true)` 降级为 `bResults=false` 的轻量判断，将产出预览与红色失败原因延迟到首次鼠标悬停按钮（含推荐按钮）时按需生成并缓存，消除中后期选定建造者/军事工程师卡顿。
  - 新增 `MP_QoL_Pack/modules/perf/ProductionPanel_MPPack_Perf.lua`：纯增量 `ReplaceUIScript`（`ProductionPanel`），在 `GetData()` 阶段延迟标准单位/建筑/奇观/区域/项目的 `ToolTipHelper` 长文本拼装，在首次悬停按钮或 `Disabled` 遮罩层时按需解析并跨生产/队列页签共享缓存，消除打开城市生产面板卡顿。
  - 更新 `MP_QoL_Pack/MP_QoL_Pack.modinfo`：注册上述 5 个文件及 `ActionCriteria` 兼容让出规则（检测到 `Civ6 Performance` / `Civ6 Optimization Max` 时自动让出索引与存读档页；检测到 `CQUI` / `和而不同` 时自动让出面板 Hook）。
- **修改原因**：缓解中后期（尤其是开启海克斯大乱斗及多 Mod 联机时）开局/读档加载慢、点选存档卡顿、选中建造者/军事工程师掉帧以及打开城市生产面板卡顿等高频性能瓶颈。
- **联机影响**：极低（不改动任何玩法规则与运行期数据库结构；临时索引在加载结束即删，最终数据库表结构与行序与不装完全一致；UI 侧纯本地缓存，零 `GameConfiguration` / `PlayerConfigurations` 写入，不改变存档兼容性；联机房间内仍建议全员更新至同一版本整合包）。
- **分支 / 提交**：`feat/perf-optimization`

## 2026-12-26 23:10 — 新增 macOS Steam 创意工坊发布脚本

- **修改内容**：
  - 新增 `scripts/publish_steam.sh`：macOS 版发布脚本，支持 `.modinfo` 声明文件完整性校验、干净暂存目录构建（剔除 `.DS_Store` / `._*` / `.log`）、`--dry-run` 预览 VDF、`--package-zip` 离线打包、`--install-local` 安装到本地 Mods 目录、自动探测 `steamcmd`；默认不上传封面图，`--with-preview` 时才上传。
  - `README.md`：目录结构表新增该脚本；「安装、发布与使用注意事项」新增 macOS 发布用法，原 Windows 发布说明顺延为第 4 条。
- **修改原因**：原来只有 Windows 发布脚本，需要在 macOS 上也能直接校验、打包和更新创意工坊条目；默认保留工坊现有封面，避免上传封面时出现 LegacyCloud 报错。
- **联机影响**：无（仅发布工具与文档，不改动 `MP_QoL_Pack/` 内容）。
- **分支 / 提交**：`main`

## 2026-12-26 23:07 — 新增开发规则与修改日志

- **修改内容**：
  - 新增 `AGENTS.md`：约定联机稳定优先、修改日志、发版更新 README、提交前审核、提交推送、多分支并行与独立 Agent 合并审核等开发规则。
  - 新增 `CHANGELOG.md`：本修改日志文件。
- **修改原因**：统一 AI Agent 与协作者的开发流程，保证每次改动可追溯，降低联机重载风险。
- **联机影响**：无（仅文档）。
- **分支 / 提交**：`main` / `813a392`
