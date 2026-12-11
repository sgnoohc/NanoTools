#!/bin/bash
#SBATCH --job-name=v60_watch
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=1
#SBATCH --mem=2G
#SBATCH --time=72:00:00
#SBATCH --output=logs_v60/watch_v60.log
# Watches v60 to completion (all 216 task dirs, all jobs done, no packed job left), then submits validate_v60.sbatch.
# submit.py puts packed jobs on avery-b, which sat at QOSGrpMemLimit behind another user's jobs (v59); each pass moves
# PENDING v60 packed jobs to avery while avery (GrpTRES cpu=240) has room for them. Runs as a job so it survives sessions.
cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer && source setup.sh el9 > /dev/null 2>&1; cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
AVERY_CPU=240
v60_packed() { for j in $(squeue -u "$USER" -h -o '%i %j' | awk '$2 ~ /^packed__/ {print $1}'); do
  scontrol show job "$j" 2>/dev/null | grep -q '_v60_' && echo "$j"; done; }
rebalance() {
  used=$(squeue -q avery -h -o '%C' | awk '{s+=$1} END {print s+0}')
  for j in $(squeue -u "$USER" -q avery-b -t PENDING -h -o '%i %j' | awk '$2 ~ /^packed__/ {print $1}'); do
    scontrol show job "$j" | grep -q '_v60_' || continue
    c=$(squeue -j "$j" -h -o '%C'); [ $((used + c)) -le $AVERY_CPU ] || break
    scontrol update JobId="$j" QOS=avery && used=$((used + c)) && echo "$(date +%m-%d_%H:%M) moved $j to avery ($c cpus; avery now $used/$AVERY_CPU)"
  done
}
prev=""
for i in $(seq 1 860); do
  st=$(python3 v48_state.py '*_v60_*' 2>&1 | tail -1); set -- $st
  nin=$(v60_packed | wc -w)
  cur="state=[$st] packed=$nin launcher=[$(squeue -h -n v60_launch -o '%T')]"; [ "$cur" != "$prev" ] && echo "$(date +%m-%d_%H:%M) $cur" && prev=$cur
  if [ "$#" -eq 4 ] && [ "$4" -eq 216 ] && [ "$2" -gt 0 ] && [ "$1" = "$2" ] && [ "$nin" -eq 0 ]; then echo "COMPLETE $st"; break; fi
  if [ -z "$(squeue -h -n v60_launch)" ] && [ "$i" -gt 3 ]; then echo "LAUNCHER GONE: $st"; tail -15 logs_v60/submit_v60.log; exit 1; fi
  rebalance
  sleep 300
done
V=$(sbatch --parsable validate_v60.sbatch); echo "validate job $V submitted $(date)"
