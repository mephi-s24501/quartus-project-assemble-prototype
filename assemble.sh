#!/usr/bin/env bash

# QAssembler (read as kvassembler)

# output directory
OUT=out

# project name
OUT_NAME=Command_Display

# toplevel entity name
TOP_LEVEL=$OUT_NAME

# all other tags will be silently ignored
# order matters: files are added to the QSF in that order
SUPPORTED_TAGS=(other package rtl tester bench)

# these tags are not added to the QSF
QSF_IGNORED_TAGS=(tester bench)

# target quartus version. shouldn't really matter...
TARGET_QUARTUS_VERSION=25.1


OUT_QSF=$OUT/${OUT_NAME}.qsf
OUT_FILES=$OUT/${OUT_NAME}_files.inc
OUT_QPF=$OUT/${OUT_NAME}.qpf

mkdir -p $OUT

# Generate OUT_QPF if it doesn't exist
[[ -f "$OUT_QPF" ]] || cat > "$OUT_QPF" <<EOF
QUARTUS_VERSION = "$TARGET_QUARTUS_VERSION"
DATE = "$(date +'%H:%M:%S  %B %-d, %Y')"
PROJECT_REVISION = "$TOP_LEVEL"
EOF

# Generate OUT_QSF if it doesn't exist
[[ -f "$OUT_QSF" ]] || cat > "$OUT_QSF" <<EOF
set_global_assignment -name FAMILY "Cyclone 10 LP"
set_global_assignment -name DEVICE 10CL080YU484C8G
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name TOP_LEVEL_ENTITY $TOP_LEVEL
set_global_assignment -name MIN_CORE_JUNCTION_TEMP 0
set_global_assignment -name MAX_CORE_JUNCTION_TEMP 85
set_global_assignment -name NOMINAL_CORE_SUPPLY_VOLTAGE 1.2V
set_global_assignment -name EDA_SIMULATION_TOOL "Questa Altera FPGA (VHDL)"
set_global_assignment -name EDA_TIME_SCALE "1 ps" -section_id eda_simulation
set_global_assignment -name EDA_OUTPUT_DATA_FORMAT VHDL -section_id eda_simulation
set_global_assignment -name EDA_TEST_BENCH_ENABLE_STATUS TEST_BENCH_MODE -section_id eda_simulation
set_global_assignment -name EDA_NATIVELINK_SIMULATION_TEST_BENCH top_tb -section_id eda_simulation
set_global_assignment -name EDA_GENERATE_FUNCTIONAL_NETLIST OFF -section_id eda_timing_analysis
set_global_assignment -name EDA_GENERATE_FUNCTIONAL_NETLIST OFF -section_id eda_formal_verification
set_global_assignment -name EDA_GENERATE_FUNCTIONAL_NETLIST OFF -section_id eda_board_design_timing
set_global_assignment -name EDA_GENERATE_FUNCTIONAL_NETLIST OFF -section_id eda_board_design_symbol
set_global_assignment -name EDA_GENERATE_FUNCTIONAL_NETLIST OFF -section_id eda_board_design_signal_integrity
set_global_assignment -name EDA_GENERATE_FUNCTIONAL_NETLIST OFF -section_id eda_board_design_boundary_scan
set_global_assignment -name POWER_PRESET_COOLING_SOLUTION "23 MM HEAT SINK WITH 200 LFPM AIRFLOW"
set_global_assignment -name POWER_BOARD_THERMAL_MODEL "NONE (CONSERVATIVE)"
set_global_assignment -name VHDL_INPUT_VERSION VHDL_2008
set_global_assignment -name VHDL_SHOW_LMF_MAPPING_MESSAGES OFF
set_global_assignment -name ENABLE_OCT_DONE OFF
set_global_assignment -name USE_CONFIGURATION_DEVICE OFF
set_global_assignment -name CRC_ERROR_OPEN_DRAIN OFF
set_global_assignment -name STRATIX_DEVICE_IO_STANDARD "3.3-V LVTTL"
set_global_assignment -name OUTPUT_IO_TIMING_NEAR_END_VMEAS "HALF VCCIO" -rise
set_global_assignment -name OUTPUT_IO_TIMING_NEAR_END_VMEAS "HALF VCCIO" -fall
set_global_assignment -name OUTPUT_IO_TIMING_FAR_END_VMEAS "HALF SIGNAL SWING" -rise
set_global_assignment -name OUTPUT_IO_TIMING_FAR_END_VMEAS "HALF SIGNAL SWING" -fall
set_global_assignment -name PARTITION_NETLIST_TYPE SOURCE -section_id Top
set_global_assignment -name PARTITION_FITTER_PRESERVATION_LEVEL PLACEMENT_AND_ROUTING -section_id Top
set_global_assignment -name PARTITION_COLOR 16764057 -section_id Top
set_global_assignment -name SOURCE_TCL_SCRIPT_FILE ${OUT_FILES##"$OUT/"}
set_instance_assignment -name PARTITION_HIERARCHY root_partition -to | -section_id Top
EOF

true > "$OUT_FILES"

declare -A DEPENDENCIES
declare -A DEPENDENCY_TAGS
declare -A ALLOW_NO_QSF

fatal() {
    echo "FATAL: $*"
    exit 1
} >&2

qsf-type() {
    [[ $1 == *.* ]] && local -l ext=${1##*.}
    case "${ext:-}" in
        vhd|vhdl)
            printf "VHDL_FILE"
            ;;
        sdc)
            printf "SDC_FILE"
            ;;
        qip)
            printf "QIP_FILE"
            ;;
        mif)
            printf "MIF_FILE"
            ;;
        *)
            printf "MISC_FILE"
            ;;
    esac
}

