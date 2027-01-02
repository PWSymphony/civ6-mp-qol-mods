#!/usr/bin/env bash
# =============================================================================
# Civilization VI MP_QoL_Pack — macOS Steam Workshop 发布 / 打包 / 本地安装脚本
#
# 功能：
#   1. 解析并校验 MP_QoL_Pack/MP_QoL_Pack.modinfo 中声明的全部文件完整性
#   2. 构建干净的暂存目录 steam_publish/content/（剔除 .DS_Store / ._* / .log 等）
#   3. 可选：打包离线分发 ZIP（--package-zip）、安装到本地文明6 Mods 目录（--install-local）
#   4. 生成 steam_publish/workshop.vdf 并调用 SteamCMD 上传/更新到 Steam 创意工坊
#
# 示例：
#   ./scripts/publish_steam.sh -u "你的Steam账号" -m "v1.2: 修复海克斯文本与逻辑问题"
#   ./scripts/publish_steam.sh --dry-run
#   ./scripts/publish_steam.sh --skip-upload --package-zip --install-local
# =============================================================================

set -euo pipefail

# 防止 macOS tar/zip 生成 ._* AppleDouble 资源分叉文件
export COPYFILE_DISABLE=1

APP_ID="289070" # Sid Meier's Civilization VI
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
MOD_DIR_NAME="MP_QoL_Pack"
MOD_SOURCE_DIR="${REPO_ROOT}/${MOD_DIR_NAME}"
MODINFO_PATH="${MOD_SOURCE_DIR}/MP_QoL_Pack.modinfo"
PUBLISH_ROOT="${REPO_ROOT}/steam_publish"
WORKSHOP_DESC_PATH="${REPO_ROOT}/WORKSHOP_DESCRIPTION.md"
DEFAULT_PREVIEW_FILE="${REPO_ROOT}/assets/workshop_preview.jpg"
STAGING_CONTENT_DIR="${PUBLISH_ROOT}/content"
VDF_PATH="${PUBLISH_ROOT}/workshop.vdf"

# 默认参数
STEAM_USER=""
PUBLISHED_FILE_ID="3863402268"
CHANGE_NOTE=""
PREVIEW_FILE=""
TITLE=""
DESCRIPTION=""
VISIBILITY=""
STEAMCMD_PATH=""
SYNC_METADATA=1
WITH_PREVIEW=0
NO_PREVIEW=0
PACKAGE_ZIP=0
INSTALL_LOCAL=0
SKIP_UPLOAD=0
DRY_RUN=0

# 终端颜色（非 TTY 时自动关闭）
if [[ -t 1 ]]; then
    C_CYAN=$'\033[0;36m'
    C_GREEN=$'\033[0;32m'
    C_YELLOW=$'\033[0;33m'
    C_RED=$'\033[0;31m'
    C_GRAY=$'\033[0;90m'
    C_RESET=$'\033[0m'
else
    C_CYAN="" C_GREEN="" C_YELLOW="" C_RED="" C_GRAY="" C_RESET=""
fi

write_section() {
    printf "\n%s=== %s ===%s\n" "${C_CYAN}" "$1" "${C_RESET}"
}

die() {
    printf "\n%s=== 发布失败 ===%s\n" "${C_RED}" "${C_RESET}" >&2
    printf "%s[失败] %s%s\n" "${C_RED}" "$1" "${C_RESET}" >&2
    exit 1
}

