#!/bin/bash

# 统计指定文件夹中所有 git 仓库当前分支的全部提交更改行数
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

    # 获取当前分支的提交数量
    commit_count=$(git rev-list --count HEAD 2>/dev/null)
    if [ -z "$commit_count" ] || [ "$commit_count" -eq 0 ]; then
        continue
    fi

    echo "========================================"
    echo "仓库: $repo_dir"
    echo "分支: $branch"
    echo "提交数: $commit_count"
    echo "----------------------------------------"

    repo_additions=0
    repo_deletions=0

    # 遍历当前分支的每一个提交，统计更改
    git log --pretty=format:"%H" | while read commit_hash; do
        # 获取该提交的统计信息
        stats=$(git show --stat --format="" "$commit_hash" 2>/dev/null | tail -1)

        if [ -n "$stats" ]; then
            additions=$(echo "$stats" | grep -oE '[0-9]+ insertion' | grep -oE '[0-9]+')
            deletions=$(echo "$stats" | grep -oE '[0-9]+ deletion' | grep -oE '[0-9]+')
            [ -z "$additions" ] && additions=0
            [ -z "$deletions" ] && deletions=0

            echo "$additions $deletions"
        fi
    done | awk '{add+=$1; del+=$2} END {print add, del}' | read repo_additions repo_deletions

    # 使用 git log --numstat 更高效地统计
    stats=$(git log --numstat --format="" 2>/dev/null | awk '
        NF==3 && $1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/ {
            add += $1
            del += $2
        }
        END {
            print add, del
        }
    ')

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
