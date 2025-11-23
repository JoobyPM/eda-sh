# eda.sh - EPG Data Analyzer

**Version:** 1.0.0  
**Compatibility:** Linux & macOS


## What It Does

Analyzes XMLTV/EPG XML files and extracts comprehensive statistics about:
- Age ratings (12, 12+, 16, 18, etc.)
- Star ratings (6/10, 7/10, etc.)
- Channel distribution
- Coverage statistics
- Duplicate detection


## Quick Start

```bash
# Analyze a single file
./eda.sh file.xml

# Analyze all files in directory
./eda.sh directory/

# Combined summary for multiple files
./eda.sh --grouped directory/

# Show version
./eda.sh --version
```


## Requirements

- bash 3.2+
- Standard Unix tools (grep, sed, awk, sort)

Both included by default on Linux and macOS.


## Examples

### Single File Analysis
```bash
./eda.sh tmp/fiber-media/plxml.xml
```
Shows detailed statistics for one EPG file.

### Grouped Analysis
```bash
./eda.sh -g tmp/mytv/
```
Combines all XML files in directory into one summary report.


## Output Includes

- **Total programs** and channels
- **Age rating distribution** (0, 7, 12+, 16, 18, TP, etc.)
- **Star rating distribution** (X/10 format)
- **Top channels** by program count
- **Coverage percentages** (how many programs have ratings)
- **Sample programs** for each rating category
- **Duplicate detection** (programs with multiple rating tags)


## Command-Line Options

| Option | Description |
|--------|-------------|
| `--grouped`, `-g` | Show combined summary for all files |
| `--version`, `-v` | Show version information |
| `<path>` | File or directory to analyze |


## Real-World Usage

**Analyze Polish EPG feed:**
```bash
./eda.sh plxml.xml
```

**Check multiple providers:**
```bash
./eda.sh --grouped /path/to/epg-files/
```

**Validate EPG import:**
```bash
./eda.sh ministra_export.xml
```


## Features

✅ Handles all rating formats (with/without `+` suffix)  
✅ Supports rating systems: PL, US, UK, EU  
✅ Validates XML before processing  
✅ Handles filenames with spaces  
✅ No external dependencies  
✅ Fast processing (207K+ programs in seconds)  


## Documentation

- **Full Usage Guide:** `EPG-ANALYSIS-USAGE.md`
- **Bug Fixes:** `EPG-SCRIPT-BUGFIXES.md`
- **Release Notes:** `RELEASE-NOTES-v1.0.0.md`
- **Findings:** `EPG-ANALYSIS-FINDINGS.md`


## Support

Run without arguments for help:
```bash
./eda.sh
```

**Made for EPG/XMLTV analysis and validation.**