usage() {
    cat <<'EOF'
用法: ./scripts/publish_steam.sh [选项]

常用选项:
  -u, --steam-user <账号>       Steam 登录账号名（不是昵称；省略时交互输入）
  -m, --change-note <日志>      本次更新日志 ChangeNote（省略时交互输入）
  -i, --published-file-id <ID>  创意工坊条目 ID（默认: 3863402268；传 0 创建全新条目）
  -p, --preview-file <路径>     指定并上传封面图（须为 PNG/JPG/GIF 且 < 1MB）
      --with-preview            使用默认封面图 assets/workshop_preview.jpg 上传（默认不上传图片）
      --no-preview              不上传封面图（默认行为，保留工坊现有封面）
      --sync-metadata           更新已有条目时同步标题与说明（默认已开启，保留参数以兼容）
      --no-sync-metadata        跳过更新创意工坊标题与说明
      --title <标题>            手动指定创意工坊标题
      --description <简介>      手动指定创意工坊简介（默认读取 WORKSHOP_DESCRIPTION.md）
      --visibility <0|1|2>      设置可见性（0=公开, 1=仅好友, 2=隐藏）
      --steamcmd <路径>         手动指定 steamcmd 可执行文件路径
      --package-zip             打包离线分发 ZIP 到 steam_publish/
      --install-local           安装到本地 macOS 文明 6 Mods 目录
      --skip-upload             跳过 Steam 上传（常与 --package-zip / --install-local 联用）
      --dry-run                 仅校验文件、构建暂存目录并预览 VDF，不执行上传
  -h, --help                    显示此帮助信息

示例:
  # 直接更新 Steam 创意工坊（默认不上传封面图，保留工坊现有封面）
  ./scripts/publish_steam.sh -u "your_steam_login" -m "v1.2: 修复海克斯本地化与玩法 Bug"

  # 同时上传默认封面图 assets/workshop_preview.jpg
  ./scripts/publish_steam.sh -u "your_steam_login" --with-preview -m "v1.2: 更新封面"

  # 仅校验并预览 workshop.vdf（不上传）
  ./scripts/publish_steam.sh --dry-run

  # 不上传，生成离线 ZIP 并安装到本地文明 6 Mods 目录
  ./scripts/publish_steam.sh --skip-upload --package-zip --install-local
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -u|--steam-user)
            [[ $# -ge 2 ]] || die "$1 需要参数"
            STEAM_USER="$2"; shift 2 ;;
        -i|--published-file-id)
            [[ $# -ge 2 ]] || die "$1 需要参数"
            PUBLISHED_FILE_ID="$2"; shift 2 ;;
        -m|--change-note)
            [[ $# -ge 2 ]] || die "$1 需要参数"
            CHANGE_NOTE="$2"; shift 2 ;;
        -p|--preview-file)
            [[ $# -ge 2 ]] || die "$1 需要参数"
            PREVIEW_FILE="$2"; shift 2 ;;
        --title)
            [[ $# -ge 2 ]] || die "$1 需要参数"
            TITLE="$2"; shift 2 ;;
        --description)
            [[ $# -ge 2 ]] || die "$1 需要参数"
            DESCRIPTION="$2"; shift 2 ;;
        --visibility)
            [[ $# -ge 2 ]] || die "$1 需要参数"
            [[ "$2" =~ ^[012]$ ]] || die "--visibility 仅支持 0（公开）、1（仅好友）、2（隐藏）"
            VISIBILITY="$2"; shift 2 ;;
        --steamcmd)
            [[ $# -ge 2 ]] || die "$1 需要参数"
            STEAMCMD_PATH="$2"; shift 2 ;;
        --sync-metadata)
            SYNC_METADATA=1; shift ;;
        --no-sync-metadata)
            SYNC_METADATA=0; shift ;;
        --with-preview)
            WITH_PREVIEW=1; NO_PREVIEW=0; shift ;;
        --no-preview)
            NO_PREVIEW=1; WITH_PREVIEW=0; PREVIEW_FILE=""; shift ;;
        --package-zip)
            PACKAGE_ZIP=1; shift ;;
        --install-local)
            INSTALL_LOCAL=1; shift ;;
        --skip-upload)
            SKIP_UPLOAD=1; shift ;;
        --dry-run)
            DRY_RUN=1; shift ;;
        -h|--help)
            usage; exit 0 ;;
        *)
            die "未知参数: $1（运行 $0 --help 查看用法）" ;;
    esac
done

command -v python3 >/dev/null 2>&1 || die "未找到 python3，请先安装 Python 3（macOS 自带或通过 Homebrew 安装）。"

copy_clean_mod_tree() {
    local src="$1"
    local dst="$2"
    rm -rf "${dst}"
    mkdir -p "${dst}"
    rsync -a --delete \
        --exclude='.DS_Store' \
        --exclude='._*' \
        --exclude='Thumbs.db' \
        --exclude='desktop.ini' \
        --exclude='.git' \
        --exclude='.git/' \
        --exclude='*.tmp' \
        --exclude='*.log' \
        "${src}/" "${dst}/"
    find "${dst}" -type f | wc -l | tr -d ' '
}

