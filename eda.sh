#!/bin/bash

# EPG Data Analyzer (eda.sh) - Linux & macOS compatible
# Version: 1.0.0
# File: eda.sh (epg-data-summary.sh)
# Usage: ./eda.sh [--grouped|-g|--version|-v] <file_or_directory_path>

VERSION="1.0.0"

# Global variables for grouped mode
GROUPED_MODE=0
TOTAL_PROGRAMMES_ALL=0
TOTAL_RATINGS_ALL=0
TOTAL_STAR_RATINGS_ALL=0
TOTAL_DUPLICATE_RATINGS=0
TOTAL_DUPLICATE_STARS=0
FILES_ANALYZED=0

# Temp files for grouped mode data collection
TEMP_DIR=$(mktemp -d 2>/dev/null || mktemp -d -t 'epg-analysis')
AGE_RATINGS_FILE="$TEMP_DIR/age_ratings.txt"
STAR_RATINGS_FILE="$TEMP_DIR/star_ratings.txt"
CHANNELS_FILE="$TEMP_DIR/channels.txt"

# Cleanup function
cleanup() {
    rm -rf "$TEMP_DIR"
}
trap cleanup EXIT

# Function to validate XML file
validate_xml() {
    local FILE="$1"

    # Basic validation: check if file is readable and contains XML-like content
    if [ ! -r "$FILE" ]; then
        echo "⚠️  Warning: Cannot read file: $FILE"
        return 1
    fi

    # Check for XML declaration or root tag in first few lines
    if ! head -n 20 "$FILE" | grep -q -E '(<\?xml|<tv|<programme)'; then
        echo "⚠️  Warning: File does not appear to be valid XML: $FILE"
        return 1
    fi

    return 0
}

