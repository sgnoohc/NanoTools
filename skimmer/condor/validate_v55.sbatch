#!/bin/bash
#SBATCH --job-name=v55_validate
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=02:00:00
#SBATCH --output=logs_v55/validate_v55.log
#SBATCH --error=logs_v55/validate_v55.log

# v55 = Summer24 GluGluZH-Hto2Z_Fil-4L in the v54 configuration (4LepExtra). Linked into v54 after this passes.
cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
echo "host=$(hostname) start=$(date)"
S=/cmsuf/data/store/user/phchang/skim/VBSVVH_skim_v55
L=/blue/avery/p.chang/work/skim/NanoTools_/skimmer/local_v55

# Two conditions: the 1 task dir exists AND all its jobs are done (no zero-job tasks expected: VALID in DAS).
read D T Z NT < <(python3 v48_state.py "*_v55_*")
echo "state: jobs ${D}/${T} zero-job=${Z} tasks=${NT}/1"
if [ "${NT:-0}" -ne 1 ] || [ "${Z:-0}" -ne 0 ] || [ "${T:-0}" -eq 0 ] || [ "${D:-0}" -ne "${T:-0}" ]; then
  echo "NOT COMPLETE -- refusing to validate"; exit 1
fi

# v48_state counts a job done once output_N.root EXISTS, before the packed wrapper has finished copying it and
# written its runs_summary. Wait for this version's packed__ jobs to exit.
inflight() { for j in $(squeue -u "$USER" -h -o '%i %j' | awk '$2 ~ /^packed__/ {print $1}'); do
  scontrol show job "$j" 2>/dev/null | grep -q '_v55_' && echo "$j"; done; }
for i in $(seq 1 60); do [ -z "$(inflight)" ] && break; echo "packed jobs still running: $(inflight | xargs)"; sleep 60; done
[ -n "$(inflight)" ] && { echo "packed jobs still running after 60 min -- refusing to validate"; exit 1; }

# Let the driver exit on its own ("All job finished"); cancel by name if it lingers.
for i in $(seq 1 40); do squeue -h -n v55_launch | grep -q . || break; sleep 30; done
if squeue -h -n v55_launch | grep -q .; then echo "driver still alive -> scancel"; scancel --name=v55_launch; sleep 15; fi
grep -m1 "All job finished" logs_v55/submit_v55.log || echo "(no 'All job finished' line)"

echo; echo "###### regen runs_summary ######"
python3 -u regen_runs_summary.py --skim-name VBSVVH_skim_v55 --execute 2>&1 | tail -3
echo; echo "###### check.py (structure) ######"
t0=$(date +%s)
python3 -u check.py --skim-name VBSVVH_skim_v55 --no-dashboard 2>&1 | tee check_v55.log | tail -8
echo "structural pass: $(( $(date +%s) - t0 )) s"
echo; echo "###### check_weights ######"
python3 -u check_weights.py VBSVVH_skim_v55 2>&1 | tail -10
echo; echo "###### check.py --check-root ######"
t0=$(date +%s)
python3 -u check.py --skim-name VBSVVH_skim_v55 --no-dashboard --check-root 2>&1 | tee check_v55_root.log | tail -8
echo "root pass: $(( $(date +%s) - t0 )) s"
echo; echo "###### inventory ######"
du -sh $S | sed 's/^/  total /'
for x in $S/*/*/; do echo "  $(basename $(dirname $x))/$(basename $x | cut -c1-40)...: $(awk -F, 'NR==2{a=$2} END{print "AllEvents=" a+0, "kept=" $2+0}' $(ls $x/cutflow_*.csv | head -1)) files=$(ls $x/output_*.root | wc -l)"; done

echo; echo "###### branch set vs v54 (qq ZH-Hto2Z_Fil-4L, same Summer24 campaign, same channel) ######"
REF=/cmsuf/data/store/user/phchang/skim/VBSVVH_skim_v54/Run3_Bkg_v15_v54_4LepExtra/ZH-Hto2Z_Fil-4L_Par-M-125_TuneCP5_13p6TeV_powhegMINLO-jhugen-pythia8_RunIII2024Summer24NanoAODv15-150X_mcRun3_2024_realistic_v2-v2_NANOAODSIM/output_1.root
for f in $S/*/*/output_*.root; do echo "  $(basename $f): $(python3 ../local_ttz_v53/cmp_branches.py $f $REF | paste -sd' ')"; done

echo; echo "###### 4Lep cut re-derived on every output ######"
: > $L/v55_dirs.txt
for t in $(ls $S); do for x in $S/$t/*/; do echo "4Lep Bkg $t/$(basename $x)" >> $L/v55_dirs.txt; done; done
python3 -u ../local_ttz_v53/v30_selection_check.py $L/v55_dirs.txt $S/ 2>&1 | tail -3
echo "V55_VALIDATE_DONE $(date)"
