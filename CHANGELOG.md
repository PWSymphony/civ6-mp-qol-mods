# 修改日志（CHANGELOG）

记录规则见 [AGENTS.md](./AGENTS.md) 第 2 节。新记录追加在最上方。

---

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
