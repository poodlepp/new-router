#!/bin/bash

echo "=== Forge Remappings with Versions ==="
echo ""

# 显示 remappings
echo "📦 Remappings:"
forge remappings
echo ""

# 显示 submodule 版本
echo "🏷️  Dependency Versions:"
echo ""

git submodule status | while read -r line; do
    # 提取 commit hash, path, 和 version
    commit=$(echo "$line" | awk '{print $1}' | sed 's/^[-+ ]//')
    path=$(echo "$line" | awk '{print $2}')
    version=$(echo "$line" | sed 's/.*(\(.*\)).*/\1/')
    
    # 获取库名
    lib_name=$(basename "$path")
    
    # 尝试获取最新的 tag
    if [ -d "$path" ]; then
        cd "$path" 2>/dev/null
        latest_tag=$(git describe --tags --abbrev=0 2>/dev/null || echo "no tags")
        current_branch=$(git branch --show-current 2>/dev/null || echo "detached")
        cd - > /dev/null
        
        echo "  $lib_name"
        echo "    Commit:  ${commit:0:8}"
        echo "    Version: $version"
        echo "    Tag:     $latest_tag"
        echo "    Branch:  $current_branch"
        echo ""
    fi
done

echo "✅ Done!"
