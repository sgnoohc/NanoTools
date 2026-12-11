#!/bin/bash
#SBATCH --job-name=v60_validate
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=4
#SBATCH --mem=16G
#SBATCH --time=08:00:00
#SBATCH --output=logs_v60/validate_v60.log
#SBATCH --error=logs_v60/validate_v60.log

# v60 = every official-NanoAODv12 dataset of the ZZZ request (v57's 2022/23 + v58's ext1) re-skimmed with the jet-ID fix
# (binary 88f7b517, consistent Jet_jetId_v12 titles). 4LepExtra. Replaces v57/v58's v12 links in v54 after this passes.
cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
echo "host=$(hostname) start=$(date)"
S=/cmsuf/data/store/user/phchang/skim/VBSVVH_skim_v60
L=/blue/avery/p.chang/work/skim/NanoTools_/skimmer/local_zzz2223

# Two conditions: all 216 task dirs exist AND all their jobs are done (all 216 VALID in DAS).
read D T Z NT < <(python3 v48_state.py "*_v60_*")
echo "state: jobs ${D}/${T} zero-job=${Z} tasks=${NT}/216"
if [ "${NT:-0}" -ne 216 ] || [ "${Z:-0}" -ne 0 ] || [ "${T:-0}" -eq 0 ] || [ "${D:-0}" -ne "${T:-0}" ]; then
  echo "NOT COMPLETE -- refusing to validate"; exit 1
fi

# v48_state counts a job done once output_N.root EXISTS, before the packed wrapper has finished copying it and
# written its runs_summary. Wait for this version's packed__ jobs to exit.
inflight() { for j in $(squeue -u "$USER" -h -o '%i %j' | awk '$2 ~ /^packed__/ {print $1}'); do
  scontrol show job "$j" 2>/dev/null | grep -q '_v60_' && echo "$j"; done; }
for i in $(seq 1 60); do [ -z "$(inflight)" ] && break; echo "packed jobs still running: $(inflight | xargs)"; sleep 60; done
[ -n "$(inflight)" ] && { echo "packed jobs still running after 60 min -- refusing to validate"; exit 1; }

# Let the driver exit on its own ("All job finished"); cancel by name if it lingers.
for i in $(seq 1 40); do squeue -h -n v60_launch | grep -q . || break; sleep 30; done
if squeue -h -n v60_launch | grep -q .; then echo "driver still alive -> scancel"; scancel --name=v60_launch; sleep 15; fi
grep -m1 "All job finished" logs_v60/submit_v60.log || echo "(no 'All job finished' line)"

echo; echo "###### regen runs_summary ######"
python3 -u regen_runs_summary.py --skim-name VBSVVH_skim_v60 --execute 2>&1 | tail -3
echo; echo "###### check.py (structure) ######"
t0=$(date +%s)
python3 -u check.py --skim-name VBSVVH_skim_v60 --no-dashboard 2>&1 | tee check_v60.log | tail -8
echo "structural pass: $(( $(date +%s) - t0 )) s"
echo; echo "###### check_weights ######"
python3 -u check_weights.py VBSVVH_skim_v60 2>&1 | tail -10
echo; echo "###### check.py --check-root ######"
t0=$(date +%s)
python3 -u check.py --skim-name VBSVVH_skim_v60 --no-dashboard --check-root 2>&1 | tee check_v60_root.log | tail -8
echo "root pass: $(( $(date +%s) - t0 )) s"
echo; echo "###### inventory ######"
du -sh $S | sed 's/^/  total /'
for t in $(ls $S); do echo "  $t: $(ls $S/$t | wc -l) ds, $(du -sh $S/$t | cut -f1)"; done
echo; echo "###### ZZZ checks (requested branches; 2026 vs v54 2025) ######"
python3 -u $L/validate_v57_checks.py v60 2>&1 | grep -v Warning
echo; echo "###### 4Lep cut re-derived on every output ######"
: > $L/v60_dirs.txt
for t in $(ls $S); do for x in $S/$t/*/; do echo "4Lep X $t/$(basename $x)" >> $L/v60_dirs.txt; done; done
python3 -u ../local_ttz_v53/v30_selection_check.py $L/v60_dirs.txt $S/ 2>&1 > $L/v60_selection.log
echo "selection: $(grep -c ' OK ' $L/v60_selection.log) OK of $(wc -l < $L/v60_dirs.txt) dirs; not OK:"; grep -v ' OK ' $L/v60_selection.log | head -5
echo; echo "###### jet ID: every output vs the correction; every dataset vs v57/v58 ######"
python3 -u $L/validate_v59_jetid.py v60 2>&1 | grep -v Warning
echo; echo "###### jet ID: matched jets vs v42's recomputed recipe (ZZto4L 22EE, 23BPix) ######"
python3 -u $L/jetid_compare.py "VBSVVH_skim_v42/Run3_2022EE_Bkg_v14_v42_4Lep/ZZto4L_TuneCP5_13p6TeV_powheg-pythia8_2022EE_PFNanoV14_PFNANOSIM" \
    "VBSVVH_skim_v60/Run3_Bkg_v12_v60_4LepExtra/ZZto4L_TuneCP5_13p6TeV_powheg-pythia8_Run3Summer22EENanoAODv12-*" 2>&1 | grep -v Warning
python3 -u $L/jetid_compare.py "VBSVVH_skim_v42/Run3_2023BPix_Bkg_v14_v42_4Lep/ZZto4L_TuneCP5_13p6TeV_powheg-pythia8_2023BPix_PFNanoV14_PFNANOSIM" \
    "VBSVVH_skim_v60/Run3_Bkg_v12_v60_4LepExtra/ZZto4L_TuneCP5_13p6TeV_powheg-pythia8_Run3Summer23BPixNanoAODv12-*" 2>&1 | grep -v Warning
echo "V60_VALIDATE_DONE $(date)"
