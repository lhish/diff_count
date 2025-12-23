#!/bin/bash

# 统计指定文件夹中所有 git 仓库当前分支的提交更改行数
# 用法: ./diff_count.sh <目标文件夹路径> [起始提交]
#
# 起始提交可以是:
#   - commit hash (完整或简写)
#   - 分支名
#   - 标签名
#   - HEAD~N (从HEAD往前N个提交)
#   - 不指定则统计所有提交

if [ -z "$1" ]; then
    echo "用法: $0 <目标文件夹路径> [起始提交]"
    echo ""
    echo "示例:"
    echo "  $0 /path/to/folder              # 统计所有提交"
    echo "  $0 /path/to/folder abc123       # 从 abc123 提交开始统计"
    echo "  $0 /path/to/folder HEAD~10      # 统计最近 10 个提交"
    echo "  $0 /path/to/folder v1.0.0       # 从 v1.0.0 标签开始统计"
    exit 1
fi

TARGET_DIR="$1"
START_COMMIT="$2"

if [ ! -d "$TARGET_DIR" ]; then
    echo "错误: 目录 '$TARGET_DIR' 不存在"
    exit 1
fi

total_additions=0
total_deletions=0
total_commits=0
repo_count=0

# 查找所有 git 仓库
for git_dir in $(find "$TARGET_DIR" -type d -name ".git" 2>/dev/null); do
    repo_dir=$(dirname "$git_dir")
    cd "$repo_dir" || continue

    # 获取当前分支名
    branch=$(git branch --show-current 2>/dev/null)
    if [ -z "$branch" ]; then
        branch="HEAD"
    fi

    # 构建 git log 的范围参数
    if [ -n "$START_COMMIT" ]; then
        # 验证起始提交是否有效
        if ! git rev-parse "$START_COMMIT" >/dev/null 2>&1; then
            echo "警告: 仓库 $repo_dir 中找不到提交 '$START_COMMIT'，跳过"
            continue
        fi
        log_range="${START_COMMIT}..HEAD"
        commit_count=$(git rev-list --count "$log_range" 2>/dev/null)
        range_desc="从 $START_COMMIT 到 HEAD"
    else
        log_range=""
        commit_count=$(git rev-list --count HEAD 2>/dev/null)
        range_desc="所有提交"
    fi

    if [ -z "$commit_count" ] || [ "$commit_count" -eq 0 ]; then
        if [ -n "$START_COMMIT" ]; then
            echo "警告: 仓库 $repo_dir 范围内没有提交，跳过"
        fi
        continue
    fi

    echo "========================================"
    echo "仓库: $repo_dir"
    echo "分支: $branch"
    echo "范围: $range_desc"
    echo "提交数: $commit_count"
    echo "----------------------------------------"

    repo_additions=0
    repo_deletions=0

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

    repo_additions=$(echo "$stats" | awk '{print $1}')
    repo_deletions=$(echo "$stats" | awk '{print $2}')

    [ -z "$repo_additions" ] && repo_additions=0
    [ -z "$repo_deletions" ] && repo_deletions=0

    echo "添加行数: +$repo_additions"
    echo "删除行数: -$repo_deletions"
    echo ""

    total_additions=$((total_additions + repo_additions))
    total_deletions=$((total_deletions + repo_deletions))
    total_commits=$((total_commits + commit_count))
    repo_count=$((repo_count + 1))
done

echo "========================================"
echo "总计统计:"
echo "  扫描仓库数: $repo_count"
echo "  总提交数:   $total_commits"
echo "  总添加行数: +$total_additions"
echo "  总删除行数: -$total_deletions"
echo "  净更改行数: $((total_additions - total_deletions))"
echo "========================================"
