#!/bin/bash
#SBATCH --job-name=v58_launch
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=96:00:00
#SBATCH --output=logs_v58/submit_v58.log
#SBATCH --error=logs_v58/submit_v58.log

# v58: ext1 extension samples from v2 of the ZZZ request (2026-12-10): 9 NanoAODv12 MC (TTLL_MLL-50 x4, TWZ
# Summer23, DY MLL-10to50 + MLL-50 Summer22/22EE), extra statistics to be SUMMED with v57's base samples.
# 4LepExtra, production binary bc0fbfe8. Linked into v54's Run3_Bkg_v12_v54_4LepExtra next to the base samples.
# Runs on a compute node, never a login node.

cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
export X509_USER_PROXY=$HOME/private/x509_proxy
export X509_CERT_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/certificates
export X509_VOMS_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/vomsdir

SAMPLES="run3_bkg_2223_v12_ext1"
CH=4LepExtra

echo "host=$(hostname)  start=$(date)"
echo "=== GATE: dry run ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v58 \
    --pack-size 6 --dry-run > logs_v58/dryrun_gate_v58.log 2>&1
rc=$?
echo "dry-run rc=${rc}"
grep -E "^=== Group" logs_v58/dryrun_gate_v58.log
echo "  datasets: $(grep -c '^  --- /' logs_v58/dryrun_gate_v58.log)"
if [ "$rc" -ne 0 ]; then
    echo "DRY RUN FAILED -- refusing to submit"
    grep -A6 Traceback logs_v58/dryrun_gate_v58.log | head -12
    exit 1
fi

echo "=== REAL SUBMISSION ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v58 \
    --pack-size 6 --cpus-per-subjob 1
echo "V58_RC=$?  end=$(date)"