edit-qsf() {
    # Must be called from copy-file
    # Relies on tag, team, filename, team_name and target variables
    [[ " ${QSF_IGNORED_TAGS[*]} " == *" $tag "*  ]] && return

    (
        set -o pipefail
        grep -P '^\s*set_global_assignment\s+-name\s+\w+_FILE\s+'"$filename"'\s*$' "$team"/*.qsf 2>/dev/null \
      | awk -v tag="$tag" -v team="$team_name" '{ $NF = tag "/" team "/" $NF; print }'
    ) || {
        if [[ -n ${ALLOW_NO_QSF[$team]} ]]; then
            printf 'set_global_assignment -name %s %s\n' "$(qsf-type "$filename")" "${target##"$OUT/"}"
        fi
    }
}

copy-file() {
    local tag=$1
    local team=$2
    local filename=$3
    local team_name=${team##teams/}
    local target=$OUT/${tag}/${team_name}/${filename}

    edit-qsf >> "$OUT_FILES"

    mkdir -p "${target%/*}"
    cp "$team/$filename" "$target"

    local -a deps
    local dep
    IFS=, read -r -a deps <<< "${DEPENDENCIES[$team/${filename}]}"
    for dep in "${deps[@]}"; do
        sed -i "s#\b\($dep\)\b#${DEPENDENCY_TAGS[$team/${dep}]}/$team_name/\1#g" "$target"
    done
}

# exported into targets
dependency() {
    (( $# != 3 )) && fatal "$team called 'dependency' with $# args (want 3)"
    local dependant=$1
    local dependency=$2
    local dependency_tag=$3
    declare -g team

    DEPENDENCIES[$team/${dependant}]="${dependency},${DEPENDENCIES[$team/${dependant}]}"
    DEPENDENCY_TAGS[$team/${dependency}]=$dependency_tag
}

allow_no_qsf() {
    declare -g team
    ALLOW_NO_QSF[$team]=true
}

for team in teams/*; do
    [[ ! -d $team ]] && continue
    [[ ! -f $team/targets ]] && {
        echo "skipping $team: no targets file found" >&2
        continue
    }

    (
        # Chdir into $team for wildcards to work
        pushd "$team" >/dev/null || exit 1
        source targets
        popd >/dev/null || exit 1

        for tag in "${SUPPORTED_TAGS[@]}"; do
            mkdir -p "$OUT/$tag"
            declare -n tag_array="$tag"
            for filename in "${tag_array[@]}"; do
                copy-file "$tag" "$team" "$filename"
            done
        done
    )
done
