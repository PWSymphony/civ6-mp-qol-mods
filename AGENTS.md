# AGENTS.md — MP_QoL_Pack 开发规则

本文件约束所有在本仓库工作的 AI Agent（及人类协作者）。开始任何任务前必须先读完本文件。

项目概况：《文明 6》多人联机优化整合包 `MP_QoL_Pack/`（UUID `c8d4f2a1-9e3b-4c7d-a512-6f0e8b3c1d49`），远程仓库 `origin` = `git@github.com:PWSymphony/civ6-mp-qol-mods.git`，主分支 `main`。

---

## 1. 最高优先级：功能正确 + 联机稳定

优先级从高到低：

1. **联机稳定性**：不能引入任何会导致重新加载（Reloading / Desync / OOS）的改动。
2. **功能实现**：功能必须完整可用，和描述一致，没有运行时报错。
3. 性能、代码风格、可读性等其他方面。

这几项冲突时，按上面顺序取舍。不确定某个改动是否影响联机同步时，按“会影响”处理，选更保守的实现，并在交付说明里写明风险。

### 联机防重载红线（必须遵守）

详细说明见 [README.md](./README.md) 第 1.2 节。摘要如下：

1. 联机局中不得从 UI 修改 `GameConfiguration`，不得滥用 `PlayerConfigurations` + `Network.BroadcastPlayerInfo()`。
2. `AffectsSavedGames=0` 的纯 UI 功能不得挂载 `<AddGameplayScripts>`，也不得对核心表执行 `<UpdateDatabase>`。
3. 外交/交易异步指令（`DiplomacyManager` / `DealManager`）要用串行状态机，带 Token 的可取消超时，成交前调用 `deal:Validate()`，切回合时安全中止。
4. Gameplay 层保持确定性：不能依赖 `Game.GetLocalPlayer()`，不能在遍历顺序不确定的 `pairs()` 中改状态。UI 层不能调用 `Game.GetRandNum`。
5. 不能硬编码玩家 ID；优先用 `ReplaceUIScript` 增量 Hook，不要整文件覆盖原版 UI。
6. 完整处理生命周期：监听 `Events.LocalPlayerChanged`，在 `OnShutdown` 中反注册事件、清理 `ExposedMembers` 和挂载的控件；避免每帧轮询和重复全量扫描。

---

## 2. 修改日志（每次更新必做）

每次修改 mod 后，都要在仓库根目录的 [CHANGELOG.md](./CHANGELOG.md) **顶部**追加一条记录，包含：

- **时间**：精确到分钟，格式 `YYYY-MM-DD HH:MM`（本地时区 UTC+8）
- **修改内容**：改了哪些功能/文件，写具体
- **修改原因**：为什么改（Bug 现象、联机问题、需求来源等）
- **联机影响**：是否涉及 Gameplay / 同步数据，是否需要所有玩家同步更新

格式模板：

```markdown
## YYYY-MM-DD HH:MM — 简短标题

- **修改内容**：
  - ...
- **修改原因**：...
- **联机影响**：无 / 有（说明）
- **分支 / 提交**：`branch-name` / 提交后补充 hash（可选）
```

CHANGELOG 的更新要和对应代码改动放在**同一个提交**里。

---

## 3. Mod 说明同步与编写规范（每次功能更新必做）

每次新增、删除或调整 Mod 功能时，必须**同步更新** Mod 说明文件（不能只改代码不改说明）：

- [WORKSHOP_DESCRIPTION.md](./WORKSHOP_DESCRIPTION.md)（Steam 创意工坊 BBCode 主说明，发布脚本默认读取其中的 `bbcode` 代码块上传）
- [MP_QoL_Pack/MP_QoL_Pack.modinfo](./MP_QoL_Pack/MP_QoL_Pack.modinfo) 与 [MP_QoL_Pack/Text/MPPack_Text.xml](./MP_QoL_Pack/Text/MPPack_Text.xml) 中的 `LOC_MPPACK_NAME` / `LOC_MPPACK_DESCRIPTION`

撰写与维护 Mod 说明时须遵守以下要求：

- **统一标题**：`文明6 联机优化功能整合包`（游戏内 `.modinfo` / XML 可保留 `[COLOR:ResScienceLabelCS]...[ENDCOLOR]` 配色标签；Steam 创意工坊标题为纯文本）。
- **保持精简**：只用最简洁的语言说明能实现什么功能，避免冗长描述与超出 Steam 创意工坊字数上限。
- **开头要点**：开头须包含「针对联机优化」。
- **禁止写入的内容**：不要写快捷键或鼠标操作说明（如“左键取消”“ESC”“F8”等）、Git 仓库链接、联机风险/底层防重载技术表述，也不要写玩家须遵守的使用规则（如禁用旧 Mod、全员同版本等）。
- **保留致谢**：结尾保留 `[h2]致谢[/h2]`（原 Mod 各位作者名单）。
- **发布脚本约定**：`scripts/publish_steam.sh`、`scripts/publish_steam.ps1`、`scripts/publish_steam.bat` 默认不上传封面图，默认同步标题与 `WORKSHOP_DESCRIPTION.md` 说明。

