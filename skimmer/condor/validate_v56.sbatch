#!/bin/bash
#SBATCH --job-name=v56_validate
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=06:00:00
#SBATCH --output=logs_v56/validate_v56.log
#SBATCH --error=logs_v56/validate_v56.log

# v56 = re-skim after the 2026-12-04 v14 index: 12 x 2023BPix signal (Sig) + 6 de-duplicated data samples (32 dataset-channels).
cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
echo "host=$(hostname) start=$(date)"
S=/cmsuf/data/store/user/phchang/skim/VBSVVH_skim_v56
L=/blue/avery/p.chang/work/skim/NanoTools_/skimmer/local_hvv_reindex

# Two conditions: all 44 task dirs exist AND all their jobs are done (no zero-job tasks expected).
read D T Z NT < <(python3 v48_state.py "*_v56_*")
echo "state: jobs ${D}/${T} zero-job=${Z} tasks=${NT}/44"
if [ "${NT:-0}" -ne 44 ] || [ "${Z:-0}" -ne 0 ] || [ "${T:-0}" -eq 0 ] || [ "${D:-0}" -ne "${T:-0}" ]; then
  echo "NOT COMPLETE -- refusing to validate"; exit 1
fi

# v48_state counts a job done once output_N.root EXISTS, before the packed wrapper has finished copying it and
# written its runs_summary. Wait for this version's packed__ jobs to exit.
inflight() { for j in $(squeue -u "$USER" -h -o '%i %j' | awk '$2 ~ /^packed__/ {print $1}'); do
  scontrol show job "$j" 2>/dev/null | grep -q '_v56_' && echo "$j"; done; }
for i in $(seq 1 60); do [ -z "$(inflight)" ] && break; echo "packed jobs still running: $(inflight | xargs)"; sleep 60; done
[ -n "$(inflight)" ] && { echo "packed jobs still running after 60 min -- refusing to validate"; exit 1; }

# Let the driver exit on its own ("All job finished"); cancel by name if it lingers.
for i in $(seq 1 40); do squeue -h -n v56_launch | grep -q . || break; sleep 30; done
if squeue -h -n v56_launch | grep -q .; then echo "driver still alive -> scancel"; scancel --name=v56_launch; sleep 15; fi
grep -m1 "All job finished" logs_v56/submit_v56.log || echo "(no 'All job finished' line)"

echo; echo "###### regen runs_summary ######"
python3 -u regen_runs_summary.py --skim-name VBSVVH_skim_v56 --execute 2>&1 | tail -3
echo; echo "###### check.py (structure) ######"
t0=$(date +%s)
python3 -u check.py --skim-name VBSVVH_skim_v56 --no-dashboard 2>&1 | tee check_v56.log | tail -8
echo "structural pass: $(( $(date +%s) - t0 )) s"
echo; echo "###### check_weights ######"
python3 -u check_weights.py VBSVVH_skim_v56 2>&1 | tail -10
echo; echo "###### check.py --check-root ######"
t0=$(date +%s)
python3 -u check.py --skim-name VBSVVH_skim_v56 --no-dashboard --check-root 2>&1 | tee check_v56_root.log | tail -8
echo "root pass: $(( $(date +%s) - t0 )) s"
echo; echo "###### inventory ######"
du -sh $S | sed 's/^/  total /'
for t in $(ls $S); do echo "  $t: $(ls $S/$t | wc -l) ds, $(du -sh $S/$t | cut -f1)"; done
echo; echo "###### v56 checks (inputs, branches vs replaced outputs, data events vs v42, signal physics) ######"
python3 -u $L/validate_v56_checks.py 2>&1 | grep -v Warning
echo "V56_VALIDATE_DONE $(date)"