resolve_steamcmd() {
    if [[ -n "${STEAMCMD_PATH}" ]]; then
        [[ -x "${STEAMCMD_PATH}" ]] || die "指定的 --steamcmd 路径不存在或不可执行: ${STEAMCMD_PATH}"
        echo "${STEAMCMD_PATH}"
        return 0
    fi

    if command -v steamcmd >/dev/null 2>&1; then
        command -v steamcmd
        return 0
    fi

    local candidates=(
        "/opt/homebrew/bin/steamcmd"
        "/usr/local/bin/steamcmd"
        "${PUBLISH_ROOT}/steamcmd/steamcmd.sh"
        "${HOME}/steamcmd/steamcmd.sh"
    )
    local c
    for c in "${candidates[@]}"; do
        if [[ -x "${c}" ]]; then
            echo "${c}"
            return 0
        fi
    done

    printf "%s未在系统中找到 steamcmd。%s\n" "${C_YELLOW}" "${C_RESET}" >&2
    if command -v brew >/dev/null 2>&1; then
        read -r -p "是否通过 Homebrew 安装 steamcmd（brew install --cask steamcmd）？[Y/n] " ans
        if [[ -z "${ans}" || "${ans}" =~ ^[Yy]([Ee][Ss])?$ ]]; then
            brew install --cask steamcmd >&2
            if command -v steamcmd >/dev/null 2>&1; then
                command -v steamcmd
                return 0
            elif [[ -x "/opt/homebrew/bin/steamcmd" ]]; then
                echo "/opt/homebrew/bin/steamcmd"
                return 0
            elif [[ -x "/usr/local/bin/steamcmd" ]]; then
                echo "/usr/local/bin/steamcmd"
                return 0
            fi
        fi
    fi

    read -r -p "是否自动从 Valve 官方下载 macOS SteamCMD 到 steam_publish/steamcmd/ ？[Y/n] " ans2
    if [[ -n "${ans2}" && ! "${ans2}" =~ ^[Yy]([Ee][Ss])?$ ]]; then
        die "未找到 steamcmd，已取消上传。请先执行 'brew install --cask steamcmd' 或通过 --steamcmd 指定路径。"
    fi

    local steamcmd_dir="${PUBLISH_ROOT}/steamcmd"
    local steamcmd_tgz="${PUBLISH_ROOT}/steamcmd_osx.tar.gz"
    mkdir -p "${steamcmd_dir}"
    printf "%s正在下载 Valve 官方 macOS SteamCMD...%s\n" "${C_CYAN}" "${C_RESET}" >&2
    curl -fsSL "https://steamcdn-a.akamaihd.net/client/installer/steamcmd_osx.tar.gz" -o "${steamcmd_tgz}"
    tar -xzf "${steamcmd_tgz}" -C "${steamcmd_dir}"
    rm -f "${steamcmd_tgz}"

    local downloaded_sh="${steamcmd_dir}/steamcmd.sh"
    [[ -x "${downloaded_sh}" ]] || die "SteamCMD 解压后未找到可执行脚本: ${downloaded_sh}"
    printf "%sSteamCMD 已就绪: %s%s\n" "${C_GREEN}" "${downloaded_sh}" "${C_RESET}" >&2
    echo "${downloaded_sh}"
}

# =============================================================================
# 1. 校验整合包文件与元数据
# =============================================================================
write_section "1. 校验整合包文件与元数据"

[[ -f "${MODINFO_PATH}" ]] || die "未找到 modinfo 文件: ${MODINFO_PATH}"

META_JSON="$(python3 - "${MODINFO_PATH}" "${MOD_SOURCE_DIR}" "${WORKSHOP_DESC_PATH}" <<'PY'
import json, os, re, sys, xml.etree.ElementTree as ET

modinfo_path, mod_dir, workshop_md_path = sys.argv[1], sys.argv[2], sys.argv[3]
tree = ET.parse(modinfo_path)
root = tree.getroot()

mod_uuid = root.attrib.get("id", "")
mod_version = (root.attrib.get("version") or "1.0").strip()

def strip_civ_tags(text):
    if not text:
        return ""
    text = re.sub(r"\[COLOR:[^\]]+\]", "", text)
    text = text.replace("[ENDCOLOR]", "").replace("[NEWLINE]", "\n")
    return text.strip()

