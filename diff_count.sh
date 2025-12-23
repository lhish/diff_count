#!/bin/bash

# 统计指定文件夹中所有 git 仓库的更改行数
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

total_additions=0
total_deletions=0
repo_count=0

# 查找所有 git 仓库
find "$TARGET_DIR" -type d -name ".git" 2>/dev/null | while read git_dir; do
    repo_dir=$(dirname "$git_dir")

    # 进入仓库目录
    cd "$repo_dir" || continue

    # 获取 git diff 统计 (包括暂存和未暂存的更改)
    stats=$(git diff --shortstat 2>/dev/null)
    staged_stats=$(git diff --cached --shortstat 2>/dev/null)

    # 解析未暂存更改
    if [ -n "$stats" ]; then
        additions=$(echo "$stats" | grep -oE '[0-9]+ insertion' | grep -oE '[0-9]+' || echo 0)
        deletions=$(echo "$stats" | grep -oE '[0-9]+ deletion' | grep -oE '[0-9]+' || echo 0)
        [ -z "$additions" ] && additions=0
        [ -z "$deletions" ] && deletions=0

        echo "仓库: $repo_dir"
        echo "  未暂存 - 添加: +$additions, 删除: -$deletions"
        total_additions=$((total_additions + additions))
        total_deletions=$((total_deletions + deletions))
    fi

    # 解析暂存更改
    if [ -n "$staged_stats" ]; then
        staged_additions=$(echo "$staged_stats" | grep -oE '[0-9]+ insertion' | grep -oE '[0-9]+' || echo 0)
        staged_deletions=$(echo "$staged_stats" | grep -oE '[0-9]+ deletion' | grep -oE '[0-9]+' || echo 0)
        [ -z "$staged_additions" ] && staged_additions=0
        [ -z "$staged_deletions" ] && staged_deletions=0

        echo "  已暂存 - 添加: +$staged_additions, 删除: -$staged_deletions"
        total_additions=$((total_additions + staged_additions))
        total_deletions=$((total_deletions + staged_deletions))
    fi

    if [ -n "$stats" ] || [ -n "$staged_stats" ]; then
        repo_count=$((repo_count + 1))
        echo ""
    fi
done

# 由于使用了管道，变量在子shell中，需要重新计算
total_additions=0
total_deletions=0
repo_count=0

for git_dir in $(find "$TARGET_DIR" -type d -name ".git" 2>/dev/null); do
    repo_dir=$(dirname "$git_dir")
    cd "$repo_dir" || continue

    # 合并统计
    all_stats=$(git diff --shortstat HEAD 2>/dev/null || git diff --shortstat 2>/dev/null)

    if [ -n "$all_stats" ]; then
        additions=$(echo "$all_stats" | grep -oE '[0-9]+ insertion' | grep -oE '[0-9]+')
        deletions=$(echo "$all_stats" | grep -oE '[0-9]+ deletion' | grep -oE '[0-9]+')
        [ -z "$additions" ] && additions=0
        [ -z "$deletions" ] && deletions=0

        total_additions=$((total_additions + additions))
        total_deletions=$((total_deletions + deletions))
        repo_count=$((repo_count + 1))

        echo "仓库: $repo_dir"
        echo "  添加: +$additions 行"
        echo "  删除: -$deletions 行"
        echo ""
    fi
done

echo "========================================"
echo "总计统计:"
echo "  扫描仓库数: $repo_count"
echo "  总添加行数: +$total_additions"
echo "  总删除行数: -$total_deletions"
echo "  净更改行数: $((total_additions - total_deletions))"
echo "========================================"
