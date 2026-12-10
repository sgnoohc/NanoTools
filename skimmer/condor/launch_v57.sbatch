#!/bin/bash
#SBATCH --job-name=v57_launch
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=96:00:00
#SBATCH --output=logs_v57/submit_v57.log
#SBATCH --error=logs_v57/submit_v57.log

# v57: ZZZ request (2026-12-10) in the v54 configuration (4LepExtra = 4Lep + IsoTrack/Photon/TrigObj), production
# binary bc0fbfe8: 2026 PromptReco data (run3_data_2026, 44 ds) + 2022/2023 in the NanoAODv12 pairing
# (run3_data_2223_v12: 22Sep2023 re-reco, 47 ds; run3_bkg_2223_v12: Summer22/22EE/23/23BPix, 160 ds incl. 17
# INVALID->newer-version substitutions). Linked into v54 afterwards (v12 into new Run3_*_v12_v54_4LepExtra dirs).
# Runs on a compute node, never a login node.

cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
export X509_USER_PROXY=$HOME/private/x509_proxy
export X509_CERT_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/certificates
export X509_VOMS_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/vomsdir

SAMPLES="run3_data_2026,run3_data_2223_v12,run3_bkg_2223_v12"
CH=4LepExtra

echo "host=$(hostname)  start=$(date)"
echo "=== GATE: dry run ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v57 \
    --pack-size 6 --dry-run > logs_v57/dryrun_gate_v57.log 2>&1
rc=$?
echo "dry-run rc=${rc}"
grep -E "^=== Group" logs_v57/dryrun_gate_v57.log
echo "  datasets: $(grep -c '^  --- /' logs_v57/dryrun_gate_v57.log)"
if [ "$rc" -ne 0 ]; then
    echo "DRY RUN FAILED -- refusing to submit"
    grep -A6 Traceback logs_v57/dryrun_gate_v57.log | head -12
    exit 1
fi

echo "=== REAL SUBMISSION ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v57 \
    --pack-size 6 --cpus-per-subjob 1
echo "V57_RC=$?  end=$(date)"