loc_title = ""
loc_desc = ""
for tnode in root.findall("./LocalizedText/Text"):
    tid = tnode.attrib.get("id", "")
    zh = tnode.find("zh_Hans_CN")
    val = strip_civ_tags(zh.text if zh is not None else "")
    if tid == "LOC_MPPACK_NAME":
        loc_title = val
    elif tid == "LOC_MPPACK_DESCRIPTION":
        loc_desc = val

workshop_desc = ""
if workshop_md_path and os.path.isfile(workshop_md_path):
    with open(workshop_md_path, "r", encoding="utf-8") as wf:
        raw_md = wf.read()
    m = re.search(r"```bbcode\r?\n(.*?)\r?\n```", raw_md, re.S)
    if m:
        workshop_desc = m.group(1).strip()

default_desc = workshop_desc if workshop_desc else loc_desc
default_desc_source = "WORKSHOP_DESCRIPTION.md" if workshop_desc else "MP_QoL_Pack.modinfo (回退)"

declared = []
missing = []
for fnode in root.findall("./Files/File"):
    rel = (fnode.text or "").strip()
    if not rel:
        continue
    declared.append(rel)
    full = os.path.join(mod_dir, rel.replace("\\", "/"))
    if not os.path.isfile(full):
        missing.append(rel)

print(json.dumps({
    "uuid": mod_uuid,
    "version": mod_version,
    "title": loc_title,
    "desc": default_desc,
    "desc_source": default_desc_source,
    "declared_count": len(declared),
    "missing": missing,
}, ensure_ascii=False))
PY
)"

MOD_UUID="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["uuid"])' "${META_JSON}")"
MOD_VERSION="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["version"])' "${META_JSON}")"
LOC_TITLE="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["title"])' "${META_JSON}")"
LOC_DESC="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["desc"])' "${META_JSON}")"
DESC_SOURCE="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["desc_source"])' "${META_JSON}")"
DECLARED_COUNT="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["declared_count"])' "${META_JSON}")"
MISSING_COUNT="$(python3 -c 'import json,sys; print(len(json.loads(sys.argv[1])["missing"]))' "${META_JSON}")"

if [[ "${MISSING_COUNT}" -gt 0 ]]; then
    printf "%s发现 MP_QoL_Pack.modinfo 中声明但缺失的文件:%s\n" "${C_RED}" "${C_RESET}" >&2
    python3 -c 'import json,sys; [print("  -", f) for f in json.loads(sys.argv[1])["missing"]]' "${META_JSON}" >&2
    die "整合包文件完整性校验失败（缺失 ${MISSING_COUNT} 个文件），已中止发布。"
fi

echo "Mod 名称  : ${LOC_TITLE}"
echo "Mod UUID  : ${MOD_UUID}"
echo "Mod 版本  : v${MOD_VERSION}"
printf "%s校验文件  : %s 个（全部存在）%s\n" "${C_GREEN}" "${DECLARED_COUNT}" "${C_RESET}"

# =============================================================================
# 2. 准备干净的发布暂存目录
# =============================================================================
write_section "2. 准备干净的发布暂存目录"
mkdir -p "${PUBLISH_ROOT}"
COPIED_FILES="$(copy_clean_mod_tree "${MOD_SOURCE_DIR}" "${STAGING_CONTENT_DIR}")"
printf "%s已复制 %s 个文件到: %s%s\n" "${C_GREEN}" "${COPIED_FILES}" "${STAGING_CONTENT_DIR}" "${C_RESET}"

# 可选：离线分发 ZIP 打包
if [[ "${PACKAGE_ZIP}" -eq 1 ]]; then
    write_section "离线分发 ZIP 打包"
    ZIP_STAGE_ROOT="${PUBLISH_ROOT}/zip_stage"
    ZIP_MOD_DIR="${ZIP_STAGE_ROOT}/${MOD_DIR_NAME}"
    copy_clean_mod_tree "${STAGING_CONTENT_DIR}" "${ZIP_MOD_DIR}" >/dev/null
    ZIP_PATH="${PUBLISH_ROOT}/${MOD_DIR_NAME}_v${MOD_VERSION}.zip"
    rm -f "${ZIP_PATH}"
    (cd "${ZIP_STAGE_ROOT}" && zip -qr -X "${ZIP_PATH}" "${MOD_DIR_NAME}")
    rm -rf "${ZIP_STAGE_ROOT}"
    printf "%s已生成离线分发包: %s%s\n" "${C_GREEN}" "${ZIP_PATH}" "${C_RESET}"
    printf "%s队友解压后直接放入: ~/Library/Application Support/Sid Meier's Civilization VI/Mods/%s\n" "${C_GRAY}" "${C_RESET}"
