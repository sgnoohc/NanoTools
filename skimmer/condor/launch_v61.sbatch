#!/bin/bash
#SBATCH --job-name=v61_launch
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=24:00:00
#SBATCH --output=logs_v61/submit_v61.log
#SBATCH --error=logs_v61/submit_v61.log

# v61: ZH, H->ZZ->4L for the four 2022/2023 NanoAODv12 campaigns (collaborator follow-up 2026-12-12, missed in the
# ZZZ request): run3_bkg_2223_v12_zh4l (4 ds). Same setup as v60: binary 88f7b517 / tarball 16f6f889, 4LepExtra.
# To be linked into v54 Run3_Bkg_v12_v54_4LepExtra.
# Runs on a compute node, never a login node.

cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
export X509_USER_PROXY=$HOME/private/x509_proxy
export X509_CERT_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/certificates
export X509_VOMS_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/vomsdir

SAMPLES="run3_bkg_2223_v12_zh4l"
CH=4LepExtra

echo "host=$(hostname)  start=$(date)"
echo "=== GATE: dry run ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v61 \
    --pack-size 6 --dry-run > logs_v61/dryrun_gate_v61.log 2>&1
rc=$?
echo "dry-run rc=${rc}"
grep -E "^=== Group" logs_v61/dryrun_gate_v61.log
echo "  datasets: $(grep -c '^  --- /' logs_v61/dryrun_gate_v61.log)"
if [ "$rc" -ne 0 ]; then
    echo "DRY RUN FAILED -- refusing to submit"
    grep -A6 Traceback logs_v61/dryrun_gate_v61.log | head -12
    exit 1
fi

echo "=== REAL SUBMISSION ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v61 \
    --pack-size 6 --cpus-per-subjob 1
echo "V60_RC=$?  end=$(date)"
