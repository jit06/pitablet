#!/bin/bash

##########################################################################
# Usage
##########################################################################
if [ $# -lt 2 ]; then
    echo "Usage: $0 <source> <destination> [total] [newer] [month_newer] [month_old]"
    exit 1
fi


##########################################################################
# Globals
##########################################################################
# set values from mandatory params
SRC="$1"
DEST="$2"

# set default values depending on params
TOTAL=${3:-50}
RECENT_COUNT=${4:-30}
RECENT_MONTHS=${5:-6}
OLD_MONTHS=${6:-12}

# where cached index and last scan date are stored
INDEX_DIR="$HOME"
INDEX_FILE="$INDEX_DIR/_index.txt"
LASTSCAN="$INDEX_DIR/_last_scan.txt"


##########################################################################
# Functions
##########################################################################
# Index builder
rebuild_index() {
    echo "Building jpg images index..."
    
    echo "" > "$INDEX_FILE"
    find "$SRC" \
        -type d \( \
            -path "$SRC/temp" -o \
            -path "$SRC/test" -o \
            -path "$SRC/archive" \
        \) -prune -o \
        -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) -print | while read -r file; do
            ts=$(stat -c %Y "$file" 2>/dev/null)
            echo "$ts|$file" >> "$INDEX_FILE"
    done

    date +%s > "$LASTSCAN"
    echo "Index has been rebuilt ("$(wc -l < $INDEX_FILE)" indexed images)."
}


# copy images with Landscape orientation only
copy_with_orientation_check() {
    local list="$1"
    local needed="$2"
    local count=0

    while read -r file; do
        [ -z "$file" ] && continue

	orientation=$(exiftool -s -s -s -Orientation "$file" 2>/dev/null)

	if [[ "$orientation" == *"Horizontal"* ]]; then
            cp "$file" "$DEST/"
            count=$((count + 1))
        fi

        [ $count -ge $needed ] && break
    done <<< "$list"
}


##########################################################################
# Main logic
##########################################################################

# Check wether index need to be rebuilt (new file detected or no index file)
needs_rebuild=0

if [ ! -f "$INDEX_FILE" ] || [ ! -f "$LASTSCAN" ]; then
    needs_rebuild=1
else
    last_scan_ts=$(cat "$LASTSCAN")
    last_scan_date=$(date -d @"$last_scan_ts" +"%Y-%m-%d %H:%M:%S")

    # search at least one file newer than the latest scan date
    new_files=$(find "$SRC" -type f -newermt "$last_scan_date" -print -quit 2>/dev/null)

    if [ -n "$new_files" ]; then
        needs_rebuild=1
    fi
fi

if [ $needs_rebuild -eq 1 ]; then
    echo "Index has to be (re)built"
    rebuild_index
else
    echo "Index not updated - no new images detected"
fi

# Photos selection
now=$(date +%s)
recent_cutoff=$((now - RECENT_MONTHS*30*24*3600))
old_cutoff=$((now - OLD_MONTHS*30*24*3600))

mapfile -t recent_list < <(awk -F'|' -v rc="$recent_cutoff" '$1 >= rc {print $2}' "$INDEX_FILE")
mapfile -t old_list    < <(awk -F'|' -v oc="$old_cutoff" '$1 <= oc {print $2}' "$INDEX_FILE")

# creating random images list
recent_candidates=$(printf "%s\n" "${recent_list[@]}" | shuf -n "$RECENT_COUNT" 2>/dev/null)
old_needed=$((TOTAL - RECENT_COUNT))
old_candidates=$(printf "%s\n" "${old_list[@]}" | shuf -n "$old_needed" 2>/dev/null)

# clean-up the destination before copy new images
rm -f "$DEST"/*

#echo "copie newer images..."
copy_with_orientation_check "$recent_candidates" "$RECENT_COUNT"

#echo "copy old images..."
copy_with_orientation_check "$old_candidates" "$old_needed"

echo "Done. Number of copied photos : $(ls "$DEST" | wc -l)"