fi

# 可选：安装到本地 macOS 文明 6 Mods 目录
if [[ "${INSTALL_LOCAL}" -eq 1 ]]; then
    write_section "安装到本地文明 6 Mods 目录"
    CIV_MODS_ROOT="${HOME}/Library/Application Support/Sid Meier's Civilization VI/Mods"
    if [[ ! -d "${CIV_MODS_ROOT}" && -d "${HOME}/Library/Application Support/Civilization VI/Mods" ]]; then
        CIV_MODS_ROOT="${HOME}/Library/Application Support/Civilization VI/Mods"
    fi
    LOCAL_MOD_DIR="${CIV_MODS_ROOT}/${MOD_DIR_NAME}"
    mkdir -p "${CIV_MODS_ROOT}"
    INSTALLED_COUNT="$(copy_clean_mod_tree "${STAGING_CONTENT_DIR}" "${LOCAL_MOD_DIR}")"
    printf "%s已安装 %s 个文件到: %s%s\n" "${C_GREEN}" "${INSTALLED_COUNT}" "${LOCAL_MOD_DIR}" "${C_RESET}"
fi

if [[ "${SKIP_UPLOAD}" -eq 1 && "${DRY_RUN}" -eq 0 ]]; then
    printf "\n%s已按要求跳过 Steam Workshop 上传（--skip-upload）。%s\n" "${C_YELLOW}" "${C_RESET}"
    printf "%s[成功] 本地操作已完成。%s\n" "${C_GREEN}" "${C_RESET}"
    exit 0
fi

# =============================================================================
# 3. 校验封面图并生成 Steam Workshop VDF 配置
# =============================================================================
write_section "3. 生成 Steam Workshop VDF 配置"

RESOLVED_PREVIEW=""
if [[ "${NO_PREVIEW}" -eq 0 ]]; then
    PREVIEW_CANDIDATE="${PREVIEW_FILE}"
    if [[ -z "${PREVIEW_CANDIDATE}" && "${WITH_PREVIEW}" -eq 1 && -f "${DEFAULT_PREVIEW_FILE}" ]]; then
        PREVIEW_CANDIDATE="${DEFAULT_PREVIEW_FILE}"
    fi
    if [[ -n "${PREVIEW_CANDIDATE}" ]]; then
        [[ -f "${PREVIEW_CANDIDATE}" ]] || die "封面图文件不存在: ${PREVIEW_CANDIDATE}"
        RESOLVED_PREVIEW="$(python3 - "${PREVIEW_CANDIDATE}" <<'PY'
import os, sys
p = os.path.abspath(sys.argv[1])
ext = os.path.splitext(p)[1].lower()
if ext not in (".png", ".jpg", ".jpeg", ".gif"):
    sys.stderr.write(f"Steam 创意工坊封面图仅支持 .png / .jpg / .jpeg / .gif，当前为: {ext}\n")
    sys.exit(1)
size = os.path.getsize(p)
if size > 1048576:
    sys.stderr.write(f"Steam 创意工坊封面图必须小于 1 MB（当前 {size / 1048576:.2f} MB），否则会触发 LegacyCloud/Limit Exceeded 报错。\n")
    sys.exit(1)
print(p)
PY
        )" || exit 1
    fi
fi

IS_NEW_ITEM=0
EFFECTIVE_PUBLISHED_ID="${PUBLISHED_FILE_ID}"
if [[ -z "${EFFECTIVE_PUBLISHED_ID}" || "${EFFECTIVE_PUBLISHED_ID}" == "0" ]]; then
    IS_NEW_ITEM=1
    EFFECTIVE_PUBLISHED_ID="0"
fi

