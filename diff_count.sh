#!/bin/bash

# 统计指定文件夹中所有 git 仓库当前分支的提交更改行数
# 用法: ./diff_count.sh <目标文件夹路径>

if [ -z "$1" ]; then
    echo "用法: $0 <目标文件夹路径>"
    echo "示例: $0 /path/to/folder"
    exit 1
fi

TARGET_DIR="$1"

if [ ! -d "$TARGET_DIR" ]; then
    echo "错误: 目录 '$TARGET_DIR' 不存在"
    exit 1
fi

# 检查是否为 git 仓库
cd "$TARGET_DIR" || exit 1
if ! git rev-parse --git-dir >/dev/null 2>&1; then
    echo "错误: '$TARGET_DIR' 不是一个 git 仓库"
    exit 1
fi

# 获取当前分支名
branch=$(git branch --show-current 2>/dev/null)
if [ -z "$branch" ]; then
    branch="HEAD"
fi

echo "========================================"
echo "仓库: $TARGET_DIR"
echo "分支: $branch"
echo "========================================"
echo ""

# 获取所有提交并显示带编号的列表
echo "提交列表 (从新到旧):"
echo "----------------------------------------"

# 将提交存入数组
commits=()
while IFS= read -r line; do
    commits+=("$line")
done < <(git log --pretty=format:"%h|%s|%cr" --date=short)

total_commits=${#commits[@]}

if [ "$total_commits" -eq 0 ]; then
    echo "没有找到任何提交"
    exit 1
fi

# 显示提交列表
for i in "${!commits[@]}"; do
    num=$((i + 1))
    IFS='|' read -r hash subject date <<< "${commits[$i]}"
    # 截断过长的提交信息
    if [ ${#subject} -gt 50 ]; then
        subject="${subject:0:47}..."
    fi
    printf "%4d) %s - %-50s (%s)\n" "$num" "$hash" "$subject" "$date"
done

echo "----------------------------------------"
echo "总提交数: $total_commits"
echo ""
echo "请输入起始提交编号 (1-$total_commits)，或直接回车统计所有提交:"
read -r selection

# 处理用户输入
if [ -z "$selection" ]; then
    # 统计所有提交
    start_index=0
    range_desc="所有提交 (1-$total_commits)"
    log_range=""
    commit_count=$total_commits
else
    # 验证输入
    if ! [[ "$selection" =~ ^[0-9]+$ ]]; then
        echo "错误: 请输入有效的数字"
        exit 1
    fi

    if [ "$selection" -lt 1 ] || [ "$selection" -gt "$total_commits" ]; then
        echo "错误: 编号必须在 1 到 $total_commits 之间"
        exit 1
    fi

    start_index=$((selection - 1))
    IFS='|' read -r start_hash _ _ <<< "${commits[$start_index]}"

    if [ "$selection" -eq 1 ]; then
        # 选择第一个（最新）提交，只统计这一个
        range_desc="仅最新提交 (#1)"
        log_range="$start_hash^..$start_hash"
        commit_count=1
    else
        # 从选择的提交到最新
        range_desc="从 #$selection ($start_hash) 到最新 (#1)"
        log_range="${start_hash}^..HEAD"
        commit_count=$selection
    fi
fi

echo ""
echo "========================================"
echo "统计范围: $range_desc"
echo "统计提交数: $commit_count"
echo "----------------------------------------"

# 使用 git log --numstat 高效统计
if [ -n "$log_range" ]; then
    stats=$(git log --numstat --format="" "$log_range" 2>/dev/null | awk '
        NF==3 && $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ {
            add += $1
            del += $2
        }
        END {
            print add, del
        }
    ')
else
    stats=$(git log --numstat --format="" 2>/dev/null | awk '
        NF==3 && $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ {
            add += $1
            del += $2
        }
        END {
            print add, del
        }
    ')
fi

additions=$(echo "$stats" | awk '{print $1}')
deletions=$(echo "$stats" | awk '{print $2}')

[ -z "$additions" ] && additions=0
[ -z "$deletions" ] && deletions=0

echo "添加行数: +$additions"
echo "删除行数: -$deletions"
echo "净更改:   $((additions - deletions))"
echo "========================================"