### 发版时更新 README

只有**确定要发版**时（例如升级 `.modinfo` 版本号、准备上传 Steam 创意工坊）才需要做：

- 在 [README.md](./README.md) 中补充本版本新增和变更的功能说明；
- 同步更新 README 里的版本号、进度和目录结构等受影响的内容；
- 核对 `.modinfo` 版本号、README、CHANGELOG 三处一致。

日常小改动不用改 README，只写 CHANGELOG。

---

## 4. 提交前全面审核（每次提交必做）

每次 `git commit` 之前，都要完整自查一遍，确认以下各项全部通过：

**功能完整性**
- [ ] 改动的功能按预期实现，没有遗漏原有功能（不能悄悄删减行为）
- [ ] 所有新增文件已在 `.modinfo` 中正确注册（`<Files>`、`<InGameActions>`、`<FrontEndActions>` 等）
- [ ] 新增文本有对应的本地化 Key（LOC），没有缺失
- [ ] XML / SQL / `.modinfo` 语法正确，Lua 没有明显语法错误或未定义引用
- [ ] 和整合包内其他模块没有冲突（快捷键、全局变量、UI Context、数据库表）

**联机正确性**
- [ ] 逐条核对第 1 节的 6 条联机红线
- [ ] Gameplay 侧的状态变更在所有客户端上结果一致（确定性）
- [ ] UI 侧没有写入任何会跨网同步的状态
- [ ] 如果改动影响存档或同步数据，`AffectsSavedGames` 设置正确，并在 CHANGELOG 中注明“联机需全员更新”

**文档**
- [ ] CHANGELOG.md 已更新（第 2 节）
- [ ] 如涉及功能变动，Mod 说明（`WORKSHOP_DESCRIPTION.md`、`MP_QoL_Pack.modinfo`、`MPPack_Text.xml`）已同步更新且符合精简规范（第 3 节）
- [ ] 如果是发版，README.md 已更新（第 3 节）

审核没通过就不许提交。审核结论（通过的项目、发现的风险）要在交付说明里简要报告。

---

## 5. Git 提交与推送

- **每次更新完成后都要提交**，不要把已完成的改动留在工作区。
- **每次提交后都要推送到远程对应分支**：`git push origin <当前分支>`（新分支首次推送用 `git push -u origin <分支名>`）。
- 提交信息用英文或中文均可，但要清楚描述“做了什么”，一个提交只做一件事。
- 不要提交 `.gitignore` 中忽略的内容（`Logs/`、`steam_publish/`、`*.log` 等）。
- 不要 `git push --force` 到 `main`，也不要改写已推送的历史，除非用户明确要求。
- 推送失败（冲突、权限等）时，先 `git pull --rebase` 解决；解决不了就停下来向用户报告，不要绕过。

---

## 6. 多任务并行开发与合并审核

同时开发多个任务时：

1. **每个任务新建独立分支**，从最新的 `main` 拉出，命名格式：
   - `feat/<简述>`：新功能
   - `fix/<简述>`：Bug / 联机问题修复
   - `chore/<简述>`：脚本、文档、杂项
2. 在各自分支上开发、提交并推送到远程同名分支，每次提交照样执行第 2、4 节的规则。
3. **合并前必须由一个独立的审核 Agent 审核**：
   - 审核 Agent 不能是该分支的开发 Agent，要用全新的上下文启动；
   - 审核范围：`git diff main...<分支>` 的全部改动，按第 4 节清单逐项检查功能完整性和联机正确性，同时检查和 `main` 上其他已合并改动之间的冲突或回归；
   - 审核 Agent 给出明确结论：**通过** / **需修改**（附具体问题和位置）；
   - 结论是“需修改”时，开发 Agent 修复后重新提交审核，直到通过。
4. 审核通过后再合并到 `main`：先把分支 rebase 或合并到最新 `main` 并解决冲突，然后合并，合并后推送 `main` 到远程。
5. 合并完成后，确认 `main` 上的 CHANGELOG 条目完整、没有因冲突丢失，然后删除已合并的本地和远程分支。

单个任务的小改动可以直接在 `main` 上开发，但仍需遵守第 2、4、5 节。