if [[ -z "${CHANGE_NOTE}" ]]; then
    DEFAULT_NOTE="Release v${MOD_VERSION} ($(date '+%Y-%m-%d'))"
    if [[ "${DRY_RUN}" -eq 1 ]]; then
        CHANGE_NOTE="${DEFAULT_NOTE}"
    else
        read -r -p "请输入本次更新日志 ChangeNote（直接回车默认: ${DEFAULT_NOTE}）: " INPUT_NOTE
        CHANGE_NOTE="${INPUT_NOTE:-${DEFAULT_NOTE}}"
    fi
fi

EFFECTIVE_VISIBILITY="${VISIBILITY}"
if [[ "${IS_NEW_ITEM}" -eq 1 && -z "${EFFECTIVE_VISIBILITY}" ]]; then
    EFFECTIVE_VISIBILITY="0"
fi

EFFECTIVE_TITLE=""
if [[ -n "${TITLE}" ]]; then
    EFFECTIVE_TITLE="${TITLE}"
elif [[ "${IS_NEW_ITEM}" -eq 1 || "${SYNC_METADATA}" -eq 1 ]]; then
    EFFECTIVE_TITLE="${LOC_TITLE}"
fi

EFFECTIVE_DESC=""
if [[ -n "${DESCRIPTION}" ]]; then
    EFFECTIVE_DESC="${DESCRIPTION}"
elif [[ "${IS_NEW_ITEM}" -eq 1 || "${SYNC_METADATA}" -eq 1 ]]; then
    EFFECTIVE_DESC="${LOC_DESC}"
fi

python3 - "${VDF_PATH}" "${APP_ID}" "${EFFECTIVE_PUBLISHED_ID}" "${STAGING_CONTENT_DIR}" \
    "${RESOLVED_PREVIEW}" "${EFFECTIVE_VISIBILITY}" "${EFFECTIVE_TITLE}" "${EFFECTIVE_DESC}" "${CHANGE_NOTE}" <<'PY'
import sys

(vdf_path, app_id, pub_id, content_dir, preview, vis, title, desc, note) = sys.argv[1:10]

def esc(v: str) -> str:
    return (
        v.replace("\\", "\\\\")
         .replace('"', '\\"')
         .replace("\r\n", "\n")
         .replace("\r", "\n")
         .replace("\n", "\\n")
    )

lines = [
    '"workshopitem"',
    '{',
    f'\t"appid"\t\t"{esc(app_id)}"',
    f'\t"publishedfileid"\t\t"{esc(pub_id)}"',
    f'\t"contentfolder"\t\t"{esc(content_dir.rstrip("/"))}"',
]
if preview:
    lines.append(f'\t"previewfile"\t\t"{esc(preview)}"')
if vis:
    lines.append(f'\t"visibility"\t\t"{esc(vis)}"')
if title:
    lines.append(f'\t"title"\t\t"{esc(title)}"')
if desc:
    lines.append(f'\t"description"\t\t"{esc(desc)}"')
lines.append(f'\t"changenote"\t\t"{esc(note)}"')
lines.append('}')

with open(vdf_path, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines) + "\n")
PY

printf "%sVDF 文件已生成: %s%s\n" "${C_GREEN}" "${VDF_PATH}" "${C_RESET}"
if [[ "${IS_NEW_ITEM}" -eq 1 ]]; then
    echo "发布模式  : 创建全新创意工坊条目"
else
    echo "发布模式  : 更新已有创意工坊条目 (PublishedFileID = ${EFFECTIVE_PUBLISHED_ID})"
fi
if [[ -z "${RESOLVED_PREVIEW}" ]]; then
    printf "%s封面图    : 跳过（默认不上传，保留创意工坊现有封面；如需上传请加 --with-preview 或 -p）%s\n" "${C_GRAY}" "${C_RESET}"
else
    echo "封面图    : ${RESOLVED_PREVIEW}"
fi
if [[ -z "${EFFECTIVE_DESC}" ]]; then
    printf "%s说明更新  : 跳过（--no-sync-metadata）%s\n" "${C_GRAY}" "${C_RESET}"
elif [[ -n "${DESCRIPTION}" ]]; then
    printf "%s说明更新  : 已启用（手动指定 --description，%s 字符）%s\n" "${C_GREEN}" "${#EFFECTIVE_DESC}" "${C_RESET}"