# Function to analyze a single file
analyze_file() {
    local FILE="$1"
    local SHOW_DETAILS="$2"  # 1 = show full details, 0 = collect stats only

    # Validate XML before processing
    if ! validate_xml "$FILE"; then
        if [ "$SHOW_DETAILS" -eq 1 ]; then
            echo "Skipping invalid file: $(basename "$FILE")"
        fi
        return 1
    fi

    if [ "$SHOW_DETAILS" -eq 1 ]; then
        echo ""
        echo "╔════════════════════════════════════════════════════════════════════════════════╗"
        echo "║ Analyzing: $(basename "$FILE")"
        echo "╚════════════════════════════════════════════════════════════════════════════════╝"
        echo ""
    fi

    # Collect basic counts
    local TOTAL_PROGRAMMES=$(grep -c '<programme' "$FILE")
    local WITH_AGE_RATING=$(grep -c '<rating' "$FILE")
    local WITH_STAR_RATING=$(grep -c '<star-rating' "$FILE")

    # Update global counters
    TOTAL_PROGRAMMES_ALL=$((TOTAL_PROGRAMMES_ALL + TOTAL_PROGRAMMES))
    TOTAL_RATINGS_ALL=$((TOTAL_RATINGS_ALL + WITH_AGE_RATING))
    TOTAL_STAR_RATINGS_ALL=$((TOTAL_STAR_RATINGS_ALL + WITH_STAR_RATING))
    FILES_ANALYZED=$((FILES_ANALYZED + 1))

    if [ "$SHOW_DETAILS" -eq 1 ]; then
        echo "Total programs: $TOTAL_PROGRAMMES"
        echo "Programs with age rating: $WITH_AGE_RATING"
        echo "Programs with star rating: $WITH_STAR_RATING"
    fi

    # Collect data for grouped mode (append to temp files)
    if [ $GROUPED_MODE -eq 1 ]; then
        grep -A 2 '<rating' "$FILE" | grep '<value>' | sed 's/.*<value>\(.*\)<\/value>.*/\1/' >> "$AGE_RATINGS_FILE"
        grep -A 2 '<star-rating' "$FILE" | grep '<value>' | sed 's/.*<value>\(.*\)<\/value>.*/\1/' >> "$STAR_RATINGS_FILE"
        grep -o 'channel="[^"]*"' "$FILE" | sed 's/channel="//;s/"//' >> "$CHANNELS_FILE"
    fi

    if [ "$SHOW_DETAILS" -eq 1 ]; then
        # Unique channels count
        echo "Unique channels: $(grep -o 'channel="[^"]*"' "$FILE" | sort -u | wc -l | tr -d ' ')"

        echo ""
        echo "=== Age Rating Values ==="
        # Extract age rating values (BSD grep compatible) - use -A 2 to catch ratings with system attribute
        grep -A 2 '<rating' "$FILE" | grep '<value>' | sed 's/.*<value>\(.*\)<\/value>.*/\1/' | sort | uniq -c | sort -rn
    fi

    if [ "$SHOW_DETAILS" -eq 1 ]; then
        echo ""
        echo "=== Star Rating Values ==="
        # Extract star rating values - use -A 2 to catch all formats
        grep -A 2 '<star-rating' "$FILE" | grep '<value>' | sed 's/.*<value>\(.*\)<\/value>.*/\1/' | sort | uniq -c | sort -rn

        echo ""
        echo "=== Time Format Sample ==="
        # Show time format
        grep -o 'start="[^"]*"' "$FILE" | head -5

        echo ""
        echo "=== Top 10 Channels by Program Count ==="
        # Channel distribution
        grep -o 'channel="[^"]*"' "$FILE" | sed 's/channel="//;s/"//' | sort | uniq -c | sort -rn | head -10
    fi

    if [ "$SHOW_DETAILS" -eq 1 ]; then
        echo ""
        echo "=== Sample Programs with Age Rating 12 (includes 12+) ==="
        grep -B 10 -E '<value>12\+?</value>' "$FILE" | grep -E '<title lang|channel=' | head -10

        echo ""
        echo "=== Sample Programs with Age Rating 16 (includes 16+) ==="
        grep -B 10 -E '<value>16\+?</value>' "$FILE" | grep -E '<title lang|channel=' | head -10

        echo ""
        echo "=== Sample Programs with Age Rating 7 (includes 7+) ==="
        grep -B 10 -E '<value>7\+?</value>' "$FILE" | grep -E '<title lang|channel=' | head -10

        echo ""
        echo "=== Sample Programs with Age Rating 18 (includes 18+) ==="
        grep -B 10 -E '<value>18\+?</value>' "$FILE" | grep -E '<title lang|channel=' | head -10

        echo ""
        echo "=== Programs with Both Age Rating and Star Rating ==="
        # Count programs that have both
        grep -B 5 '<star-rating' "$FILE" | grep -c '<rating'
        echo "programs have both ratings"

        echo ""
        echo "=== Checking for Blackout/Lock/Restriction Tags ==="
        if grep -E '<(lock|block|restrict|available|catchup)' "$FILE" > /dev/null; then
            echo "Found potential blackout tags:"
            grep -E '<(lock|block|restrict|available|catchup)' "$FILE" | head -10
        else
            echo "No blackout/lock/restriction tags found"
        fi

        echo ""
        echo "=== Programme Tag Structure Sample ==="
        grep '<programme' "$FILE" | head -5

        echo ""
        echo "=== Coverage Analysis ==="
        if [ $TOTAL_PROGRAMMES -gt 0 ]; then
            # Use awk instead of bc for better portability
            AGE_PERCENT=$(awk "BEGIN {printf \"%.2f\", ($WITH_AGE_RATING * 100) / $TOTAL_PROGRAMMES}")
            STAR_PERCENT=$(awk "BEGIN {printf \"%.2f\", ($WITH_STAR_RATING * 100) / $TOTAL_PROGRAMMES}")
            echo "Age rating coverage: $AGE_PERCENT%"
            echo "Star rating coverage: $STAR_PERCENT%"
        fi
    fi

    # Count duplicates for grouped mode - use '<rating' to match tags with attributes
    local DUP_RATINGS=$(awk 'BEGIN{RS="</programme>"} {c=gsub(/<rating/,"&"); if(c>1) found++} END{print found+0}' "$FILE")
    local DUP_STARS=$(awk 'BEGIN{RS="</programme>"} {c=gsub(/<star-rating/,"&"); if(c>1) found++} END{print found+0}' "$FILE")
    TOTAL_DUPLICATE_RATINGS=$((TOTAL_DUPLICATE_RATINGS + DUP_RATINGS))
    TOTAL_DUPLICATE_STARS=$((TOTAL_DUPLICATE_STARS + DUP_STARS))

    if [ "$SHOW_DETAILS" -eq 1 ]; then
        echo ""
        echo "=== Programs with Multiple Rating Tags ==="

        # Extract full program blocks with multiple ratings
        awk '
        BEGIN { RS="</programme>"; FS="\n" }
        {
            rating_count = gsub(/<rating/, "<rating")
            if (rating_count > 1 && sample_count < 3) {
                print "--- Sample " ++sample_count " (has " rating_count " ratings) ---"
                print $0 "</programme>"
                print ""
            }
        }
        ' "$FILE"

        echo ""
        echo "=== Checking for Multiple Rating Systems ==="
        echo "Checking for duplicate rating tags within programs..."
        echo ""

        # Check for programs with 2+ <rating> tags
        echo "=== DUPLICATE <rating> TAGS ==="
        awk '
        BEGIN { RS = "</programme>"; ORS = "" }
        {
            count = gsub(/<rating/, "<rating")
            if (count > 1) {
                found++
                if (found <= 3) {
                    print "\n--- Sample " found " (contains " count " <rating> tags) ---\n"
                    # Extract title for context
                    if (match($0, /<title[^>]*>[^<]+<\/title>/)) {
                        title_line = substr($0, RSTART, RLENGTH)
                        print title_line "\n"
                    }
                    # Show the rating sections (handle both with and without attributes)
                    temp = $0
                    rate_num = 0
                    while (match(temp, /<rating[^>]*>[^<]*<value>[^<]+<\/value>[^<]*<\/rating>/)) {
                        rate_num++
                        rating_block = substr(temp, RSTART, RLENGTH)
                        print "  Rating " rate_num ": " rating_block
                        temp = substr(temp, RSTART + RLENGTH)
                    }
                    print ""
                }
            }
        }
        END {
            print "\n"
            if (found == 0) {
                print "✓ Result: NO programs have duplicate <rating> tags\n"
            } else {
                print "⚠ Result: " found " programs have multiple <rating> tags\n"
            }
        }
        ' "$FILE"

        echo ""
        echo "=== DUPLICATE <star-rating> TAGS ==="
        awk '
        BEGIN { RS = "</programme>"; ORS = "" }
        {
            count = gsub(/<star-rating/, "<star-rating")
            if (count > 1) {
                found++
                if (found <= 3) {
                    print "\n--- Sample " found " (contains " count " <star-rating> tags) ---\n"
                    # Extract title
                    if (match($0, /<title[^>]*>[^<]+<\/title>/)) {
                        title_line = substr($0, RSTART, RLENGTH)
                        print title_line "\n"
                    }
                    # Show the star-rating sections (handle both with and without attributes)
                    temp = $0
                    star_num = 0
                    while (match(temp, /<star-rating[^>]*>[^<]*<value>[^<]+<\/value>[^<]*<\/star-rating>/)) {
                        star_num++
                        star_block = substr(temp, RSTART, RLENGTH)
                        print "  Star-rating " star_num ": " star_block
                        temp = substr(temp, RSTART + RLENGTH)
                    }
                    print ""
                }
            }
        }
        END {
            print "\n"
            if (found == 0) {
                print "✓ Result: NO programs have duplicate <star-rating> tags\n"
            } else {
                print "⚠ Result: " found " programs have multiple <star-rating> tags\n"
            }
        }
        ' "$FILE"

        echo ""
        echo "=== Analysis Complete for $(basename "$FILE") ==="
    fi
}

# Function to display grouped summary
show_grouped_summary() {
    echo ""
    echo "╔════════════════════════════════════════════════════════════════════════════════╗"
    echo "║                        GROUPED SUMMARY (All Files Combined)                   ║"
    echo "╚════════════════════════════════════════════════════════════════════════════════╝"
    echo ""

    echo "Files analyzed: $FILES_ANALYZED"
    echo "Total programs: $TOTAL_PROGRAMMES_ALL"
    echo "Programs with age rating: $TOTAL_RATINGS_ALL"
    echo "Programs with star rating: $TOTAL_STAR_RATINGS_ALL"

    # Calculate unique channels
    local UNIQUE_CHANNELS=0
    if [ -f "$CHANNELS_FILE" ] && [ -s "$CHANNELS_FILE" ]; then
        UNIQUE_CHANNELS=$(sort -u "$CHANNELS_FILE" | wc -l | tr -d ' ')
    fi
    echo "Unique channels: $UNIQUE_CHANNELS"

    echo ""
    echo "=== Age Rating Values (Combined) ==="
    if [ -f "$AGE_RATINGS_FILE" ] && [ -s "$AGE_RATINGS_FILE" ]; then
        sort "$AGE_RATINGS_FILE" | uniq -c | sort -rn
    else
        echo "No age ratings found"
    fi

    echo ""
    echo "=== Star Rating Values (Combined) ==="
    if [ -f "$STAR_RATINGS_FILE" ] && [ -s "$STAR_RATINGS_FILE" ]; then
        sort "$STAR_RATINGS_FILE" | uniq -c | sort -rn
    else
        echo "No star ratings found"
    fi

    echo ""
    echo "=== Star Rating First Digit Distribution (Combined) ==="
    if [ -f "$STAR_RATINGS_FILE" ] && [ -s "$STAR_RATINGS_FILE" ]; then
        # Extract first digit only (matches per-file logic at line 84)
        sed 's/^\([0-9]\).*/\1/' "$STAR_RATINGS_FILE" | grep '^[0-9]$' | sort | uniq -c | sort -rn
    else
        echo "No star ratings found"
    fi

    echo ""
    echo "=== Top 20 Channels by Program Count (Combined) ==="
    if [ -f "$CHANNELS_FILE" ] && [ -s "$CHANNELS_FILE" ]; then
        sort "$CHANNELS_FILE" | uniq -c | sort -rn | head -20
    else
        echo "No channels found"
    fi

    echo ""
    echo "=== Coverage Analysis (Combined) ==="
    if [ $TOTAL_PROGRAMMES_ALL -gt 0 ]; then
        # Use awk instead of bc for better portability
        AGE_PERCENT=$(awk "BEGIN {printf \"%.2f\", ($TOTAL_RATINGS_ALL * 100) / $TOTAL_PROGRAMMES_ALL}")
        STAR_PERCENT=$(awk "BEGIN {printf \"%.2f\", ($TOTAL_STAR_RATINGS_ALL * 100) / $TOTAL_PROGRAMMES_ALL}")
        echo "Age rating coverage: $AGE_PERCENT%"
        echo "Star rating coverage: $STAR_PERCENT%"
    fi

    echo ""
    echo "=== Duplicate Detection (Combined) ==="
    if [ $TOTAL_DUPLICATE_RATINGS -eq 0 ]; then
        echo "✓ NO programs have duplicate <rating> tags"
    else
        echo "⚠ $TOTAL_DUPLICATE_RATINGS programs have multiple <rating> tags"
    fi

    if [ $TOTAL_DUPLICATE_STARS -eq 0 ]; then
        echo "✓ NO programs have duplicate <star-rating> tags"
    else
        echo "⚠ $TOTAL_DUPLICATE_STARS programs have multiple <star-rating> tags"
    fi
}

# Main script logic
main() {
    # Parse arguments
    if [ "$1" = "--version" ] || [ "$1" = "-v" ]; then
        echo "EPG Data Analyzer (eda.sh) v${VERSION}"
        echo "Compatible with Linux & macOS"
        exit 0
    fi

    if [ "$1" = "--grouped" ] || [ "$1" = "-g" ]; then
        GROUPED_MODE=1
        shift
    fi

    local TARGET="$1"

    # Check if argument provided
    if [ -z "$TARGET" ]; then
        echo "EPG Data Analyzer (eda.sh) v${VERSION}"
        echo "Usage: $0 [--grouped|-g|--version|-v] <file_or_directory_path>"
        echo ""
        echo "Options:"
        echo "  --grouped, -g    Show combined summary for all files (default: per-file)"
        echo "  --version, -v    Show version information"
        echo ""
        echo "Examples:"
        echo "  $0 tmp/fiber-media/plxml.xml          # Analyze single file"
        echo "  $0 tmp/mytv/                           # Analyze all XML files in directory"
        echo "  $0 --grouped tmp/mytv/                 # Show combined summary for all files"
        echo "  $0 -g .                                # Grouped summary for current directory"
        echo "  $0 --version                           # Show version"
        exit 1
    fi

    # Check if target exists
    if [ ! -e "$TARGET" ]; then
        echo "Error: '$TARGET' does not exist"
        exit 1
    fi

    echo ""
    echo "╔═══════════════════════════════════════════════════════════════════════════════╗"
    echo "║                        EPG DATA ANALYSIS REPORT                               ║"
    echo "╚═══════════════════════════════════════════════════════════════════════════════╝"

    # Determine if we should show details per file
    local SHOW_DETAILS=1
    if [ $GROUPED_MODE -eq 1 ]; then
        SHOW_DETAILS=0
    fi

    # Handle directory
    if [ -d "$TARGET" ]; then
        echo ""
        echo "📁 Scanning directory: $TARGET"

        # Find all XML files in the directory (safely handles spaces and special characters)
        FILES=()
        while IFS= read -r -d '' file; do
            FILES+=("$file")
        done < <(find "$TARGET" -maxdepth 1 -type f \( -name "*.xml" -o -name "*.xml.gz" \) -print0 2>/dev/null)

        if [ ${#FILES[@]} -eq 0 ]; then
            echo "⚠️  No XML files found in directory: $TARGET"
            exit 1
        fi

        echo "Found ${#FILES[@]} XML file(s)"

        if [ $GROUPED_MODE -eq 1 ]; then
            echo ""
            echo "Processing files in grouped mode..."
        fi
        echo ""

        # Analyze each file
        for file in "${FILES[@]}"; do
            if [ $GROUPED_MODE -eq 1 ]; then
                echo "  • Processing $(basename "$file")..."
            fi
            analyze_file "$file" "$SHOW_DETAILS"
        done

        # Show grouped summary if in grouped mode
        if [ $GROUPED_MODE -eq 1 ]; then
            show_grouped_summary
        fi

    # Handle single file
    elif [ -f "$TARGET" ]; then
        echo ""
        if [ $GROUPED_MODE -eq 1 ]; then
            echo "📄 Analyzing single file: $TARGET (grouped mode has no effect for single file)"
        else
            echo "📄 Analyzing single file: $TARGET"
        fi
        analyze_file "$TARGET" 1  # Always show details for single file

    else
        echo "Error: '$TARGET' is neither a file nor a directory"
        exit 1
    fi

    echo ""
    echo "╔═══════════════════════════════════════════════════════════════════════════════╗"
    echo "║                           ALL ANALYSES COMPLETE                               ║"
    echo "╠═══════════════════════════════════════════════════════════════════════════════╣"
    echo "║ EPG Data Analyzer (eda.sh) v${VERSION}"
    echo "╚═══════════════════════════════════════════════════════════════════════════════╝"
    echo ""
}

# Run main function with all arguments
main "$@"