else
    printf "%s说明更新  : 已启用（%s，%s 字符）%s\n" "${C_GREEN}" "${DESC_SOURCE}" "${#EFFECTIVE_DESC}" "${C_RESET}"
fi

if [[ "${DRY_RUN}" -eq 1 ]]; then
    write_section "DryRun 预览（未实际上传）"
    cat "${VDF_PATH}"
    printf "%s[成功] DryRun 预览完成（未实际上传）。%s\n" "${C_GREEN}" "${C_RESET}"
    exit 0
fi

# =============================================================================
# 4. 调用 SteamCMD 上传到 Steam 创意工坊
# =============================================================================
write_section "4. 调用 SteamCMD 上传到 Steam 创意工坊"

RESOLVED_STEAMCMD="$(resolve_steamcmd)"

if [[ -z "${STEAM_USER}" ]]; then
    read -r -p "请输入 Steam 登录账号名（不是昵称）: " STEAM_USER
    [[ -n "${STEAM_USER}" ]] || die "Steam 登录账号不能为空。"
fi

printf "%s即将启动 SteamCMD（如需输入密码或 Steam Guard 令牌，请按提示完成）：%s\n" "${C_CYAN}" "${C_RESET}"
echo "  SteamCMD : ${RESOLVED_STEAMCMD}"
echo "  账号     : ${STEAM_USER}"
echo "  VDF      : ${VDF_PATH}"
echo ""

set +e
"${RESOLVED_STEAMCMD}" +login "${STEAM_USER}" +workshop_build_item "${VDF_PATH}" +quit
EXIT_CODE=$?
set -e

if [[ "${EXIT_CODE}" -ne 0 ]]; then
    write_section "发布失败"
    printf "%s[失败] SteamCMD 返回非零退出码 (%s)，发布失败！常见排查项：%s\n" "${C_RED}" "${EXIT_CODE}" "${C_RESET}"
    printf "%s  1. 首次发布或更新需先同意 Steam 创意工坊法律协议：%s\n" "${C_YELLOW}" "${C_RESET}"
    printf "%s     https://steamcommunity.com/sharedfiles/workshoplegalagreement%s\n" "${C_YELLOW}" "${C_RESET}"
    printf "%s  2. 若使用了 --with-preview / -p 且报 LegacyCloud / Preview 错误：请去掉封面参数跳过上传，再在创意工坊网页端手动上传 assets/workshop_preview.jpg。%s\n" "${C_YELLOW}" "${C_RESET}"
    printf "%s  3. 若报 Access Denied / Limit Exceeded：请确认当前 Steam 账号拥有《文明 6》且是 PublishedFileID (%s) 的作者。%s\n" "${C_YELLOW}" "${EFFECTIVE_PUBLISHED_ID}" "${C_RESET}"
    printf "%s  4. 若需创建全新条目，请加参数：--published-file-id 0%s\n" "${C_YELLOW}" "${C_RESET}"
    exit "${EXIT_CODE}"
fi

FINAL_ID="$(python3 - "${VDF_PATH}" "${EFFECTIVE_PUBLISHED_ID}" <<'PY'
import re, sys
p, fallback = sys.argv[1], sys.argv[2]
with open(p, "r", encoding="utf-8", errors="ignore") as f:
    m = re.search(r'"publishedfileid"\s+"(\d+)"', f.read())
print(m.group(1) if m else fallback)
PY
)"

write_section "发布完成"
printf "%s[成功] 发布成功！%s\n" "${C_GREEN}" "${C_RESET}"
printf "%sPublishedFileID : %s%s\n" "${C_GREEN}" "${FINAL_ID}" "${C_RESET}"
printf "%s创意工坊页面    : https://steamcommunity.com/sharedfiles/filedetails/?id=%s%s\n" "${C_GREEN}" "${FINAL_ID}" "${C_RESET}"
if [[ "${IS_NEW_ITEM}" -eq 1 && "${FINAL_ID}" != "0" ]]; then
    printf "%s提示：这是新创建的条目，请记下 PublishedFileID (%s) 并在 scripts/publish_steam.sh 中更新默认值。%s\n" "${C_YELLOW}" "${FINAL_ID}" "${C_RESET}"
fi
